import XCTest
import SwiftData
@testable import NeuroDnevnik

/// The engine must reproduce `expected_stats` from data/demo_seed.json.
@MainActor
final class InsightsEngineTests: XCTestCase {
    private var container: ModelContainer!
    private var result: InsightsEngine.Result!
    private var attacks: [Attack] = []

    override func setUp() async throws {
        container = Persistence.makeInMemory()
        let context = container.mainContext
        try DemoSeeder.load(into: context)
        attacks = try context.fetch(FetchDescriptor<Attack>())
        let days = try context.fetch(FetchDescriptor<DailyContext>())
        let plan = try context.fetch(FetchDescriptor<TherapyPlan>()).first { $0.isProphylaxis }
        let w = InsightsEngine.window(months: 3, today: AppState.demoStart)
        result = InsightsEngine.compute(attacks: InsightsEngine.records(attacks), days: InsightsEngine.records(days),
                                        from: w.from, to: w.to, prophylaxisSince: plan?.since,
                                        isAcute: InsightsEngine.isAcute)
    }

    func testCounts() {
        XCTAssertEqual(result.attackCount, 14)
        XCTAssertTrue(result.hasEnoughData)
    }

    func testSleepCard() {
        XCTAssertEqual(result.sleep.afterShortNight, 11)       // "11 od 14"
        XCTAssertEqual(result.sleep.total, 14)
        XCTAssertEqual(result.sleep.shortNights, 22)
        XCTAssertTrue(result.sleep.isShown)
    }

    func testPressureCard() {
        XCTAssertEqual(result.pressure.onDropDays, 6)           // "6 od 14"
        XCTAssertEqual(result.pressure.dropDays, 14)
        XCTAssertTrue(result.pressure.isShown)
    }

    func testMedicationCard() {
        XCTAssertEqual(result.medication?.name, "sumatriptan")
        XCTAssertEqual(result.medication?.taken, 12)           // "9 od 12"
        XCTAssertEqual(result.medication?.helped, 9)
    }

    func testIntensityCard() throws {
        let i = try XCTUnwrap(result.intensity)
        XCTAssertEqual(i.before, 6.75, accuracy: 0.001)
        XCTAssertEqual(i.after, 5.8, accuracy: 0.001)
        XCTAssertEqual(Fmt.decimal(i.before), "6,8")
        XCTAssertEqual(Fmt.decimal(i.after), "5,8")
    }

    func testReportNumbers() throws {
        XCTAssertEqual(try XCTUnwrap(result.meanIntensity), 6.07, accuracy: 0.01)
        XCTAssertEqual(Fmt.decimal(try XCTUnwrap(result.meanIntensity)), "6,1")
        XCTAssertEqual(try XCTUnwrap(result.meanDurationHours), 4.5, accuracy: 0.001)
        XCTAssertEqual(result.weekly.map(\.count), [1, 0, 1, 1, 0, 1, 1, 1, 1, 0, 1, 2, 4])
        XCTAssertEqual(result.topTriggers, ["malo sna", "pad pritiska"])
    }

    func testNovemberStats() throws {
        let cal = AppCalendar.calendar
        let nov = attacks.filter { cal.component(.month, from: $0.date) == 11 }
        XCTAssertEqual(nov.count, 6)
        let mean = try XCTUnwrap(InsightsEngine.mean(nov.compactMap(\.intensity)))
        XCTAssertEqual(mean, 5.67, accuracy: 0.01)
        XCTAssertEqual(Fmt.decimal(mean), "5,7")
    }
}
