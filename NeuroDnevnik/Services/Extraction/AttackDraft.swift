import Foundation

/// The extractor's output. The confirm screen edits it; saving creates an `Attack`.
/// Fields that were not said stay nil — never guessed.
nonisolated struct AttackDraft: Sendable, Equatable {
    var type: AttackType?
    var start: Date?
    var intensity: Int?
    var durationMinutes: Int?
    var aura = false
    var symptoms: [String] = []
    var medications: [MedicationDraft] = []
    var triggers: [String] = []
    var enteredBy: EnteredBy = .patient
    /// Hours of sleep the user mentioned ("spavala sam pet sati"), shown next to "malo sna".
    var reportedSleepHours: Double?

    /// No type, no symptoms and no medications → "Nisam prepoznao napad" (no record).
    var isAttack: Bool { type != nil || !symptoms.isEmpty || !medications.isEmpty }
}

nonisolated struct MedicationDraft: Sendable, Equatable, Hashable {
    var name: String
    var dose: String?
    var effect: MedEffect = .unknown
}

/// Extracts a structured draft from a free-text (spoken) note.
nonisolated protocol Extractor: Sendable {
    func extract(_ text: String, now: Date) async throws -> AttackDraft
}

nonisolated enum ExtractorSource: String, Sendable {
    case foundationModels = "foundation-models"
    case cloud = "claude"
    case rules
    case manual

    var label: String {
        switch self {
        case .foundationModels: "AI na telefonu"
        case .cloud: "Claude (oblak)"
        case .rules: "pravila"
        case .manual: "ručni unos"
        }
    }
}
