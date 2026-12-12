import Foundation

nonisolated enum AttackType: String, Codable, CaseIterable, Identifiable, Sendable {
    case migraine
    case migraineWithAura = "migraine_with_aura"
    case headache
    case aura
    case seizure
    case other

    var id: String { rawValue }

    /// Montenegrin display name.
    var title: String {
        switch self {
        case .migraine: "Migrena"
        case .migraineWithAura: "Migrena sa aurom"
        case .headache: "Glavobolja"
        case .aura: "Aura"
        case .seizure: "Epileptični napad"
        case .other: "Drugo"
        }
    }

    var isMigraine: Bool { self == .migraine || self == .migraineWithAura }
    var hasAura: Bool { self == .migraineWithAura || self == .aura }
}

nonisolated enum MedEffect: String, Codable, CaseIterable, Sendable {
    case none, partial, full, unknown

    var title: String {
        switch self {
        case .none: "nije pomogao"
        case .partial: "djelimično pomogao"
        case .full: "pomogao"
        case .unknown: "efekat nije rečen"
        }
    }

    var helped: Bool { self == .full || self == .partial }
}

nonisolated enum EnteredBy: String, Codable, Sendable {
    case patient, caregiver
}
