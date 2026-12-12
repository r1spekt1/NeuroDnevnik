import Foundation

/// Montenegrin (ijekavian) date and number formatting with fixed tables:
/// the system sr_Latn_ME formatter can produce ekavian forms.
nonisolated enum Fmt {
    static let months = ["januar", "februar", "mart", "april", "maj", "jun",
                         "jul", "avgust", "septembar", "oktobar", "novembar", "decembar"]
    static let monthsShort = ["jan", "feb", "mar", "apr", "maj", "jun",
                              "jul", "avg", "sep", "okt", "nov", "dec"]
    /// Locative for "u {month}" ("napada u novembru").
    static let monthsLocative = ["januaru", "februaru", "martu", "aprilu", "maju", "junu",
                                 "julu", "avgustu", "septembru", "oktobru", "novembru", "decembru"]
    /// Index = Calendar weekday − 1 (1 = Sunday).
    static let weekdays = ["nedjelja", "ponedjeljak", "utorak", "srijeda", "četvrtak", "petak", "subota"]
    /// Monday first, accusative for "u {day}" ("napada u četvrtak").
    static let weekdaysAccusative = ["ponedjeljak", "utorak", "srijedu", "četvrtak", "petak", "subotu", "nedjelju"]
    /// Monday first, one letter for chart labels.
    static let weekdaysLetter = ["P", "U", "S", "Č", "P", "S", "N"]

    static var cal: Calendar { AppCalendar.calendar }

    static func month(_ d: Date) -> String { months[cal.component(.month, from: d) - 1] }
    /// "nov"
    static func monthShort(_ d: Date) -> String { monthsShort[cal.component(.month, from: d) - 1] }
    static func monthLocative(_ d: Date) -> String { monthsLocative[cal.component(.month, from: d) - 1] }

    /// "15. novembar"
    static func dayMonth(_ d: Date) -> String {
        "\(cal.component(.day, from: d)). \(month(d))"
    }

    /// "Nedjelja, 15. novembar"
    static func weekdayDayMonth(_ d: Date) -> String {
        weekdays[cal.component(.weekday, from: d) - 1].capitalized + ", " + dayMonth(d)
    }

    /// "15. nov 2026"
    static func shortDate(_ d: Date, year: Bool = true) -> String {
        let c = cal.dateComponents([.day, .month, .year], from: d)
        let base = "\(c.day!). \(monthsShort[c.month! - 1])"
        return year ? base + " \(c.year!)" : base
    }

    /// "15. 11. 2026."
    static func numericDate(_ d: Date) -> String {
        let c = cal.dateComponents([.day, .month, .year], from: d)
        return "\(c.day!). \(c.month!). \(c.year!)."
    }

    /// "07:30"
    static func time(_ d: Date) -> String {
        let c = cal.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour!, c.minute!)
    }

    /// One decimal with a comma, rounding half away from zero: 6.75 → "6,8".
    static func decimal(_ x: Double) -> String {
        let r = (x * 10).rounded(.toNearestOrAwayFromZero) / 10
        return String(format: "%.1f", r).replacingOccurrences(of: ".", with: ",")
    }

    /// Hours: whole numbers without a decimal ("4"), otherwise one decimal ("4,5").
    static func hours(_ h: Double) -> String {
        let r = (h * 10).rounded(.toNearestOrAwayFromZero) / 10
        return r == r.rounded() ? String(Int(r)) : decimal(r)
    }

    /// Sleep: 5.17 h → "5 h 10 min"
    static func sleep(_ hours: Double) -> String {
        let total = Int((hours * 60).rounded())
        let h = total / 60, m = total % 60
        return m == 0 ? "\(h) h" : "\(h) h \(m) min"
    }

    /// Duration in minutes → "4 h", "4,5 h", "45 min"
    static func duration(_ minutes: Int) -> String {
        minutes < 60 ? "\(minutes) min" : "\(hours(Double(minutes) / 60)) h"
    }

    /// Capitalizes only the first letter.
    static func sentence(_ s: String) -> String {
        guard let f = s.first else { return s }
        return f.uppercased() + s.dropFirst()
    }
}

nonisolated enum AppCalendar {
    /// Gregorian, Monday first, device time zone.
    static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        c.locale = Locale(identifier: "sr_Latn_ME")
        return c
    }()
}
