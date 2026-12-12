import Foundation

/// Chooses the extractor: Foundation Models when available (8 s timeout), else rules.
/// The rules always run first, so there is always a result.
@MainActor
final class ExtractionService {
    struct Result {
        let draft: AttackDraft
        let source: ExtractorSource
    }

    static let timeout: Duration = .seconds(8)

    private let rules = RuleBasedExtractor()
    private let model = FoundationModelsExtractor()

    func extract(_ text: String, now: Date) async -> Result {
        let ruleDraft = rules.extractSync(text, now: now)
        guard FoundationModelsExtractor.isAvailable else { return Result(draft: ruleDraft, source: .rules) }
        do {
            let model = self.model
            let fm = try await withTimeout(Self.timeout) { try await model.extract(text, now: now) }
            return Result(draft: Self.merge(primary: ruleDraft, model: fm), source: .foundationModels)
        } catch {
            return Result(draft: ruleDraft, source: .rules)
        }
    }

    /// Rules first, the model only fills gaps.
    ///
    /// Measured on data/test_utterances.json (see NOTES.md) the on-device model guessed durations,
    /// picked medications from the instructions that were never said, and refused 9 of 15 sentences
    /// as sensitive. The rules never guess, so they own times, numbers, medications and who entered it.
    /// The model adds a type the rules missed and symptoms/triggers from the allowed vocabulary.
    nonisolated static func merge(primary rules: AttackDraft, model fm: AttackDraft) -> AttackDraft {
        var d = rules
        if d.type == nil, let type = fm.type, rules.isAttack || !fm.symptoms.isEmpty {
            d.type = type
            d.aura = d.aura || type.hasAura
        }
        d.symptoms = unique(rules.symptoms + fm.symptoms.filter(Vocabulary.symptoms.contains))
        d.triggers = unique(rules.triggers + fm.triggers.filter(Vocabulary.triggers.contains))
        if d.isAttack && d.start == nil { d.start = fm.start }
        return d
    }

    nonisolated private static func unique(_ items: [String]) -> [String] {
        var seen = Set<String>()
        return items.filter { seen.insert($0).inserted }
    }
}

struct TimeoutError: Error {}

/// Runs `operation`, throwing `TimeoutError` if it takes longer than `limit`.
nonisolated func withTimeout<T: Sendable>(_ limit: Duration, _ operation: @escaping @Sendable () async throws -> T) async throws -> T {
    try await withThrowingTaskGroup(of: T.self) { group in
        group.addTask { try await operation() }
        group.addTask {
            try await Task.sleep(for: limit)
            throw TimeoutError()
        }
        defer { group.cancelAll() }
        return try await group.next()!
    }
}
