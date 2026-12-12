import XCTest
@testable import NeuroDnevnik

/// The sentences in docs/07-test-recenice.md, read to the committee at the demo.
/// They use only medications the hr-HR recognizer spells right on the iPhone 14 (NOTES.md),
/// so each one must come out of the rules exactly as listed there.
final class CommitteeSentencesTests: XCTestCase {
    struct Sentence {
        let text: String
        let type: AttackType
        let start: String?
        var intensity: Int? = nil
        var duration: Int? = nil
        var symptoms: Set<String> = []
        var triggers: Set<String> = []
        var medications: [String] = []
        var effect: MedEffect? = nil
        var enteredBy: EnteredBy = .patient
    }

    static let now = "2026-11-15T10:00"

    static let sentences: [Sentence] = [
        Sentence(text: "Migrena od jutros, pulsira mi lijeva strana glave, imam mučninu i smeta mi svjetlo, jačina sedam. Pod stresom sam ovih dana i preskočila sam doručak. Popila sam ibuprofen i djelimično je pomogao.",
                 type: .migraine, start: "2026-11-15T08:00", intensity: 7,
                 symptoms: ["pulsirajuća bol", "jednostrana bol", "mučnina", "osjetljivost na svjetlo"],
                 triggers: ["stres", "preskočen obrok"], medications: ["ibuprofen"], effect: .partial),
        Sentence(text: "Vidim zvjezdice i treperenje od pola osam, sad me boli glava, jačina šest. Noćas sam spavala samo četiri sata. Uzela sam paracetamol.",
                 type: .migraineWithAura, start: "2026-11-15T07:30", intensity: 6,
                 symptoms: ["vidna aura"], triggers: ["malo sna"], medications: ["paracetamol"]),
        Sentence(text: "Glavobolja prije sat vremena, jačina četiri. Cijeli dan sam za kompjuterom i malo vode sam pila. Popila sam brufen i pomogao je.",
                 type: .headache, start: "2026-11-15T09:00", intensity: 4,
                 triggers: ["ekran", "dehidracija"], medications: ["ibuprofen"], effect: .full),
        Sentence(text: "Jaka migrena od sedam ujutru, povraćala sam, smeta mi buka i svjetlo, osmica. Sinoć sam pila crno vino. Paracetamol nije pomogao.",
                 type: .migraine, start: "2026-11-15T07:00", intensity: 8,
                 symptoms: ["povraćanje", "osjetljivost na zvuk", "osjetljivost na svjetlo"],
                 triggers: ["alkohol"], medications: ["paracetamol"], effect: MedEffect.none),
        Sentence(text: "Migrena je trajala od devet do jedanaest, jačina pet, mučnina. Uzela sam ibuprofen i pomogao je.",
                 type: .migraine, start: "2026-11-15T09:00", intensity: 5, duration: 120,
                 symptoms: ["mučnina"], medications: ["ibuprofen"], effect: .full),
        Sentence(text: "Migrena prije pola sata, pulsira mi glava, šest od deset. Promijenilo se vrijeme. Uzela sam kafetin.",
                 type: .migraine, start: "2026-11-15T09:30", intensity: 6,
                 symptoms: ["pulsirajuća bol"], triggers: ["promjena vremena"], medications: ["kofein + analgetik"]),
        Sentence(text: "Blaga glavobolja od jutros, trojka, dobila sam menstruaciju. Ništa nisam pila.",
                 type: .headache, start: "2026-11-15T08:00", intensity: 3, triggers: ["menstruacija"]),
        Sentence(text: "Sin je imao napad, ukočio se i trzao rukama oko dva minuta, nije reagovao, sad spava.",
                 type: .seizure, start: "2026-11-15T09:58", duration: 2,
                 symptoms: ["ukočenost", "trzanje", "bez reakcije"], enteredBy: .caregiver),
    ]

    func testEverySentenceComesOutAsListed() {
        let extractor = RuleBasedExtractor()
        for (i, s) in Self.sentences.enumerated() {
            let d = extractor.extractSync(s.text, now: ExtractorTests.date(Self.now))
            let n = i + 1
            XCTAssertEqual(d.type, s.type, "#\(n) type")
            XCTAssertEqual(d.start, s.start.map(ExtractorTests.date), "#\(n) start")
            XCTAssertEqual(d.intensity, s.intensity, "#\(n) intensity")
            XCTAssertEqual(d.durationMinutes, s.duration, "#\(n) duration")
            XCTAssertEqual(Set(d.symptoms), s.symptoms, "#\(n) symptoms")
            XCTAssertEqual(Set(d.triggers), s.triggers, "#\(n) triggers")
            XCTAssertEqual(d.medications.map(\.name), s.medications, "#\(n) medications")
            if let effect = s.effect {
                XCTAssertEqual(d.medications.first?.effect, effect, "#\(n) effect")
            }
            XCTAssertEqual(d.enteredBy, s.enteredBy, "#\(n) entered by")
        }
    }
}
