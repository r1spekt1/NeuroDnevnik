import Foundation
import CoreLocation

/// Daily mean sea-level pressure for a day and its change against the day before.
struct PressureDay: Sendable {
    let meanHpa: Double
    let change24hHpa: Double?
}

protocol WeatherService: Sendable {
    func pressure(latitude: Double, longitude: Double, day: Date) async throws -> PressureDay
}

/// Open-Meteo forecast endpoint (no API key). The only network call the app makes.
/// The location is rounded to 2 decimals before it leaves the phone.
struct OpenMeteoWeatherService: WeatherService {
    private struct Response: Decodable {
        struct Hourly: Decodable {
            let time: [String]
            let pressure_msl: [Double?]
        }
        let hourly: Hourly
    }

    func pressure(latitude: Double, longitude: Double, day: Date) async throws -> PressureDay {
        var c = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        c.queryItems = [
            .init(name: "latitude", value: String(format: "%.2f", latitude)),
            .init(name: "longitude", value: String(format: "%.2f", longitude)),
            .init(name: "hourly", value: "pressure_msl,temperature_2m,relative_humidity_2m"),
            .init(name: "past_days", value: "2"),
            .init(name: "forecast_days", value: "1"),
            .init(name: "timezone", value: TimeZone.current.identifier),
        ]
        var request = URLRequest(url: c.url!)
        request.timeoutInterval = 10
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let hourly = try JSONDecoder().decode(Response.self, from: data).hourly

        func mean(for date: Date) -> Double? {
            let prefix = Self.dayString(date)
            let values = zip(hourly.time, hourly.pressure_msl).compactMap { $0.hasPrefix(prefix) ? $1 : nil }
            return values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
        }
        let yesterday = AppCalendar.calendar.date(byAdding: .day, value: -1, to: day)!
        guard let today = mean(for: day) else { throw URLError(.cannotParseResponse) }
        return PressureDay(meanHpa: today, change24hHpa: mean(for: yesterday).map { today - $0 })
    }

    static func dayString(_ d: Date) -> String {
        let c = AppCalendar.calendar.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }
}

/// Approximate location for the weather; Podgorica when not allowed or unknown.
@MainActor
final class LocationProvider: NSObject, CLLocationManagerDelegate {
    static let podgorica = CLLocationCoordinate2D(latitude: 42.44, longitude: 19.26)
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D, Never>?

    func coordinate() async -> CLLocationCoordinate2D {
        manager.desiredAccuracy = kCLLocationAccuracyReduced
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.delegate = self
            manager.requestWhenInUseAuthorization()
            return await withCheckedContinuation { c in continuation = c }
        case .authorizedWhenInUse, .authorizedAlways:
            return manager.location?.coordinate ?? Self.podgorica
        default:
            return Self.podgorica
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        let location = manager.location?.coordinate
        Task { @MainActor in
            guard status != .notDetermined, let c = self.continuation else { return }
            self.continuation = nil
            let allowed = status == .authorizedWhenInUse || status == .authorizedAlways
            c.resume(returning: allowed ? (location ?? Self.podgorica) : Self.podgorica)
        }
    }
}
