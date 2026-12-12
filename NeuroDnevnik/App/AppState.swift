import Foundation
import Observation

/// App-wide state: the profile, the demo clock and transient UI messages.
@Observable
final class AppState {
    /// Demo "today": Sunday, 15 November 2026, 07:12 (as on the mockups).
    static let demoStart: Date = {
        AppCalendar.calendar.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 7, minute: 12))!
    }()

    private let defaults: UserDefaults
    /// The demo clock starts at 07:12 on launch and then runs in real time.
    private let launchedAt = Date()

    var useDemoDate: Bool { didSet { defaults.set(useDemoDate, forKey: Keys.demoDate) } }
    var firstName: String { didSet { defaults.set(firstName, forKey: Keys.firstName) } }
    var lastInitial: String { didSet { defaults.set(lastInitial, forKey: Keys.lastInitial) } }
    var onboardingDone: Bool { didSet { defaults.set(onboardingDone, forKey: Keys.onboarding) } }

    /// Short confirmation shown at the bottom of Home ("Zapis sačuvan").
    var toast: String?
    /// Bumped when data is replaced wholesale (demo reload, delete all) so views can refresh.
    var dataVersion = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        useDemoDate = defaults.object(forKey: Keys.demoDate) as? Bool ?? true
        firstName = defaults.string(forKey: Keys.firstName) ?? "Ana"
        lastInitial = defaults.string(forKey: Keys.lastInitial) ?? "P."
        onboardingDone = defaults.bool(forKey: Keys.onboarding)
    }

    var now: Date {
        useDemoDate ? Self.demoStart.addingTimeInterval(Date().timeIntervalSince(launchedAt)) : Date()
    }

    var today: Date { AppCalendar.calendar.startOfDay(for: now) }

    var initial: String { firstName.first.map { String($0).uppercased() } ?? "?" }

    func showToast(_ text: String) {
        toast = text
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.toast == text { self?.toast = nil }
        }
    }

    private enum Keys {
        static let demoDate = "demoDate"
        static let firstName = "firstName"
        static let lastInitial = "lastInitial"
        static let onboarding = "onboardingDone"
    }
}
