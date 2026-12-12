import Foundation
import SwiftData

/// One row per calendar day.
@Model
final class DailyContext {
    /// startOfDay
    @Attribute(.unique) var day: Date
    /// The night BEFORE this day.
    var sleepHours: Double?
    var restingHR: Int?
    var steps: Int?
    /// Daily mean.
    var pressureMslHpa: Double?
    /// Today mean − yesterday mean.
    var pressureChange24hHpa: Double?
    var prophylaxisTaken: Bool
    /// "healthkit" | "open-meteo" | "demo" (comma-joined when mixed)
    var source: String

    init(day: Date, sleepHours: Double? = nil, restingHR: Int? = nil, steps: Int? = nil,
         pressureMslHpa: Double? = nil, pressureChange24hHpa: Double? = nil,
         prophylaxisTaken: Bool = false, source: String) {
        self.day = day
        self.sleepHours = sleepHours
        self.restingHR = restingHR
        self.steps = steps
        self.pressureMslHpa = pressureMslHpa
        self.pressureChange24hHpa = pressureChange24hHpa
        self.prophylaxisTaken = prophylaxisTaken
        self.source = source
    }
}
