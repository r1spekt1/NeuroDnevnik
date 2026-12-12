import XCTest
import SwiftData
@testable import NeuroDnevnik

/// The engine must reproduce `expected_stats` from data/demo_seed.json.
@MainActor
final class InsightsEngineTests: XCTestCase {
    private var container: ModelContainer!
    private var result: InsightsEngine.Result!
    private var attacks: [Attack] = []
    private var days: [DailyContext] = []
    private var plan: TherapyPlan?

    override func setUp() async throws {
        container = Persistence.makeInMemory()
        let context = container.mainContext
        try DemoSeeder.load(into: context)
        attacks = try context.fetch(FetchDescriptor<Attack>())
        days = try context.fetch(FetchDescriptor<DailyContext>())
        plan = try context.fetch(FetchDescriptor<TherapyPlan>()).first { $0.isProphylaxis }
        result = compute(months: 3)
    }

    private func compute(months: Int) -> InsightsEngine.Result {
        let w = InsightsEngine.window(months: months, today: AppState.demoStart)
        return InsightsEngine.compute(attacks: InsightsEngine.records(attacks), days: InsightsEngine.records(days),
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

    // MARK: Deeper statistics (3-month window)

    func testEveryAcuteMedication() {
        XCTAssertEqual(result.medications.map(\.name), ["sumatriptan", "ibuprofen"])
        XCTAssertEqual(result.medications.map(\.taken), [12, 2])
        XCTAssertEqual(result.medications.map(\.helped), [9, 2])
    }

    func testDayParts() throws {
        XCTAssertEqual(result.dayParts, [0, 7, 6, 1])           // noć, jutro, popodne, veče
        let peak = try XCTUnwrap(InsightsEngine.Peak(result.dayParts))
        XCTAssertEqual(InsightsEngine.DayPart(rawValue: peak.index), .morning)
        XCTAssertEqual(peak.count, 7)                            // "7 od 14 … ujutru"
    }

    func testWeekdays() throws {
        XCTAssertEqual(result.weekdays, [2, 0, 1, 9, 1, 0, 1])  // pon … ned
        let peak = try XCTUnwrap(InsightsEngine.Peak(result.weekdays))
        XCTAssertEqual(Fmt.weekdaysAccusative[peak.index], "četvrtak")
        XCTAssertEqual(peak.count, 9)
    }

    func testDurationByType() {
        let d = result.durationByType
        XCTAssertEqual(d.map(\.type), [.migraine, .migraineWithAura, .headache])
        XCTAssertEqual(d.map(\.count), [8, 4, 2])
        XCTAssertEqual(d.map { Fmt.hours($0.meanHours) }, ["4,4", "6", "2"])
    }

    func testTriggerPair() throws {
        let p = try XCTUnwrap(result.triggerPair)
        XCTAssertEqual([p.first, p.second], ["malo sna", "pad pritiska"])
        XCTAssertEqual(p.count, 6)
    }

    func testMonthlyDropsLeadingPartialMonth() {
        // Window 15. 8. – 15. 11.: August is partial, so the months are Sep, Oct, Nov.
        XCTAssertEqual(result.monthly.map { AppCalendar.calendar.component(.month, from: $0.start) }, [9, 10, 11])
        XCTAssertEqual(result.monthly.map(\.count), [3, 4, 6])
    }

    // MARK: Six months (the whole demo history)

    func testSixMonthsCards() throws {
        let r = compute(months: 6)
        XCTAssertEqual(r.attackCount, 29)
        XCTAssertEqual(r.sleep.afterShortNight, 21)
        XCTAssertTrue(r.sleep.isShown)
        XCTAssertEqual(r.pressure.onDropDays, 12)
        XCTAssertEqual(r.medications.map(\.name), ["sumatriptan", "ibuprofen", "paracetamol"])
        XCTAssertEqual(r.medications.map(\.taken), [25, 4, 1])
        XCTAssertEqual(r.medications.map(\.helped), [18, 3, 0])
        let i = try XCTUnwrap(r.intensity)
        XCTAssertEqual(i.before, 7.06, accuracy: 0.01)
        XCTAssertEqual(i.after, 5.8, accuracy: 0.001)
        XCTAssertEqual(r.dayParts, [1, 14, 10, 4])
        XCTAssertEqual(r.triggerPair?.count, 9)
    }

    func testSixMonthsTrendShowsProphylaxis() {
        let m = compute(months: 6).monthly
        XCTAssertEqual(m.map { AppCalendar.calendar.component(.month, from: $0.start) }, [6, 7, 8, 9, 10, 11])
        XCTAssertEqual(m.map(\.count), [5, 5, 3, 3, 4, 6])
        XCTAssertEqual(m.map { $0.meanIntensity.map(Fmt.decimal) }, ["7,0", "7,0", "7,3", "6,7", "6,0", "5,7"])
        XCTAssertEqual(m.map(\.onProphylaxis), [false, false, false, false, true, true])
    }

    func testFactorCounts() {
        XCTAssertEqual(result.factorCounts.map(\.name), ["malo sna", "pad pritiska"])
        XCTAssertEqual(result.factorCounts.map(\.count), [11, 6])     // same as the SAN and PRITISAK cards
        let six = compute(months: 6).factorCounts.prefix(3)
        XCTAssertEqual(six.map(\.name), ["malo sna", "pad pritiska", "menstruacija"])
        XCTAssertEqual(six.map(\.count), [21, 12, 4])
    }

    func testReportSummaryForQR() throws {
        let plans = try container.mainContext.fetch(FetchDescriptor<TherapyPlan>())
        let summary = ReportService.makeData(attacks: attacks, contexts: days, plans: plans,
                                             patient: "Ana P.", months: 3, today: AppState.demoStart).summary
        XCTAssertTrue(summary.contains("Napada: 14; prosj. intenzitet 6,1/10; prosj. trajanje 4,5 h"))
        XCTAssertTrue(summary.contains("Česti okidači: malo sna, pad pritiska"))
        XCTAssertTrue(summary.hasSuffix("Zapažanja iz dnevnika, nisu dijagnoza."))
    }

    func testFactorsFoldWeatherIntoPressure() {
        let f = InsightsEngine.factors(reported: ["promjena vremena", "stres"], shortSleep: true, pressureDrop: false)
        XCTAssertEqual(f, ["pad pritiska", "stres", "malo sna"])
        XCTAssertNil(InsightsEngine.topPair([["malo sna", "stres"]]))   // one attack is not a pattern
    }
}
