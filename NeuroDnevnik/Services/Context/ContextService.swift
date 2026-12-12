import Foundation
import SwiftData
import CoreLocation

/// Fills today's `DailyContext` from HealthKit and Open-Meteo (real date only; demo data stays as is).
@MainActor
final class ContextService {
    struct Outcome {
        var weather: Bool
        var health: Bool
    }

    private let weather: any WeatherService
    private let health: any ContextProvider
    private let location = LocationProvider()

    init(weather: any WeatherService = OpenMeteoWeatherService(), health: any ContextProvider = HealthKitService()) {
        self.weather = weather
        self.health = health
    }

    @discardableResult
    func refresh(day: Date, in context: ModelContext) async -> Outcome {
        let start = AppCalendar.calendar.startOfDay(for: day)
        let row = (try? context.fetch(FetchDescriptor<DailyContext>(predicate: #Predicate { $0.day == start })))?.first
            ?? { let r = DailyContext(day: start, source: ""); context.insert(r); return r }()

        var sources = Set(row.source.split(separator: ",").map(String.init).filter { !$0.isEmpty })
        var outcome = Outcome(weather: false, health: false)

        let coord = await location.coordinate()
        if let p = try? await weather.pressure(latitude: coord.latitude, longitude: coord.longitude, day: start) {
            row.pressureMslHpa = p.meanHpa
            row.pressureChange24hHpa = p.change24hHpa
            sources.insert("open-meteo")
            outcome.weather = true
        }

        let h = await health.snapshot(for: start)
        if h.sleepHours != nil || h.restingHR != nil || h.steps != nil {
            row.sleepHours = h.sleepHours ?? row.sleepHours
            row.restingHR = h.restingHR ?? row.restingHR
            row.steps = h.steps ?? row.steps
            sources.insert("healthkit")
            outcome.health = true
        }

        row.source = sources.sorted().joined(separator: ",")
        try? context.save()
        return outcome
    }
}
