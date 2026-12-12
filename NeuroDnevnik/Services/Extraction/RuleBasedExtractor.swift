import Foundation

/// Deterministic fallback extractor (< 0.5 s, no model). Always available.
/// Rules follow docs/02-data.md › "Rule-based fallback" and are tested against data/test_utterances.json.
nonisolated struct RuleBasedExtractor: Extractor {
    var dictionary: MedicationDictionary = .shared
    var calendar: Calendar = AppCalendar.calendar

    func extract(_ text: String, now: Date) async throws -> AttackDraft {
        extractSync(text, now: now)
    }

    func extractSync(_ text: String, now: Date) -> AttackDraft {
        // The recognizer writes clock times in digits ("od 7:30"): keep them as one token ("7h30").
        let norm = TextNormalizer.normalize(text)
            .replacingOccurrences(of: #"(\d{1,2})[:.](\d{2})\b"#, with: "$1h$2", options: .regularExpression)
        let clauses = norm
            .split { ".,;!?\n".contains($0) }
            .map { TextNormalizer.tokens(String($0)) }
            .filter { !$0.isEmpty }
        let tokens = clauses.flatMap { $0 }

        var draft = AttackDraft()
        draft.medications = medications(in: clauses)
        draft.intensity = intensity(tokens: tokens, text: norm)
        let timing = timing(tokens: tokens, now: now)
        draft.durationMinutes = timing.duration
        draft.symptoms = symptoms(tokens: tokens, text: norm)
        let sleep = sleepTrigger(clauses: clauses)
        draft.reportedSleepHours = sleep.hours
        draft.triggers = triggers(tokens: tokens, shortSleep: sleep.short)
        draft.enteredBy = isCaregiver(tokens: tokens, text: norm) ? .caregiver : .patient
        draft.aura = hasAura(tokens: tokens, text: norm)
        draft.type = type(tokens: tokens, text: norm, aura: draft.aura,
                          meds: draft.medications, intensity: draft.intensity)

        if draft.isAttack {
            if let start = timing.start {
                draft.start = start
            } else if let d = draft.durationMinutes {
                // "trajao je oko dva minuta" without a start: it just ended.
                draft.start = now.addingTimeInterval(-Double(d) * 60)
            } else {
                draft.start = now
            }
        }
        return draft
    }

    // MARK: - Type

    private func hasAura(tokens: [String], text: String) -> Bool {
        text.contains("cik-cak") || text.contains("cikcak") ||
            tokens.contains { $0.hasPrefix("aur") || $0.hasPrefix("zvjezdic") || $0.hasPrefix("treperen") || $0.hasPrefix("svjetlucan") } ||
            tokens.contains("vidim") && tokens.contains { $0.hasPrefix("zvjezd") || $0.hasPrefix("tack") || $0.hasPrefix("munj") }
    }

    /// Pain words that are not negated ("nema bola", "bez bola").
    private func hasPain(tokens: [String]) -> Bool {
        let painWords: Set<String> = ["bol", "bola", "boli", "bolove", "bolovi", "bolom", "boljelo", "boljela"]
        for (i, t) in tokens.enumerated() {
            let isPain = painWords.contains(t) || t.hasPrefix("glavobol") || t.hasPrefix("migren") || t.hasPrefix("pulsir")
            guard isPain else { continue }
            let prev = i > 0 ? tokens[i - 1] : ""
            if prev == "nema" || prev == "bez" { continue }
            return true
        }
        return false
    }

    private func type(tokens: [String], text: String, aura: Bool, meds: [MedicationDraft], intensity: Int?) -> AttackType? {
        let seizure = tokens.contains { $0.hasPrefix("grc") || $0.hasPrefix("trza") || $0.hasPrefix("ukoc") || $0.hasPrefix("konvulz") || $0.hasPrefix("epilept") }
            || text.contains("nije reagov") || text.contains("pao je") || text.contains("pala je")
        if seizure { return .seizure }

        let pain = hasPain(tokens: tokens)
        let migraineWord = tokens.contains { $0.hasPrefix("migren") }
        let tookTriptan = meds.contains { dictionary.entry(inn: $0.name)?.isTriptan == true }

        if aura {
            return pain || migraineWord || tookTriptan ? .migraineWithAura : .aura
        }
        if migraineWord { return .migraine }
        if pain {
            let oneSided = sideIndex(tokens) != nil
            let pulsing = tokens.contains { $0.hasPrefix("pulsir") }
            let nauseaAndLight = tokens.contains { $0.hasPrefix("mucnin") } && tokens.contains { $0.hasPrefix("svjetl") }
            return oneSided || pulsing || nauseaAndLight ? .migraine : .headache
        }
        let attackWord = tokens.enumerated().contains { i, t in
            t.hasPrefix("napad") && (i == 0 || tokens[i - 1] != "bez")
        }
        if attackWord {
            let acuteMed = meds.contains { dictionary.entry(inn: $0.name)?.role == "acute" }
            return acuteMed || intensity != nil ? .migraine : .other
        }
        return nil
    }

    /// Index of a side word ("lijevo", "desnog", "jednostrana", "jedna strana").
    private func sideIndex(_ tokens: [String]) -> Int? {
        for (i, t) in tokens.enumerated() {
            if t.hasPrefix("lijev") || t.hasPrefix("desn") || t.hasPrefix("jednostran") { return i }
            if t == "jedna", i + 1 < tokens.count, tokens[i + 1].hasPrefix("stran") { return i }
        }
        return nil
    }

    // MARK: - Symptoms

    private func symptoms(tokens: [String], text: String) -> [String] {
        var out: [String] = []
        func add(_ s: String) { if !out.contains(s) { out.append(s) } }
        let pain = hasPain(tokens: tokens)

        for (i, t) in tokens.enumerated() {
            if t.hasPrefix("aur") || t.hasPrefix("zvjezdic") || t.hasPrefix("treperen") || t == "cik" { add("vidna aura") }
            if t.hasPrefix("pulsir") { add("pulsirajuća bol") }
            if t.hasPrefix("mucnin") || t.hasPrefix("muci") { add("mučnina") }
            if t.hasPrefix("povrac") { add("povraćanje") }
            if t.hasPrefix("svjetl") { add("osjetljivost na svjetlo") }
            if t.hasPrefix("zvuk") || t.hasPrefix("buk") || t == "buci" { add("osjetljivost na zvuk") }
            if t.hasPrefix("ukoc") { add("ukočenost") }
            if t.hasPrefix("trza") { add("trzanje") }
            if i == sideIndex(tokens) {
                let nextIsEye = tokens.dropFirst(i + 1).prefix(2).contains { $0.hasPrefix("ok") }
                if pain || !nextIsEye {
                    add("jednostrana bol")
                } else {
                    add(t.hasPrefix("lijev") ? "lijevo oko" : "desno oko")
                }
            }
        }
        if text.contains("ne mogu da gledam") || text.contains("ne mogu gledat") { add("osjetljivost na svjetlo") }
        if text.contains("nije reagov") || text.contains("ne reaguje") { add("bez reakcije") }
        return out
    }

    // MARK: - Triggers

    /// "spavala sam pet sati", "nisam spavala skoro ništa" → short sleep (+ hours if said).
    private func sleepTrigger(clauses: [[String]]) -> (short: Bool, hours: Double?) {
        for clause in clauses {
            guard let i = clause.firstIndex(where: { $0.hasPrefix("spava") || $0.hasPrefix("nespava") || $0.hasPrefix("naspava") || $0 == "sna" }) else { continue }
            // The number closest to the sleep word ("spavala pet sati").
            var hours: Double?
            var bestDistance = Int.max
            for j in clause.indices {
                if let (n, _) = Numbers.parse(clause, at: j), n > 0, n <= 14, abs(j - i) < bestDistance {
                    hours = n
                    bestDistance = abs(j - i)
                }
            }
            let fewWords: Set<String> = ["malo", "nista", "skoro", "lose", "slabo", "nisam"]
            let short = (hours.map { $0 < 6 } ?? false) || clause.contains { fewWords.contains($0) } || clause[i].hasPrefix("nespava")
            if short { return (true, hours) }
            return (false, hours)
        }
        return (false, nil)
    }

    private func triggers(tokens: [String], shortSleep: Bool) -> [String] {
        var out: [String] = []
        func add(_ s: String) { if !out.contains(s) { out.append(s) } }
        if shortSleep { add("malo sna") }
        let alcohol: Set<String> = ["vino", "vina", "vinom", "pivo", "piva", "pivom"]
        let water: Set<String> = ["vode", "voda", "vodu"]
        for (i, t) in tokens.enumerated() {
            if t.hasPrefix("stres") || t.hasPrefix("nervoz") { add("stres") }
            if alcohol.contains(t) || t.hasPrefix("alkohol") || t.hasPrefix("rakij") { add("alkohol") }
            if t == "vrijeme" || t.hasPrefix("pritis") || t.hasPrefix("nevrijem") || t == "jugo" { add("promjena vremena") }
            if t.hasPrefix("preskoc") || t.hasPrefix("dorucak") || t.hasPrefix("gladn") ||
                (t == "nisam" && i + 1 < tokens.count && (tokens[i + 1] == "jela" || tokens[i + 1] == "jeo")) {
                add("preskočen obrok")
            }
            if water.contains(t) || t.hasPrefix("zedn") || t.hasPrefix("dehidr") { add("dehidracija") }
            if t.hasPrefix("ekran") || t.hasPrefix("kompjuter") || t.hasPrefix("racunar") || t.hasPrefix("monitor") { add("ekran") }
            if t.hasPrefix("menstru") || t.hasPrefix("mjesecnic") { add("menstruacija") }
        }
        return out
    }

    private func isCaregiver(tokens: [String], text: String) -> Bool {
        let people: Set<String> = ["sin", "sina", "sinu", "kcerka", "kcerku", "kcerki", "cerka", "cerku", "cerki", "dijete", "djete"]
        return tokens.contains { people.contains($0) } || text.contains("on je imao") || text.contains("ona je imala")
    }

    // MARK: - Intensity

    private func intensity(tokens: [String], text: String) -> Int? {
        // "jačina oko šest", "intenzitet 7"
        for (i, t) in tokens.enumerated() where t.hasPrefix("jacin") || t.hasPrefix("intenzit") {
            for j in (i + 1)..<min(i + 4, tokens.count) {
                if let (n, _) = Numbers.parse(tokens, at: j), n >= 1, n <= 10 { return Int(n) }
            }
        }
        // "7/10"
        if let r = text.range(of: #"(\d{1,2})\s*/\s*10"#, options: .regularExpression),
           let n = Int(text[r].split(separator: "/")[0].trimmingCharacters(in: .whitespaces)), (1...10).contains(n) {
            return n
        }
        // "šest od deset"
        for i in tokens.indices where i + 2 < tokens.count && tokens[i + 1] == "od" && (tokens[i + 2] == "deset" || tokens[i + 2] == "10") {
            if let (n, _) = Numbers.parse(tokens, at: i), n >= 1, n <= 10 { return Int(n) }
        }
        // "trojka", "šestica", "devetka"
        let grades: [(String, Int)] = [("jedinic", 1), ("dvojk", 2), ("trojk", 3), ("cetvork", 4), ("petic", 5),
                                       ("sestic", 6), ("sedmic", 7), ("osmic", 8), ("devetk", 9), ("desetk", 10)]
        for t in tokens {
            if let g = grades.first(where: { t.hasPrefix($0.0) }) { return g.1 }
        }
        return nil // "blaga", "jaka" alone: don't guess
    }

    // MARK: - Medications

    private func medications(in clauses: [[String]]) -> [MedicationDraft] {
        var out: [MedicationDraft] = []
        for clause in clauses {
            let effect = effect(in: clause)
            for (i, t) in clause.enumerated() {
                // Speech can cut a name ("uzela sam suma"): complete it only right after a take verb.
                let entry = dictionary.match(token: t) ?? (followsTakeVerb(clause, i) ? dictionary.completion(of: t) : nil)
                guard let e = entry, !out.contains(where: { $0.name == e.inn }) else { continue }
                out.append(MedicationDraft(name: e.inn, dose: dose(clause, after: i), effect: effect))
            }
        }
        return out
    }

    /// "uzela sam X", "popio X": a take verb one or two words before.
    private func followsTakeVerb(_ tokens: [String], _ i: Int) -> Bool {
        let verbs: Set<String> = ["uzela", "uzeo", "uzimam", "uzimala", "uzimao", "popila", "popio", "pila", "pio",
                                  "primila", "primio", "stavila", "stavio"]
        return tokens[max(0, i - 2)..<i].contains { verbs.contains($0) }
    }

    /// Dose right after the medication: "400 mg", "od četiristo" → "400 mg".
    private func dose(_ tokens: [String], after i: Int) -> String? {
        var j = i + 1
        while j < min(i + 5, tokens.count) {
            let t = tokens[j]
            if dictionary.match(token: t) != nil { return nil }
            if let r = t.range(of: #"^\d+(mg)$"#, options: .regularExpression) {
                return String(t[r].dropLast(2)) + " mg"
            }
            if let (n, used) = Numbers.parse(tokens, at: j) {
                let next = j + used < tokens.count ? tokens[j + used] : ""
                if next.hasPrefix("mg") || next.hasPrefix("miligram") || (j > 0 && tokens[j - 1] == "od" && n >= 50) {
                    return "\(Int(n)) mg"
                }
                return nil
            }
            j += 1
        }
        return nil
    }

    private func effect(in clause: [String]) -> MedEffect {
        let text = clause.joined(separator: " ")
        if text.contains("nije pomog") || text.contains("nisu pomog") || text.contains("bez efekta") || text.contains("nista nije pomog") { return .none }
        if text.contains("malo pomog") || text.contains("djelimicno") || text.contains("donekle") { return .partial }
        if text.contains("pomog") || text.contains("proslo") || text.contains("prosla") || text.contains("prosao") { return .full }
        return .unknown
    }

    // MARK: - Start and duration

    private enum DayPart { case morning, evening }

    private func timing(tokens: [String], now: Date) -> (start: Date?, duration: Int?) {
        var start: Date?
        var duration: Int?

        func dayPart(at j: Int) -> DayPart? {
            guard j < tokens.count else { return nil }
            let t = tokens[j]
            if t.hasPrefix("ujutr") || t == "jutros" { return .morning }
            if t.hasPrefix("uvec") || t.hasPrefix("navec") || t.hasPrefix("popodn") || t == "sinoc" || t == "noc" { return .evening }
            if t == "sati" || t == "h" { return dayPart(at: j + 1) }
            return nil
        }

        var i = 0
        while i < tokens.count {
            let t = tokens[i]
            let next = i + 1 < tokens.count ? tokens[i + 1] : ""

            if t == "od" {
                if next == "pola", let (h, used) = Numbers.parse(tokens, at: i + 2), (1...12).contains(Int(h)) {
                    // "od pola osam" = 07:30
                    start = start ?? resolve(hour: Int(h) - 1, minute: 30, part: dayPart(at: i + 2 + used), now: now)
                } else if next == "jutros" || next == "jutra" {
                    start = start ?? at(8, 0, daysAgo: 0, now: now)
                } else if next == "sinoc" {
                    start = start ?? at(22, 0, daysAgo: 1, now: now)
                } else if let c = clock(tokens, at: i + 1) {
                    let after = i + 1 + c.used
                    let unit = after < tokens.count ? tokens[after] : ""
                    if !(unit.hasPrefix("mg") || unit.hasPrefix("deset") || unit.hasPrefix("minut")) {
                        let part = dayPart(at: after)
                        let s = resolve(hour: c.hour, minute: c.minute, part: part, now: now)
                        start = start ?? s
                        // "od devet do jedanaest"
                        if after < tokens.count, tokens[after] == "do", let end = clock(tokens, at: after + 1) {
                            var span = (end.hour * 60 + end.minute) - (c.hour * 60 + c.minute)
                            if span <= 0 { span += 12 * 60 }
                            duration = duration ?? span
                        }
                    }
                }
            }

            // "prije N minuta/sati", "prije sat vremena", "prije pola sata"; "već dvadeset minuta"
            if t == "prije" || t == "vec" {
                if let m = minutesAmount(tokens, from: i + 1) {
                    start = start ?? now.addingTimeInterval(-Double(m) * 60)
                }
            }

            // "počela je juče uveče oko deset"
            if t.hasPrefix("poce") || t.hasPrefix("pocin") {
                let window = Array(tokens[(i + 1)..<min(i + 8, tokens.count)])
                let yesterday = window.contains("juce") || window.contains("sinoc")
                let evening = window.contains { $0.hasPrefix("uvec") || $0 == "sinoc" || $0.hasPrefix("popodn") }
                var hour: Int?
                var minute = 0
                for (k, w) in window.enumerated() where w == "oko" || w == "u" {
                    if let c = clock(window, at: k + 1), (1...24).contains(c.hour) { hour = c.hour; minute = c.minute; break }
                }
                if yesterday || evening || hour != nil {
                    var h = hour ?? (evening ? 22 : 8)
                    if evening && h < 12 { h += 12 }
                    start = start ?? (yesterday ? at(h, minute, daysAgo: 1, now: now)
                                      : resolve(hour: h, minute: minute, part: evening ? .evening : nil, now: now))
                } else if window.contains("jutros") {
                    start = start ?? at(8, 0, daysAgo: 0, now: now)
                }
            }

            // "u 7", "u sedam ujutru"
            if t == "u", let c = clock(tokens, at: i + 1), (1...24).contains(c.hour) {
                let unit = i + 1 + c.used < tokens.count ? tokens[i + 1 + c.used] : ""
                if !unit.hasPrefix("minut") && !unit.hasPrefix("sat") || unit == "sati" {
                    start = start ?? resolve(hour: c.hour, minute: c.minute, part: dayPart(at: i + 1 + c.used), now: now)
                }
            }

            // "trajala je sedam sati", "traje oko 20 minuta"
            if t.hasPrefix("trajal") || t.hasPrefix("trajao") || t == "traje" {
                for j in (i + 1)..<min(i + 5, tokens.count) where tokens[j] != "od" {
                    if let m = minutesAmount(tokens, from: j) { duration = duration ?? m; break }
                }
            }
            // "oko dva minuta" (not "već"/"prije")
            if let (n, used) = Numbers.parse(tokens, at: i), i + used < tokens.count, tokens[i + used].hasPrefix("minut") {
                let prev = i > 0 ? tokens[i - 1] : ""
                let prev2 = i > 1 ? tokens[i - 2] : ""
                if !["vec", "prije"].contains(prev) && !["vec", "prije"].contains(prev2) {
                    duration = duration ?? Int(n)
                }
            }
            i += 1
        }
        return (start, duration)
    }

    /// "7h30" (from "7:30") → (7, 30, 1); otherwise a whole number of hours → (h, 0, used).
    private func clock(_ tokens: [String], at i: Int) -> (hour: Int, minute: Int, used: Int)? {
        guard i >= 0, i < tokens.count else { return nil }
        let t = tokens[i]
        if let r = t.range(of: #"^(\d{1,2})h(\d{2})$"#, options: .regularExpression), r.lowerBound == t.startIndex {
            let parts = t.split(separator: "h").compactMap { Int($0) }
            if parts.count == 2, (0...24).contains(parts[0]), (0...59).contains(parts[1]) { return (parts[0], parts[1], 1) }
        }
        if let (h, used) = Numbers.parse(tokens, at: i), h == h.rounded(), (0...24).contains(Int(h)) { return (Int(h), 0, used) }
        return nil
    }

    /// "20 minuta" → 20, "dva sata" → 120, "sat vremena" → 60, "pola sata" → 30.
    private func minutesAmount(_ tokens: [String], from i: Int) -> Int? {
        guard i < tokens.count else { return nil }
        if tokens[i] == "sat" || tokens[i] == "sata" { return 60 }
        guard let (n, used) = Numbers.parse(tokens, at: i), i + used < tokens.count else { return nil }
        let unit = tokens[i + used]
        if unit.hasPrefix("minut") { return Int(n) }
        if unit.hasPrefix("sat") || unit == "h" { return Int(n * 60) }
        return nil
    }

    private func at(_ hour: Int, _ minute: Int, daysAgo: Int, now: Date) -> Date {
        let day = calendar.date(byAdding: .day, value: -daysAgo, to: calendar.startOfDay(for: now))!
        return calendar.date(bySettingHour: hour % 24, minute: minute, second: 0, of: day)!
    }

    /// A clock time said without a date: the latest matching time that is not more than an hour ahead.
    private func resolve(hour: Int, minute: Int, part: DayPart?, now: Date) -> Date {
        let limit = now.addingTimeInterval(3600)
        var hours: [Int]
        switch part {
        case .morning: hours = [hour % 12]
        case .evening: hours = [hour < 12 ? hour + 12 : hour]
        case nil: hours = hour <= 12 ? [hour % 24, (hour + 12) % 24] : [hour % 24]
        }
        let candidates = [0, 1].flatMap { d in hours.map { at($0, minute, daysAgo: d, now: now) } }
        return candidates.filter { $0 <= limit }.max() ?? at(hours[0], minute, daysAgo: 1, now: now)
    }
}

/// Montenegrin number words and digits.
nonisolated enum Numbers {
    static let words: [String: Double] = [
        "nula": 0, "jedan": 1, "jedna": 1, "jednu": 1, "jednog": 1, "dva": 2, "dvije": 2, "dvoje": 2, "tri": 3,
        "cetiri": 4, "pet": 5, "sest": 6, "sedam": 7, "osam": 8, "devet": 9, "deset": 10, "jedanaest": 11,
        "dvanaest": 12, "trinaest": 13, "cetrnaest": 14, "petnaest": 15, "sesnaest": 16, "sedamnaest": 17,
        "osamnaest": 18, "devetnaest": 19, "dvadeset": 20, "trideset": 30, "cetrdeset": 40, "pedeset": 50,
        "sto": 100, "dvjesta": 200, "tristo": 300, "cetiristo": 400, "petsto": 500, "sesto": 600,
        "sedamsto": 700, "osamsto": 800, "devetsto": 900, "hiljadu": 1000, "pola": 0.5,
    ]

    /// Number at `i` → (value, tokens used). Handles "dvadeset pet", "pet i po".
    static func parse(_ tokens: [String], at i: Int) -> (Double, Int)? {
        guard i >= 0, i < tokens.count else { return nil }
        let t = tokens[i]
        var value: Double
        if let n = Double(t) { value = n }
        else if let n = words[t] { value = n }
        else { return nil }
        var used = 1
        // "dvadeset pet"
        if [20, 30, 40, 50].contains(value), i + 1 < tokens.count, let u = words[tokens[i + 1]], u >= 1, u <= 9 {
            value += u; used += 1
        }
        // "pet i po"
        if i + used + 1 < tokens.count, tokens[i + used] == "i", tokens[i + used + 1] == "po" {
            value += 0.5; used += 2
        }
        return (value, used)
    }
}
