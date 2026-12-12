import XCTest
@testable import NeuroDnevnik

/// The Claude fallback without the network: request shape, response parsing, merge with the rules.
final class ClaudeExtractorTests: XCTestCase {
    static let now = ExtractorTests.date("2026-11-15T10:00")

    /// Serves one canned response and keeps the request it got.
    final class StubProtocol: URLProtocol, @unchecked Sendable {
        nonisolated(unsafe) static var response: (status: Int, body: Data) = (200, Data())
        nonisolated(unsafe) static var lastRequest: URLRequest?
        nonisolated(unsafe) static var lastBody: Data?

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func startLoading() {
            Self.lastRequest = request
            Self.lastBody = request.httpBodyStream.map { stream in
                stream.open(); defer { stream.close() }
                var data = Data(); var buffer = [UInt8](repeating: 0, count: 4096)
                while stream.hasBytesAvailable { let n = stream.read(&buffer, maxLength: buffer.count); if n <= 0 { break }; data.append(buffer, count: n) }
                return data
            } ?? request.httpBody
            let http = HTTPURLResponse(url: request.url!, statusCode: Self.response.status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: http, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Self.response.body)
            client?.urlProtocolDidFinishLoading(self)
        }
        override func stopLoading() {}
    }

    static func stubbedExtractor() -> ClaudeExtractor {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        return ClaudeExtractor(apiKey: "test-key", session: URLSession(configuration: config))
    }

    /// A Messages API response whose text block is `output`.
    static func messageResponse(_ output: [String: Any], stopReason: String = "end_turn") -> Data {
        let text = String(data: try! JSONSerialization.data(withJSONObject: output), encoding: .utf8)!
        return try! JSONSerialization.data(withJSONObject: [
            "content": [["type": "thinking", "thinking": ""], ["type": "text", "text": text]],
            "stop_reason": stopReason,
        ])
    }

    nonisolated(unsafe) static let migraine: [String: Any] = [
        "type": "migraine", "start": "2026-11-15T08:00", "intensity": 7, "duration_minutes": NSNull(),
        "aura": false, "symptoms": ["mučnina", "osjetljivost na svjetlo", "nešto drugo"], "triggers": ["stres"],
        "medications": [["name": "brufen", "dose": NSNull(), "effect": "partial"]],
        "sleep_hours": NSNull(), "entered_by_caregiver": false,
    ]

    func testRequestCarriesKeyVersionModelAndSchema() async throws {
        StubProtocol.response = (200, Self.messageResponse(Self.migraine))
        _ = try await Self.stubbedExtractor().extract("Migrena od jutros, jačina sedam.", now: Self.now)

        let request = try XCTUnwrap(StubProtocol.lastRequest)
        XCTAssertEqual(request.value(forHTTPHeaderField: "x-api-key"), "test-key")
        XCTAssertEqual(request.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
        let body = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(StubProtocol.lastBody)) as? [String: Any])
        XCTAssertEqual(body["model"] as? String, "claude-haiku-5-5")
        let format = (body["output_config"] as? [String: Any])?["format"] as? [String: Any]
        XCTAssertEqual(format?["type"] as? String, "json_schema")
        // Structured outputs need every property required and no additional properties.
        let schema = try XCTUnwrap(format?["schema"] as? [String: Any])
        let properties = try XCTUnwrap(schema["properties"] as? [String: Any])
        XCTAssertEqual(Set(schema["required"] as? [String] ?? []), Set(properties.keys))
        XCTAssertEqual(schema["additionalProperties"] as? Bool, false)
        XCTAssertEqual((body["messages"] as? [[String: Any]])?.first?["content"] as? String, "Migrena od jutros, jačina sedam.")
    }

    func testResponseBecomesADraft() async throws {
        StubProtocol.response = (200, Self.messageResponse(Self.migraine))
        let d = try await Self.stubbedExtractor().extract("…", now: Self.now)
        XCTAssertEqual(d.type, .migraine)
        XCTAssertEqual(d.start, ExtractorTests.date("2026-11-15T08:00"))
        XCTAssertEqual(d.intensity, 7)
        XCTAssertNil(d.durationMinutes)
        XCTAssertEqual(d.symptoms, ["mučnina", "osjetljivost na svjetlo"], "only vocabulary symptoms")
        XCTAssertEqual(d.medications, [MedicationDraft(name: "ibuprofen", dose: nil, effect: .partial)], "brand → dictionary name")
    }

    func testOutOfRangeIntensityAndMissingStartAreNotGuessed() throws {
        var output = Self.migraine
        output["intensity"] = 12
        output["start"] = NSNull()
        let d = try ClaudeExtractor.draft(fromResponse: Self.messageResponse(output), now: Self.now, dictionary: .shared)
        XCTAssertNil(d.intensity)
        XCTAssertEqual(d.start, Self.now, "an attack without a start is recorded now")
    }

    func testRefusalAndHTTPErrorsThrowSoTheRulesTakeOver() async {
        StubProtocol.response = (200, Self.messageResponse(Self.migraine, stopReason: "refusal"))
        do { _ = try await Self.stubbedExtractor().extract("…", now: Self.now); XCTFail("refusal must throw") } catch {}
        StubProtocol.response = (401, Data("{}".utf8))
        do { _ = try await Self.stubbedExtractor().extract("…", now: Self.now); XCTFail("401 must throw") } catch {}
    }

    func testMergeKeepsClaudeAndFillsGapsFromRules() {
        let cloud = AttackDraft(type: .migraine, start: Self.now, intensity: nil,
                                medications: [MedicationDraft(name: "sumatriptan")], triggers: ["stres"])
        let rules = AttackDraft(type: .headache, start: Self.now.addingTimeInterval(-3600), intensity: 6,
                                medications: [MedicationDraft(name: "sumatriptan"), MedicationDraft(name: "ibuprofen")],
                                triggers: ["malo sna"])
        let d = ExtractionService.merge(cloud: cloud, rules: rules)
        XCTAssertEqual(d.type, .migraine)
        XCTAssertEqual(d.start, Self.now)
        XCTAssertEqual(d.intensity, 6)
        XCTAssertEqual(d.medications.map(\.name), ["sumatriptan", "ibuprofen"])
        XCTAssertEqual(d.triggers, ["stres", "malo sna"])
    }

    func testBuiltInKeyIgnoresEmptyAndUnexpandedValues() {
        XCTAssertNil(CloudExtraction.builtInKey(nil))
        XCTAssertNil(CloudExtraction.builtInKey(""))
        XCTAssertNil(CloudExtraction.builtInKey("$(ANTHROPIC_API_KEY)"))
        XCTAssertEqual(CloudExtraction.builtInKey(" sk-ant-x "), "sk-ant-x")
    }
}
