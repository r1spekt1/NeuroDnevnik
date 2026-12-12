import XCTest
@testable import NeuroDnevnik

/// Recorded on an iPhone 14 (iOS 27.2.1, hr-HR, on-device): after every pause the recognizer
/// closes the utterance (segments get real timestamps) and the next partial starts from empty.
final class TranscriptAccumulatorTests: XCTestCase {
    typealias Step = (text: String, isFinal: Bool, closedAt: Double?)

    private let recorded: [Step] = [
        ("Aura", false, nil),
        ("Aura u lijevom oku", false, nil),
        ("Aura u lijevom oku od 7:30", false, nil),
        ("Aura u lijevom oku od 7:30", false, 0.0),      // utterance closed after the pause
        ("Uzela", false, nil),
        ("Uzela sam suma", false, nil),
        ("Uzela sam suma", false, 7.17),
        ("Noćas", false, nil),
        ("Noćas sam spavala 5 h", false, nil),
        ("Noćas sam spavala 5 h", true, 12.48),
    ]

    func testKeepsEverySentenceAcrossPauses() {
        var acc = TranscriptAccumulator()
        var shown: [String] = []
        for s in recorded { shown.append(acc.add(s.text, isFinal: s.isFinal, closedAt: s.closedAt)) }
        XCTAssertEqual(shown[5], "Aura u lijevom oku od 7:30. Uzela sam suma")
        XCTAssertEqual(acc.text, "Aura u lijevom oku od 7:30. Uzela sam suma. Noćas sam spavala 5 h.")
    }

    func testRepeatedClosedResultIsNotDuplicated() {
        var acc = TranscriptAccumulator()
        _ = acc.add("Uzela sam", isFinal: false, closedAt: 7.17)
        _ = acc.add("Uzela sam sumatriptan", isFinal: true, closedAt: 7.17)
        XCTAssertEqual(acc.text, "Uzela sam sumatriptan.")
    }

    func testResetWithoutClosedResultStillKeepsText() {
        // Fallback when no timestamps arrive: a shorter partial with a different first word is a new sentence.
        var acc = TranscriptAccumulator()
        _ = acc.add("Migrena od jutros", isFinal: false, closedAt: nil)
        _ = acc.add("Jačina", isFinal: false, closedAt: nil)
        XCTAssertEqual(acc.text, "Migrena od jutros. Jačina")
    }
}
