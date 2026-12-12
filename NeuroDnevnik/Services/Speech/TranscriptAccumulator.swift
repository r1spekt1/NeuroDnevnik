import Foundation

/// Joins the recognizer's utterances into one transcript.
///
/// Apple Speech (hr-HR) closes an utterance after a pause: that result's segments carry real
/// timestamps (`closedAt` = first segment's timestamp), and the next partial starts from empty.
/// Replacing the transcript with each result therefore kept only the last sentence.
nonisolated struct TranscriptAccumulator: Sendable {
    private var closed: [(start: Double?, text: String)] = []
    private var current = ""

    /// Closed utterances end with a full stop, so the extractor sees separate sentences.
    var text: String {
        (closed.map { Self.sentence($0.text) } + [current]).filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// - Parameter closedAt: the first segment's timestamp when the result closes an utterance, else nil.
    @discardableResult
    mutating func add(_ result: String, isFinal: Bool, closedAt: Double?) -> String {
        let result = result.trimmingCharacters(in: .whitespaces)
        if closedAt == nil, !current.isEmpty, Self.startsNewSentence(result, after: current) {
            // Fallback when no closing result arrived: keep what was said before.
            closed.append((nil, current))
        }
        current = result
        if closedAt != nil || isFinal {
            if let start = closedAt, let last = closed.last, last.start == start {
                closed[closed.count - 1].text = current      // the same utterance closed again
            } else {
                closed.append((closedAt, current))
            }
            current = ""
        }
        return text
    }

    mutating func reset() {
        closed = []
        current = ""
    }

    /// A shorter partial with a different first word means the recognizer started over.
    private static func startsNewSentence(_ new: String, after old: String) -> Bool {
        guard !new.isEmpty, new.count < old.count else { return false }
        return firstWord(new) != firstWord(old)
    }

    private static func sentence(_ s: String) -> String {
        guard let last = s.last, !".!?…".contains(last) else { return s }
        return s + "."
    }

    private static func firstWord(_ s: String) -> String {
        String(s.lowercased().prefix { $0.isLetter || $0.isNumber })
    }
}
