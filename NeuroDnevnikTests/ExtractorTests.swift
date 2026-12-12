import XCTest
@testable import NeuroDnevnik

/// Field-level accuracy of the rule-based extractor on data/test_utterances.json.
final class ExtractorTests: XCTestCase {
    struct File: Decodable { let cases: [Case] }
    struct Case: Decodable {
        let id: String
        let now: String
        let text: String
        let expected: Expected
    }
    struct Expected: Decodable {
        struct Med: Decodable { let name: String; let dose: String?; let effect: String? }
        let type: String?
        let start: String?
        let intensity: Int?
        let duration_minutes: Int?
        let aura: Bool
        let symptoms: [String]
        let medications: [Med]
        let triggers: [String]
        let entered_by: String?
    }

    static func loadCases() throws -> [Case] {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "test_utterances", withExtension: "json"))
        return try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).cases
    }

    static func date(_ s: String) -> Date {
        let f = DateFormatter()
        f.calendar = AppCalendar.calendar
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = AppCalendar.calendar.timeZone
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f.date(from: s)!
    }

    /// Compares one draft with the expected record; returns the names of the wrong fields.
    static func wrongFields(_ d: AttackDraft, _ e: Expected) -> [String] {
        var wrong: [String] = []
        if d.type?.rawValue != e.type { wrong.append("type") }
        if d.start != e.start.map(date) { wrong.append("start") }
        if d.intensity != e.intensity { wrong.append("intensity") }
        if d.durationMinutes != e.duration_minutes { wrong.append("duration") }
        if d.aura != e.aura { wrong.append("aura") }
        if Set(d.symptoms) != Set(e.symptoms) { wrong.append("symptoms") }
        let meds = d.medications.map { "\($0.name)|\($0.dose ?? "-")" }
        let expMeds = e.medications.map { "\($0.name)|\($0.dose ?? "-")" }
        if Set(meds) != Set(expMeds) { wrong.append("medications") }
        for m in e.medications {
            if let eff = m.effect, d.medications.first(where: { $0.name == m.name })?.effect.rawValue != eff {
                wrong.append("effect")
            }
        }
        if Set(d.triggers) != Set(e.triggers) { wrong.append("triggers") }
        if (e.entered_by ?? "patient") != d.enteredBy.rawValue { wrong.append("entered_by") }
        return wrong
    }

    func testRuleBasedAccuracy() throws {
        let cases = try Self.loadCases()
        let extractor = RuleBasedExtractor()
        let fields = ["type", "start", "intensity", "duration", "aura", "symptoms", "medications", "effect", "triggers", "entered_by"]
        var errors: [String: Int] = [:]
        var fullyCorrect = 0
        for c in cases {
            let draft = extractor.extractSync(c.text, now: Self.date(c.now))
            let wrong = Self.wrongFields(draft, c.expected)
            if wrong.isEmpty { fullyCorrect += 1 } else { print("[\(c.id)] wrong: \(wrong) → \(draft)") }
            for f in wrong { errors[f, default: 0] += 1 }
        }
        let n = cases.count
        print("RULES: \(fullyCorrect)/\(n) fully correct")
        for f in fields { print("RULES \(f): \(n - errors[f, default: 0])/\(n)") }

        for f in ["type", "start", "medications"] {
            let accuracy = Double(n - errors[f, default: 0]) / Double(n)
            XCTAssertGreaterThanOrEqual(accuracy, 0.9, "\(f) accuracy \(accuracy)")
        }
    }

    func testNotAnAttack() throws {
        let draft = RuleBasedExtractor().extractSync("Danas bez napada, sve ok.", now: Self.date("2026-11-29T20:00"))
        XCTAssertFalse(draft.isAttack)
        XCTAssertNil(draft.start)
    }

    func testDemoSentence() throws {
        let d = RuleBasedExtractor().extractSync(
            "Aura, cik-cak u lijevom oku od pola osam, uzela sam sumatriptan, noćas sam spavala pet sati.",
            now: Self.date("2026-11-15T07:35"))
        XCTAssertEqual(d.type, .migraineWithAura)
        XCTAssertEqual(d.start, Self.date("2026-11-15T07:30"))
        XCTAssertNil(d.intensity)
        XCTAssertEqual(d.medications.map(\.name), ["sumatriptan"])
        XCTAssertEqual(d.triggers, ["malo sna"])
        XCTAssertEqual(d.reportedSleepHours, 5)
    }

    /// What the hr-HR recognizer actually writes: clock times and hours in digits.
    func testRecognizerDigits() {
        let d = RuleBasedExtractor().extractSync(
            "Aura u lijevom oku od 7:30. Uzela sam sumatriptan. Noćas sam spavala 5 h.",
            now: Self.date("2026-11-15T07:35"))
        XCTAssertEqual(d.type, .migraineWithAura)
        XCTAssertEqual(d.start, Self.date("2026-11-15T07:30"))
        XCTAssertEqual(d.medications.map(\.name), ["sumatriptan"])
        XCTAssertEqual(d.triggers, ["malo sna"])
        XCTAssertEqual(d.reportedSleepHours, 5)
    }

    /// Without punctuation the sleep hours come from the number next to "spavala", not the clock time.
    func testRecognizerDigitsWithoutPunctuation() {
        let d = RuleBasedExtractor().extractSync(
            "Aura u lijevom oku od 7:30 uzela sam sumatriptan noćas sam spavala 5 h",
            now: Self.date("2026-11-15T07:35"))
        XCTAssertEqual(d.start, Self.date("2026-11-15T07:30"))
        XCTAssertEqual(d.reportedSleepHours, 5)
        XCTAssertEqual(d.triggers, ["malo sna"])
    }

    /// The recognizer can cut a drug name ("sumatriptan" → "suma"). After "uzela/popila sam" a unique
    /// dictionary prefix of at least 4 letters is completed; elsewhere it is not.
    func testTruncatedMedicationAfterTakeVerb() {
        let now = Self.date("2026-11-15T07:35")
        let x = RuleBasedExtractor()
        XCTAssertEqual(x.extractSync("Aura u lijevom oku od 7:30. Uzela sam suma. Noćas sam spavala 5 h.", now: now).medications.map(\.name), ["sumatriptan"])
        XCTAssertEqual(x.extractSync("Migrena od jutros, popio sam riza.", now: now).medications.map(\.name), ["rizatriptan"])
        XCTAssertEqual(x.extractSync("Migrena od jutros, uzela sam suma od 50 mg.", now: now).medications.first?.dose, "50 mg")
        // No take verb before it: not a medication.
        XCTAssertEqual(x.extractSync("Glavobolja poslije šetnje kroz šumu.", now: now).medications, [])
        // Too short or ambiguous prefixes are not completed.
        XCTAssertEqual(x.extractSync("Glavobolja, uzela sam tri.", now: now).medications, [])
    }

    func testMedicationInflection() {
        let dict = MedicationDictionary.shared
        XCTAssertEqual(dict.match(token: "sumatriptanom")?.inn, "sumatriptan")
        XCTAssertEqual(dict.match(token: "brufen")?.inn, "ibuprofen")
        XCTAssertNil(dict.match(token: "rizatriptan").flatMap { $0.inn == "sumatriptan" ? $0 : nil })
    }
}

