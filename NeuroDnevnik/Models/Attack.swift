import Foundation
import SwiftData

@Model
final class Attack {
    var id: UUID
    var createdAt: Date
    /// nil = not said → ask
    var start: Date?
    /// nil = ask later
    var durationMinutes: Int?
    var typeRaw: String
    /// 1…10, nil = not said
    var intensity: Int?
    var aura: Bool
    /// Montenegrin, lowercase, e.g. "vidna aura"
    var symptoms: [String]
    /// Reported by the user, e.g. "malo sna"
    var triggers: [String]
    /// The original transcript, always kept.
    var rawText: String
    /// "foundation-models" | "rules" | "manual" | "demo"
    var extractor: String
    var enteredByRaw: String
    @Relationship(deleteRule: .cascade, inverse: \MedicationIntake.attack)
    var medications: [MedicationIntake] = []

    init(id: UUID = UUID(), createdAt: Date, start: Date?, durationMinutes: Int?, type: AttackType,
         intensity: Int?, aura: Bool, symptoms: [String], triggers: [String], rawText: String,
         extractor: String, enteredBy: EnteredBy) {
        self.id = id
        self.createdAt = createdAt
        self.start = start
        self.durationMinutes = durationMinutes
        self.typeRaw = type.rawValue
        self.intensity = intensity
        self.aura = aura
        self.symptoms = symptoms
        self.triggers = triggers
        self.rawText = rawText
        self.extractor = extractor
        self.enteredByRaw = enteredBy.rawValue
    }

    var type: AttackType {
        get { AttackType(rawValue: typeRaw) ?? .other }
        set { typeRaw = newValue.rawValue }
    }

    var enteredBy: EnteredBy {
        get { EnteredBy(rawValue: enteredByRaw) ?? .patient }
        set { enteredByRaw = newValue.rawValue }
    }

    /// When the attack happened, for sorting and day grouping.
    var date: Date { start ?? createdAt }

    /// "Migrena sa aurom · 6/10"
    var titleWithIntensity: String {
        intensity.map { "\(type.title) · \($0)/10" } ?? type.title
    }

    var mainMedication: MedicationIntake? { medications.first }
}
