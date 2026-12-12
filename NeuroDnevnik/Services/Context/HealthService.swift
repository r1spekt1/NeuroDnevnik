import Foundation
import HealthKit

struct HealthSnapshot: Sendable {
    var sleepHours: Double?
    var restingHR: Int?
    var steps: Int?
}

/// Sleep, resting heart rate and steps for a day.
protocol ContextProvider: Sendable {
    var isAvailable: Bool { get }
    func snapshot(for day: Date) async -> HealthSnapshot
}

/// HealthKit, read-only. In the simulator there is no data: the app keeps the demo context.
struct HealthKitService: ContextProvider {
    private let store = HKHealthStore()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func snapshot(for day: Date) async -> HealthSnapshot {
        guard isAvailable else { return HealthSnapshot() }
        let sleepType = HKCategoryType(.sleepAnalysis)
        let hrType = HKQuantityType(.restingHeartRate)
        let stepsType = HKQuantityType(.stepCount)
        do {
            try await store.requestAuthorization(toShare: [], read: [sleepType, hrType, stepsType])
        } catch {
            return HealthSnapshot()
        }
        let cal = AppCalendar.calendar
        let start = cal.startOfDay(for: day)
        let end = cal.date(byAdding: .day, value: 1, to: start)!
        async let sleep = sleepHours(nightBefore: start)
        async let hr = average(hrType, unit: HKUnit.count().unitDivided(by: .minute()), from: start, to: end)
        async let steps = sum(stepsType, unit: .count(), from: start, to: end)
        return await HealthSnapshot(sleepHours: sleep, restingHR: hr.map { Int($0.rounded()) }, steps: steps.map { Int($0) })
    }

    /// Asleep time between 18:00 the day before and 12:00 on `day`.
    private func sleepHours(nightBefore day: Date) async -> Double? {
        let cal = AppCalendar.calendar
        let from = cal.date(byAdding: .hour, value: -6, to: day)!
        let to = cal.date(byAdding: .hour, value: 12, to: day)!
        let predicate = HKQuery.predicateForSamples(withStart: from, end: to)
        let descriptor = HKSampleQueryDescriptor(predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: predicate)],
                                                 sortDescriptors: [])
        guard let samples = try? await descriptor.result(for: store) else { return nil }
        let asleep = Set(HKCategoryValueSleepAnalysis.allAsleepValues.map(\.rawValue))
        let seconds = samples.filter { asleep.contains($0.value) }
            .reduce(0.0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
        return seconds > 0 ? seconds / 3600 : nil
    }

    private func average(_ type: HKQuantityType, unit: HKUnit, from: Date, to: Date) async -> Double? {
        let predicate = HKSamplePredicate.quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: from, end: to))
        let descriptor = HKStatisticsQueryDescriptor(predicate: predicate, options: .discreteAverage)
        return try? await descriptor.result(for: store)?.averageQuantity()?.doubleValue(for: unit)
    }

    private func sum(_ type: HKQuantityType, unit: HKUnit, from: Date, to: Date) async -> Double? {
        let predicate = HKSamplePredicate.quantitySample(type: type, predicate: HKQuery.predicateForSamples(withStart: from, end: to))
        let descriptor = HKStatisticsQueryDescriptor(predicate: predicate, options: .cumulativeSum)
        return try? await descriptor.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }
}
