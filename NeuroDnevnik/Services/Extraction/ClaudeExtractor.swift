import Foundation

/// Cloud extraction with Claude (Anthropic Messages API), for phones without Apple Intelligence.
/// Opt-in: used only when the user turns it on in Settings and has saved an API key.
/// Sends only the transcript text and the current time; no audio, no other data.
nonisolated struct ClaudeExtractor: Extractor {
    static let model = "claude-opus-5-5"
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!

    let apiKey: String
    var dictionary: MedicationDictionary = .shared
    var session: URLSession = .shared

    enum Failure: Error { case http(Int), refused, noText, badJSON }

    func extract(_ text: String, now: Date) async throws -> AttackDraft {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2026-10-21", forHTTPHeaderField: "anthropic-version")
        // Server-side fallback: a safety decline on health text is retried on another model in the same call.
        request.setValue("server-side-fallback-2026-07-01", forHTTPHeaderField: "anthropic-beta")
        request.httpBody = try JSONSerialization.data(withJSONObject: Self.body(text: text, now: now, dictionary: dictionary))

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 { throw Failure.http(http.statusCode) }
        return try Self.draft(fromResponse: data, now: now, dictionary: dictionary)
    }

    // MARK: Request

    static func body(text: String, now: Date, dictionary: MedicationDictionary) -> [String: Any] {
        [
            "model": model,
            "max_tokens": 8000,
            "fallbacks": "default",
            "output_config": ["effort": "low", "format": ["type": "json_schema", "schema": schema]],
            "system": instructions(now: now, dictionary: dictionary),
            "messages": [["role": "user", "content": text]],
        ]
    }

    static func instructions(now: Date, dictionary: MedicationDictionary) -> String {
        let meds = dictionary.entries.map { "\($0.inn) (\($0.aliases.joined(separator: ", ")))" }.joined(separator: "; ")
        return """
        You turn one spoken note from a migraine/epilepsy diary into a structured record. The note is in \
        Montenegrin/Serbian/Croatian (Latin script) and comes from on-device speech recognition, so it may have \
        recognition errors and no punctuation.

        Rules:
        - Fill a field only if the note says it. Never guess. Unsaid fields are null or empty.
        - start: local date-time "yyyy-MM-ddTHH:mm" when the attack started, resolved against NOW. "od jutros" = 08:00 today, \
        "od pola osam" = 07:30, "prije sat vremena" = NOW minus 1 hour. If the note describes an attack but gives no start, use NOW.
        - intensity: 1-10 only when said as intensity ("jačina sedam", "šest od deset", "osmica", "intenzitet 5"). \
        A bare number that could be a clock time stays null.
        - duration_minutes: only if said ("trajala je dva sata", "od devet do jedanaest" = 120).
        - medications: use the dictionary name (first name below). Speech recognition can cut a name after a take verb \
        ("uzela sam suma" = sumatriptan, "popio sam riza" = rizatriptan); restore it only when exactly one dictionary name fits. \
        dose only if said ("od četiristo" = "400 mg"). effect: none / partial / full if said, else unknown.
        - symptoms and triggers: only values from the allowed lists. "malo sna" when the note says a short night (under 6 h) or bad sleep.
        - sleep_hours: hours of sleep if said.
        - entered_by_caregiver: true when someone describes another person's attack ("sin je imao napad").
        - type: null when the note describes no attack.

        Dictionary (name (spoken forms)): \(meds)
        NOW = \(isoMinute.string(from: now))
        """
    }

    static var schema: [String: Any] {
        func nullable(_ t: [String: Any]) -> [String: Any] { ["anyOf": [t, ["type": "null"]]] }
        let medication: [String: Any] = [
            "type": "object",
            "properties": [
                "name": ["type": "string"],
                "dose": nullable(["type": "string"]),
                "effect": ["type": "string", "enum": ["none", "partial", "full", "unknown"]],
            ],
            "required": ["name", "dose", "effect"],
            "additionalProperties": false,
        ]
        return [
            "type": "object",
            "properties": [
                "type": nullable(["type": "string", "enum": AttackType.allCases.map(\.rawValue)]),
                "start": nullable(["type": "string"]),
                "intensity": nullable(["type": "integer"]),
                "duration_minutes": nullable(["type": "integer"]),
                "aura": ["type": "boolean"],
                "symptoms": ["type": "array", "items": ["type": "string", "enum": Vocabulary.symptoms]],
                "triggers": ["type": "array", "items": ["type": "string", "enum": Vocabulary.triggers]],
                "medications": ["type": "array", "items": medication],
                "sleep_hours": nullable(["type": "number"]),
                "entered_by_caregiver": ["type": "boolean"],
            ],
            "required": ["type", "start", "intensity", "duration_minutes", "aura", "symptoms", "triggers",
                         "medications", "sleep_hours", "entered_by_caregiver"],
            "additionalProperties": false,
        ]
    }

    // MARK: Response

    struct Output: Decodable {
        struct Medication: Decodable { let name: String; let dose: String?; let effect: String }
        let type: String?
        let start: String?
        let intensity: Int?
        let duration_minutes: Int?
        let aura: Bool
        let symptoms: [String]
        let triggers: [String]
        let medications: [Medication]
        let sleep_hours: Double?
        let entered_by_caregiver: Bool
    }

    private struct Response: Decodable {
        struct Block: Decodable { let type: String; let text: String? }
        let content: [Block]
        let stop_reason: String?
    }

    static func draft(fromResponse data: Data, now: Date, dictionary: MedicationDictionary) throws -> AttackDraft {
        let response = try JSONDecoder().decode(Response.self, from: data)
        if response.stop_reason == "refusal" { throw Failure.refused }
        guard let json = response.content.last(where: { $0.type == "text" })?.text else { throw Failure.noText }
        guard let output = try? JSONDecoder().decode(Output.self, from: Data(json.utf8)) else { throw Failure.badJSON }
        return draft(from: output, now: now, dictionary: dictionary)
    }

    /// Dictionary names, intensity 1-10, vocabulary-only symptoms and triggers.
    static func draft(from o: Output, now: Date, dictionary: MedicationDictionary) -> AttackDraft {
        var d = AttackDraft()
        d.type = o.type.flatMap(AttackType.init(rawValue:))
        d.start = o.start.flatMap { isoMinute.date(from: $0) }
        d.intensity = o.intensity.flatMap { (1...10).contains($0) ? $0 : nil }
        d.durationMinutes = o.duration_minutes.flatMap { $0 > 0 ? $0 : nil }
        d.aura = o.aura || d.type?.hasAura == true
        d.symptoms = o.symptoms.filter(Vocabulary.symptoms.contains)
        d.triggers = o.triggers.filter(Vocabulary.triggers.contains)
        d.reportedSleepHours = o.sleep_hours
        d.enteredBy = o.entered_by_caregiver ? .caregiver : .patient
        var seen = Set<String>()
        d.medications = o.medications.compactMap { m in
            let name = dictionary.canonicalName(m.name)
            guard seen.insert(name).inserted else { return nil }
            return MedicationDraft(name: name, dose: m.dose, effect: MedEffect(rawValue: m.effect) ?? .unknown)
        }
        if d.isAttack && d.start == nil { d.start = now }
        return d
    }

    static let isoMinute: DateFormatter = {
        let f = DateFormatter()
        f.calendar = AppCalendar.calendar
        f.timeZone = AppCalendar.calendar.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd'T'HH:mm"
        return f
    }()
}
