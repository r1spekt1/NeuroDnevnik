import Foundation
import FoundationModels

/// Schema the on-device model fills (docs/02-data.md › Extraction schema).
@Generable
nonisolated struct GeneratedAttack {
    @Guide(description: "Attack type. One of: migraine, migraine_with_aura, headache, aura, seizure, other. Use null if the text describes no attack.")
    var type: String?
    @Guide(description: "Start as minutes relative to 'now' (negative = in the past). Example: 'od pola osam' when now is 07:35 → -5. 'od jutros' → start of morning 08:00. null if not said.")
    var startOffsetMinutes: Int?
    @Guide(description: "Pain intensity 1-10 only if the user said a number or word for it ('šestica' = 6, 'jaka' = 8). Otherwise null.", .range(1...10))
    var intensity: Int?
    @Guide(description: "Duration in minutes only if said. Otherwise null.")
    var durationMinutes: Int?
    var aura: Bool
    @Guide(description: "Symptoms in Montenegrin, lowercase, short: vidna aura, jednostrana bol, pulsirajuća bol, mučnina, povraćanje, osjetljivost na svjetlo, osjetljivost na zvuk, ukočenost, trzanje, bez reakcije")
    var symptoms: [String]
    var medications: [GeneratedMedication]
    @Guide(description: "Triggers the user mentioned, Montenegrin: malo sna, stres, alkohol, promjena vremena, preskočen obrok, dehidracija, ekran, menstruacija")
    var triggers: [String]
    var enteredByCaregiver: Bool
}

@Generable
nonisolated struct GeneratedMedication {
    @Guide(description: "Medication name as said; it will be matched to the dictionary")
    var name: String
    var dose: String?
    @Guide(description: "Effect if said: none, partial, full; otherwise unknown")
    var effect: String
}

/// Apple Foundation Models on the device. Needs an Apple Intelligence device (iPhone 15 Pro or newer)
/// with Apple Intelligence on; otherwise `ExtractionService` uses the rules.
nonisolated struct FoundationModelsExtractor: Extractor {
    var dictionary: MedicationDictionary = .shared
    var knownMedications = ["sumatriptan 50 mg", "propranolol 40 mg"]

    static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    /// For Settings: "AI na telefonu: dostupan" or why not.
    static var statusText: String {
        switch SystemLanguageModel.default.availability {
        case .available:
            return "AI na telefonu: dostupan"
        case .unavailable(.deviceNotEligible):
            return "AI na telefonu nije dostupan na ovom uređaju, koriste se pravila"
        case .unavailable(.appleIntelligenceNotEnabled):
            return "Apple Intelligence je isključen, koriste se pravila"
        case .unavailable(.modelNotReady):
            return "AI model se još preuzima, koriste se pravila"
        case .unavailable:
            return "AI na telefonu nije dostupan, koriste se pravila"
        }
    }

    func extract(_ text: String, now: Date) async throws -> AttackDraft {
        // Content tagging fits extraction; the permissive guardrails let health text
        // ("povraćala sam", "napad") through instead of refusing it as sensitive.
        let model = SystemLanguageModel(useCase: .contentTagging, guardrails: .permissiveContentTransformations)
        let session = LanguageModelSession(model: model, instructions: instructions(now: now))
        let response = try await session.respond(to: text, generating: GeneratedAttack.self)
        return map(response.content, now: now)
    }

    private func instructions(now: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return """
        You extract a structured migraine/seizure diary record from a short spoken note in Montenegrin (Serbo-Croatian, Latin script).
        Rules: Only fill a field if the user said it. Never guess intensity or duration. Times: convert to minutes relative to NOW.
        Symptoms and triggers: short Montenegrin phrases from the allowed list when possible.
        NOW = \(f.string(from: now)). Known medications of this user: \(knownMedications.joined(separator: ", ")).
        """
    }

    /// Post-processing: dictionary names, clamped intensity, absolute start, unknown enum values → nil.
    func map(_ g: GeneratedAttack, now: Date) -> AttackDraft {
        var d = AttackDraft()
        d.type = g.type.flatMap { AttackType(rawValue: $0.lowercased()) ?? (Self.camelTypes[$0.lowercased()]) }
        d.start = g.startOffsetMinutes.map { now.addingTimeInterval(Double($0) * 60) }
        d.intensity = g.intensity.map { min(10, max(1, $0)) }
        d.durationMinutes = g.durationMinutes.flatMap { $0 > 0 ? $0 : nil }
        d.aura = g.aura
        d.symptoms = Array(Set(g.symptoms.map { $0.lowercased() })).sorted()
        d.triggers = Array(Set(g.triggers.map { $0.lowercased() })).sorted()
        d.enteredBy = g.enteredByCaregiver ? .caregiver : .patient
        var seen = Set<String>()
        d.medications = g.medications.compactMap { m in
            let name = dictionary.canonicalName(m.name)
            guard seen.insert(name).inserted else { return nil }
            return MedicationDraft(name: name, dose: m.dose, effect: MedEffect(rawValue: m.effect.lowercased()) ?? .unknown)
        }
        if d.isAttack && d.start == nil { d.start = now }
        return d
    }

    private static let camelTypes = ["migrainewithaura": AttackType.migraineWithAura]
}