/// The same 15 sentences through Foundation Models (+ merge with rules), when the model is available here.
final class FoundationModelsExtractorTests: XCTestCase {
    func testFoundationModelsAccuracy() async throws {
        try XCTSkipUnless(FoundationModelsExtractor.isAvailable, "Foundation Models not available: \(FoundationModelsExtractor.statusText)")
        let cases = try ExtractorTests.loadCases()
        let model = FoundationModelsExtractor()
        let rules = RuleBasedExtractor()
        var rawFull = 0, mergedFull = 0, failures = 0
        var rawErrors: [String: Int] = [:]
        for c in cases {
            let now = ExtractorTests.date(c.now)
            do {
                let fm = try await model.extract(c.text, now: now)
                let rawWrong = ExtractorTests.wrongFields(fm, c.expected)
                if rawWrong.isEmpty { rawFull += 1 } else { print("[FM \(c.id)] wrong: \(rawWrong) → \(fm)") }
                for f in rawWrong { rawErrors[f, default: 0] += 1 }
                let merged = ExtractionService.merge(primary: rules.extractSync(c.text, now: now), model: fm)
                let mergedWrong = ExtractorTests.wrongFields(merged, c.expected)
                if mergedWrong.isEmpty { mergedFull += 1 } else { print("[FM+rules \(c.id)] wrong: \(mergedWrong)") }
            } catch {
                failures += 1
                print("[FM \(c.id)] error: \(error)")
            }
        }
        print("FM raw: \(rawFull)/\(cases.count) fully correct, merged with rules: \(mergedFull)/\(cases.count), errors: \(failures)")
        for (f, n) in rawErrors.sorted(by: { $0.key < $1.key }) { print("FM raw \(f): \(cases.count - n)/\(cases.count)") }
    }
}
