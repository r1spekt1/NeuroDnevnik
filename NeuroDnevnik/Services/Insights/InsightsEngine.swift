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

    /// One calendar month: attack count and mean intensity (prophylaxis effect over time).
    struct MonthBucket: Sendable, Identifiable {
        let start: Date
        let count: Int
        let meanIntensity: Double?
        let onProphylaxis: Bool
        var id: Date { start }
    }

    /// When attacks start, in four 6-hour parts of the day.
    enum DayPart: Int, CaseIterable, Sendable {
        case night, morning, afternoon, evening

        init(hour: Int) { self = DayPart(rawValue: min(max(hour, 0), 23) / 6)! }

        var title: String { ["noć", "jutro", "popodne", "veče"][rawValue] }
        /// "napada počinje {when}"
        var when: String { ["noću (0–6 h)", "ujutru (6–12 h)", "popodne (12–18 h)", "uveče (18–24 h)"][rawValue] }
    }

    struct TypeDuration: Sendable {
        let type: AttackType
        let count: Int
        let meanHours: Double
    }

    /// How many attacks had a factor (measured or reported).
    struct FactorCount: Sendable {
        let name: String
        let count: Int
    }

    /// Two factors (measured or reported) present together before the same attacks.
    struct TriggerPair: Sendable {
        let first: String
        let second: String
        let count: Int
    }

    /// The largest count and its index; ties go to the earlier index, nil when all are 0.
    struct Peak: Sendable {
        let index: Int
        let count: Int

        init?(_ counts: [Int]) {
            guard let top = counts.max(), top > 0 else { return nil }
            index = counts.firstIndex(of: top)!
            count = top
        }
    }

    struct Result: Sendable {
        let from: Date
        let to: Date
        let attackCount: Int
        let sleep: SleepInsight
        let pressure: PressureInsight
        /// Every acute medication, most taken first.
        let medications: [MedicationInsight]
        let intensity: IntensityInsight?
        let meanIntensity: Double?
        let meanDurationHours: Double?
        let weekly: [WeekBucket]
        let topTriggers: [String]
        /// Counts by `DayPart.rawValue`.
        let dayParts: [Int]
        /// Counts Monday … Sunday.
        let weekdays: [Int]
        let durationByType: [TypeDuration]
        /// Every factor, most frequent first.
        let factorCounts: [FactorCount]
        let triggerPair: TriggerPair?
        let monthly: [MonthBucket]

        /// The most used acute medication (TERAPIJA card).
        var medication: MedicationInsight? { medications.first }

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
        func afterShortNight(_ a: AttackRecord) -> Bool { (day(of: a)?.sleepHours).map { $0 < shortSleepHours } ?? false }
        func onDropDay(_ a: AttackRecord) -> Bool { (day(of: a)?.pressureChange24hHpa ?? 0) < pressureDropHpa }

        // Sleep
        let sleepDays = days.compactMap(\.sleepHours)
        let shortNights = sleepDays.filter { $0 < shortSleepHours }.count
        let afterShort = attacks.filter(afterShortNight).count
        let sleep = SleepInsight(afterShortNight: afterShort, total: attacks.count,
                                 shortNights: shortNights, normalNights: sleepDays.count - shortNights)

        // Pressure
        let dropDays = days.filter { ($0.pressureChange24hHpa ?? 0) < pressureDropHpa }.count
        let onDrop = attacks.filter(onDropDay).count
        let pressure = PressureInsight(onDropDays: onDrop, total: attacks.count, dropDays: dropDays)

        // Acute medications, most taken first
        let intakes = attacks.flatMap(\.medications).filter { isAcute($0.name) }
        let medications: [MedicationInsight] = Dictionary(grouping: intakes, by: \.name)
            .map { name, list in MedicationInsight(name: name, taken: list.count, helped: list.filter(\.effect.helped).count) }
            .sorted { a, b in a.taken != b.taken ? a.taken > b.taken : a.name < b.name }

        let factorSets = attacks.map {
            factors(reported: $0.triggers, shortSleep: afterShortNight($0), pressureDrop: onDropDay($0))
        }

        // Intensity before / from the start of prophylaxis
        var intensity: IntensityInsight?
        if let since = prophylaxisSince, since > from, since < to {
            let before = mean(attacks.filter { $0.date < since }.compactMap(\.intensity))
            let after = mean(attacks.filter { $0.date >= since }.compactMap(\.intensity))
            if let before, let after { intensity = IntensityInsight(before: before, after: after, since: since) }
        }

        return Result(from: from, to: to, attackCount: attacks.count, sleep: sleep, pressure: pressure,
                      medications: medications, intensity: intensity,
                      meanIntensity: mean(attacks.compactMap(\.intensity)),
                      meanDurationHours: mean(attacks.compactMap(\.durationMinutes).map { Double($0) / 60 }),
                      weekly: weekly(attacks, from: from, to: to),
                      topTriggers: topTriggers(attacks, sleepShown: sleep.isShown, pressureShown: pressure.isShown),
                      dayParts: counts(attacks, buckets: DayPart.allCases.count, slot: dayPart),
                      weekdays: counts(attacks, buckets: 7, slot: weekday),
                      durationByType: durationByType(attacks),
                      factorCounts: factorCounts(factorSets),
                      triggerPair: topPair(factorSets),
                      monthly: monthly(attacks, from: from, to: to, prophylaxisSince: prophylaxisSince))
    }

    static func dayPart(_ a: AttackRecord) -> Int { DayPart(hour: calendar.component(.hour, from: a.date)).rawValue }
    /// 0 = Monday … 6 = Sunday.
    static func weekday(_ a: AttackRecord) -> Int { (calendar.component(.weekday, from: a.date) + 5) % 7 }

    /// Attacks counted into `buckets` slots by `slot`.
    static func counts(_ attacks: [AttackRecord], buckets: Int, slot: (AttackRecord) -> Int) -> [Int] {
        var out = Array(repeating: 0, count: buckets)
        for a in attacks { out[slot(a)] += 1 }
        return out
    }

    /// Calendar months inside the window; a leading partial month is dropped (as in `weekly`).
    static func monthly(_ attacks: [AttackRecord], from: Date, to: Date, prophylaxisSince: Date?) -> [MonthBucket] {
        guard var month = calendar.dateInterval(of: .month, for: from)?.start else { return [] }
        if month < from { month = calendar.date(byAdding: .month, value: 1, to: month)! }
        let prophylaxisMonth = prophylaxisSince.flatMap { calendar.dateInterval(of: .month, for: $0)?.start }
        var out: [MonthBucket] = []
        while month < to {
            let next = calendar.date(byAdding: .month, value: 1, to: month)!
            let inMonth = attacks.filter { $0.date >= month && $0.date < next }
            out.append(MonthBucket(start: month, count: inMonth.count, meanIntensity: mean(inMonth.compactMap(\.intensity)),
                                   onProphylaxis: prophylaxisMonth.map { month >= $0 } ?? false))
            month = next
        }
        return out
    }

    /// Mean duration per attack type (known durations only), most frequent type first.
    static func durationByType(_ attacks: [AttackRecord]) -> [TypeDuration] {
        Dictionary(grouping: attacks.filter { $0.durationMinutes != nil }, by: \.type)
            .map { type, list in
                TypeDuration(type: type, count: list.count,
                             meanHours: mean(list.compactMap(\.durationMinutes).map { Double($0) / 60 })!)
            }
            .sorted { a, b in a.count != b.count ? a.count > b.count : a.type.rawValue < b.type.rawValue }
    }

    /// "malo sna" / "pad pritiska" from the day's data plus the reported triggers;
    /// a reported "promjena vremena" counts as "pad pritiska" (same factor, as in `topTriggers`).
    static func factors(reported: [String], shortSleep: Bool, pressureDrop: Bool) -> Set<String> {
        var out = Set(reported.map { $0 == "promjena vremena" ? "pad pritiska" : $0 })
        if shortSleep { out.insert("malo sna") }
        if pressureDrop { out.insert("pad pritiska") }
        return out
    }

    static func factorCounts(_ factors: [Set<String>]) -> [FactorCount] {
        Dictionary(grouping: factors.flatMap { $0 }, by: { $0 })
            .map { FactorCount(name: $0.key, count: $0.value.count) }
            .sorted { a, b in a.count != b.count ? a.count > b.count : a.name < b.name }
    }

    /// The pair of factors seen together before the most attacks (at least 2).
    static func topPair(_ factors: [Set<String>]) -> TriggerPair? {
        var counts: [[String]: Int] = [:]
        for set in factors {
            let f = set.sorted()
            for i in f.indices { for j in f.indices where j > i { counts[[f[i], f[j]], default: 0] += 1 } }
        }
        return counts.filter { $0.value >= 2 }
            .min { a, b in a.value != b.value ? a.value > b.value : a.key.lexicographicallyPrecedes(b.key) }
            .map { TriggerPair(first: $0.key[0], second: $0.key[1], count: $0.value) }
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
