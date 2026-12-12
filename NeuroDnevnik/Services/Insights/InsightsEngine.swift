import Foundation

/// Simple, checkable statistics (docs/04-insights.md). No AI here.
nonisolated enum InsightsEngine {
    /// Value snapshot of an attack, so the engine stays independent of SwiftData.
    struct AttackRecord: Sendable {
        struct Med: Sendable { let name: String; let effect: MedEffect }
        let date: Date
        let type: AttackType
        let intensity: Int?
        let durationMinutes: Int?
        let medications: [Med]
        let triggers: [String]
    }

    struct DayRecord: Sendable {
        let day: Date
        let sleepHours: Double?
        let pressureChange24hHpa: Double?
    }

    struct SleepInsight: Sendable {
        let afterShortNight: Int   // X
        let total: Int             // Y
        let shortNights: Int
        let normalNights: Int
        /// Attacks per short night vs per normal night.
        var rateShort: Double { shortNights == 0 ? 0 : Double(afterShortNight) / Double(shortNights) }
        var rateNormal: Double { normalNights == 0 ? 0 : Double(total - afterShortNight) / Double(normalNights) }
        /// X/Y ≥ 0.5 and attacks after short nights at least twice as frequent.
        var isShown: Bool {
            total > 0 && Double(afterShortNight) / Double(total) >= 0.5 && rateShort >= 2 * rateNormal
        }
    }

    struct PressureInsight: Sendable {
        let onDropDays: Int
        let total: Int
        let dropDays: Int
        var isShown: Bool { onDropDays >= 3 }
    }

    struct MedicationInsight: Sendable {
        let name: String
        let taken: Int
        let helped: Int
    }

    struct IntensityInsight: Sendable {
        let before: Double
        let after: Double
        let since: Date
        var fell: Bool { after < before }
    }

    struct WeekBucket: Sendable, Identifiable {
        let start: Date
        let count: Int
        var id: Date { start }
    }

    struct Result: Sendable {
        let from: Date
        let to: Date
        let attackCount: Int
        let sleep: SleepInsight
        let pressure: PressureInsight
        let medication: MedicationInsight?
        let intensity: IntensityInsight?
        let meanIntensity: Double?
        let meanDurationHours: Double?
        let weekly: [WeekBucket]
        let topTriggers: [String]

        static let minimumAttacks = 8
        var hasEnoughData: Bool { attackCount >= Self.minimumAttacks }
    }

    static let shortSleepHours = 6.0
    static let pressureDropHpa = -5.0

    static var calendar: Calendar { AppCalendar.calendar }

    /// Window = the last `months` months up to the end of `today`.
    static func window(months: Int, today: Date) -> (from: Date, to: Date) {
        let start = calendar.startOfDay(for: today)
        let from = calendar.date(byAdding: .month, value: -months, to: start)!
        let to = calendar.date(byAdding: .day, value: 1, to: start)!
        return (from, to)
    }

    static func compute(attacks all: [AttackRecord], days allDays: [DayRecord], from: Date, to: Date,
                        prophylaxisSince: Date?, isAcute: (String) -> Bool) -> Result {
        let attacks = all.filter { $0.date >= from && $0.date < to }
        let days = allDays.filter { $0.day >= from && $0.day < to }
        let byDay = Dictionary(days.map { (calendar.startOfDay(for: $0.day), $0) }, uniquingKeysWith: { a, _ in a })
        func day(of a: AttackRecord) -> DayRecord? { byDay[calendar.startOfDay(for: a.date)] }

        // Sleep
        let sleepDays = days.compactMap(\.sleepHours)
        let shortNights = sleepDays.filter { $0 < shortSleepHours }.count
        let afterShort = attacks.filter { (day(of: $0)?.sleepHours).map { $0 < shortSleepHours } ?? false }.count
        let sleep = SleepInsight(afterShortNight: afterShort, total: attacks.count,
                                 shortNights: shortNights, normalNights: sleepDays.count - shortNights)

        // Pressure
        let dropDays = days.filter { ($0.pressureChange24hHpa ?? 0) < pressureDropHpa }.count
        let onDrop = attacks.filter { (day(of: $0)?.pressureChange24hHpa ?? 0) < pressureDropHpa }.count
        let pressure = PressureInsight(onDropDays: onDrop, total: attacks.count, dropDays: dropDays)

        // Most used acute medication
        let intakes = attacks.flatMap(\.medications).filter { isAcute($0.name) }
        let counts = Dictionary(grouping: intakes, by: \.name)
        let medication = counts.max { a, b in a.value.count < b.value.count || (a.value.count == b.value.count && a.key > b.key) }
            .map { MedicationInsight(name: $0.key, taken: $0.value.count, helped: $0.value.filter { $0.effect.helped }.count) }

        // Intensity before / from the start of prophylaxis
        var intensity: IntensityInsight?
        if let since = prophylaxisSince, since > from, since < to {
            let before = mean(attacks.filter { $0.date < since }.compactMap(\.intensity))
            let after = mean(attacks.filter { $0.date >= since }.compactMap(\.intensity))
            if let before, let after { intensity = IntensityInsight(before: before, after: after, since: since) }
        }

        return Result(from: from, to: to, attackCount: attacks.count, sleep: sleep, pressure: pressure,
                      medication: medication, intensity: intensity,
                      meanIntensity: mean(attacks.compactMap(\.intensity)),
                      meanDurationHours: mean(attacks.compactMap(\.durationMinutes).map { Double($0) / 60 }),
                      weekly: weekly(attacks, from: from, to: to),
                      topTriggers: topTriggers(attacks, sleepShown: sleep.isShown, pressureShown: pressure.isShown))
    }

    /// Mon–Sun buckets; a leading partial week without attacks is dropped.
    static func weekly(_ attacks: [AttackRecord], from: Date, to: Date) -> [WeekBucket] {
        guard var week = calendar.dateInterval(of: .weekOfYear, for: from)?.start else { return [] }
        var buckets: [WeekBucket] = []
        while week < to {
            let next = calendar.date(byAdding: .weekOfYear, value: 1, to: week)!
            buckets.append(WeekBucket(start: week, count: attacks.filter { $0.date >= week && $0.date < next }.count))
            week = next
        }
        if let first = buckets.first, first.start < from, first.count == 0 { buckets.removeFirst() }
        return buckets
    }

    /// "malo sna" / "pad pritiska" when their card is shown, then the most reported triggers.
    static func topTriggers(_ attacks: [AttackRecord], sleepShown: Bool, pressureShown: Bool, limit: Int = 2) -> [String] {
        var out: [String] = []
        if sleepShown { out.append("malo sna") }
        if pressureShown { out.append("pad pritiska") }
        let covered: Set<String> = ["malo sna", pressureShown ? "promjena vremena" : ""]
        let reported = Dictionary(grouping: attacks.flatMap(\.triggers), by: { $0 })
            .filter { !covered.contains($0.key) }
            .sorted { $0.value.count > $1.value.count || ($0.value.count == $1.value.count && $0.key < $1.key) }
            .map(\.key)
        out.append(contentsOf: reported.filter { !out.contains($0) })
        return Array(out.prefix(limit))
    }

    static func mean(_ xs: [Int]) -> Double? { xs.isEmpty ? nil : Double(xs.reduce(0, +)) / Double(xs.count) }
    static func mean(_ xs: [Double]) -> Double? { xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count) }
}

extension InsightsEngine {
    /// Snapshots from SwiftData models.
    static func records(_ attacks: [Attack]) -> [AttackRecord] {
        attacks.map { a in
            AttackRecord(date: a.date, type: a.type, intensity: a.intensity, durationMinutes: a.durationMinutes,
                         medications: a.medications.map { .init(name: $0.name, effect: $0.effect) },
                         triggers: a.triggers)
        }
    }

    static func records(_ days: [DailyContext]) -> [DayRecord] {
        days.map { DayRecord(day: $0.day, sleepHours: $0.sleepHours, pressureChange24hHpa: $0.pressureChange24hHpa) }
    }

    /// Acute = not a prophylaxis/antiepileptic in the dictionary (unknown names count as acute).
    static func isAcute(_ name: String) -> Bool {
        guard let e = MedicationDictionary.shared.entry(inn: name) else { return true }
        return e.role == "acute" || e.role == "rescue"
    }
}
