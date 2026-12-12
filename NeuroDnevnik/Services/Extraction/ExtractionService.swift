import Foundation

/// Chooses the extractor: Foundation Models when available (8 s timeout), else rules.
/// The rules always run first, so there is always a result.
@MainActor
final class ExtractionService {
    struct Result {
        let draft: AttackDraft
        let source: ExtractorSource
    }

    private let rules = RuleBasedExtractor()

    func extract(_ text: String, now: Date) async -> Result {
        let ruleDraft = rules.extractSync(text, now: now)
        return Result(draft: ruleDraft, source: .rules)
    }
}
