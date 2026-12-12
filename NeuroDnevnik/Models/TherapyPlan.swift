import Foundation
import SwiftData

@Model
final class TherapyPlan {
    var name: String
    var dose: String
    /// "prophylaxis" | "acute"
    var role: String
    var hour: Int?
    var minute: Int?
    var since: Date?

    init(name: String, dose: String, role: String, hour: Int? = nil, minute: Int? = nil, since: Date? = nil) {
        self.name = name
        self.dose = dose
        self.role = role
        self.hour = hour
        self.minute = minute
        self.since = since
    }

    var isProphylaxis: Bool { role == "prophylaxis" }

    /// "08:00"
    var timeText: String? {
        guard let hour else { return nil }
        return String(format: "%02d:%02d", hour, minute ?? 0)
    }
}
