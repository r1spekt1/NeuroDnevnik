import Foundation
import SwiftData

@Model
final class MedicationIntake {
    /// INN from the dictionary when matched
    var name: String
    /// "50 mg"
    var dose: String?
    var effectRaw: String
    var takenAt: Date?
    var attack: Attack?

    init(name: String, dose: String?, effect: MedEffect, takenAt: Date?) {
        self.name = name
        self.dose = dose
        self.effectRaw = effect.rawValue
        self.takenAt = takenAt
    }

    var effect: MedEffect {
        get { MedEffect(rawValue: effectRaw) ?? .unknown }
        set { effectRaw = newValue.rawValue }
    }
}
