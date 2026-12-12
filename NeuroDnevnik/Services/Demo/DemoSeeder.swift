import Foundation
import SwiftData

/// Loads `demo_seed.json` (Ana P., 14 attacks, 93 days of context) into SwiftData.
enum DemoSeeder {
    struct Seed: Decodable {
        struct Patient: Decodable {
            struct Plan: Decodable { let name: String; let dose: String; let time: String?; let since: String? }
            let first_name: String
            let last_initial: String
            let prophylaxis: Plan
            let acute_medication: Plan
        }
        struct SeedAttack: Decodable {
            struct Med: Decodable { let name: String; let dose: String?; let effect: String }
            let date: String
            let start_time: String
            let type: String
            let intensity: Int?
            let duration_hours: Double?
            let aura: Bool
            let symptoms: [String]
            let medications: [Med]
            let reported_triggers: [String]
            let entered_by: String
        }
        struct Day: Decodable {
            let date: String
            let sleep_hours: Double?
            let resting_hr: Int?
            let steps: Int?
            let pressure_msl_hpa: Double?
            let pressure_change_24h_hpa: Double?
            let propranolol_taken: Bool
        }
        let patient: Patient
        let attacks: [SeedAttack]
        let daily_context: [Day]
    }

    private static let seededKey = "demoSeeded"

    static func loadSeed(bundle: Bundle = .main) throws -> Seed {
        guard let url = bundle.url(forResource: "demo_seed", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(Seed.self, from: Data(contentsOf: url))
    }

    /// First launch: load the demo data once.
    static func seedIfNeeded(container: ModelContainer, appState: AppState, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: seededKey) else { return }
        do {
            try load(into: container.mainContext, appState: appState)
            defaults.set(true, forKey: seededKey)
        } catch {
            print("Demo seed failed: \(error)")
        }
    }

    /// Replaces all data with the demo data set.
    @discardableResult
    static func load(into context: ModelContext, appState: AppState? = nil, bundle: Bundle = .main) throws -> Seed {
        let seed = try loadSeed(bundle: bundle)
        try deleteAll(in: context)

        let p = seed.patient
        context.insert(TherapyPlan(name: p.prophylaxis.name, dose: p.prophylaxis.dose, role: "prophylaxis",
                                   hour: hm(p.prophylaxis.time)?.0, minute: hm(p.prophylaxis.time)?.1,
                                   since: p.prophylaxis.since.flatMap { date($0) }))
        context.insert(TherapyPlan(name: p.acute_medication.name, dose: p.acute_medication.dose, role: "acute"))

        for a in seed.attacks {
            guard let day = date(a.date), let (h, m) = hm(a.start_time) else { continue }
            let start = AppCalendar.calendar.date(bySettingHour: h, minute: m, second: 0, of: day)!
            let attack = Attack(createdAt: start, start: start,
                                durationMinutes: a.duration_hours.map { Int(($0 * 60).rounded()) },
                                type: AttackType(rawValue: a.type) ?? .other, intensity: a.intensity,
                                aura: a.aura, symptoms: a.symptoms, triggers: a.reported_triggers,
                                rawText: "", extractor: "demo",
                                enteredBy: EnteredBy(rawValue: a.entered_by) ?? .patient)
            context.insert(attack)
            for med in a.medications {
                let intake = MedicationIntake(name: med.name, dose: med.dose,
                                              effect: MedEffect(rawValue: med.effect) ?? .unknown, takenAt: start)
                context.insert(intake)
                intake.attack = attack
            }
        }

        let lastDay = seed.daily_context.last?.date
        for d in seed.daily_context {
            guard let day = date(d.date) else { continue }
            // The demo day starts at 07:12, before the 08:00 dose: leave it for the user to tick.
            let taken = d.date == lastDay ? false : d.propranolol_taken
            context.insert(DailyContext(day: day, sleepHours: d.sleep_hours, restingHR: d.resting_hr, steps: d.steps,
                                        pressureMslHpa: d.pressure_msl_hpa,
                                        pressureChange24hHpa: d.pressure_change_24h_hpa,
                                        prophylaxisTaken: taken, source: "demo"))
        }
        try context.save()

        if let appState {
            appState.firstName = p.first_name
            appState.lastInitial = p.last_initial
            appState.useDemoDate = true
            appState.dataVersion += 1
        }
        return seed
    }

    static func deleteAll(in context: ModelContext) throws {
        for m in try context.fetch(FetchDescriptor<MedicationIntake>()) { context.delete(m) }
        for a in try context.fetch(FetchDescriptor<Attack>()) { context.delete(a) }
        for d in try context.fetch(FetchDescriptor<DailyContext>()) { context.delete(d) }
        for t in try context.fetch(FetchDescriptor<TherapyPlan>()) { context.delete(t) }
        try context.save()
    }

    /// "2026-11-15" → local start of day
    static func date(_ s: String) -> Date? {
        let parts = s.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return AppCalendar.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// "07:30" → (7, 30)
    static func hm(_ s: String?) -> (Int, Int)? {
        guard let parts = s?.split(separator: ":").compactMap({ Int($0) }), parts.count == 2 else { return nil }
        return (parts[0], parts[1])
    }
}
