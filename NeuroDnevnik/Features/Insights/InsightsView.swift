import SwiftUI
import SwiftData

struct InsightsView: View {
    @Binding var path: [Route]
    @Environment(AppState.self) private var app
    @Query private var attacks: [Attack]
    @Query private var contexts: [DailyContext]
    @Query private var plans: [TherapyPlan]

    enum Filter: String, CaseIterable { case all = "Sve", sleep = "San", weather = "Vrijeme", therapy = "Terapija" }
    @State private var filter: Filter = .all

    private var prophylaxis: TherapyPlan? { plans.first { $0.isProphylaxis } }

    private var result: InsightsEngine.Result {
        let w = InsightsEngine.window(months: 3, today: app.now)
        return InsightsEngine.compute(attacks: InsightsEngine.records(attacks), days: InsightsEngine.records(contexts),
                                      from: w.from, to: w.to, prophylaxisSince: prophylaxis?.since,
                                      isAcute: InsightsEngine.isAcute)
    }

    /// The month trend looks further back (6 months) than the other cards.
    private var trend: [InsightsEngine.MonthBucket] {
        let w = InsightsEngine.window(months: 6, today: app.now)
        return InsightsEngine.monthly(InsightsEngine.records(attacks), from: w.from, to: w.to,
                                      prophylaxisSince: prophylaxis?.since)
    }

    private func shows(_ filters: Filter...) -> Bool { filter == .all || filters.contains(filter) }

    var body: some View {
        let r = result
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gapTight) {
                TopBar(path: $path)
                DisplayTitle(text: "Uvidi")
                SegmentedBar(items: Filter.allCases, title: \.rawValue, selection: $filter)
                if r.hasEnoughData {
                    cards(r)
                } else {
                    Text("Za uvide treba najmanje \(InsightsEngine.Result.minimumAttacks) zapisa. Do sada: \(r.attackCount).")
                        .font(ND.F.body(17, .semibold))
                        .foregroundStyle(ND.C.graphite)
                        .padding(18)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.ice))
                }
                Text("Zapažanja iz dnevnika, nisu dijagnoza.")
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
                    .lineSpacing(3)
            }
            .padding(.horizontal, ND.S.screenH)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private func cards(_ r: InsightsEngine.Result) -> some View {
        if shows(.sleep) && r.sleep.isShown {
            sleepCard(r.sleep)
        }
        let showPressure = shows(.weather) && r.pressure.isShown
        let showMed = shows(.therapy) && r.medication != nil
        if showPressure || showMed {
            HStack(spacing: 10) {
                if showPressure {
                    NumberTile(label: "PRITISAK", number: "\(r.pressure.onDropDays) od \(r.pressure.total)",
                               key: "u danima pada pritiska", fill: ND.C.cobalt, numberSize: 34, height: 150)
                }
                if showMed, let m = r.medication {
                    NumberTile(label: "TERAPIJA", number: "\(m.helped) od \(m.taken)",
                               key: "puta pomogao \(m.name)", fill: ND.C.lilac, numberSize: 34, height: 150)
                }
            }
        }
        if shows(.therapy), let i = r.intensity {
            VStack(alignment: .leading, spacing: 6) {
                Text("INTENZITET")
                    .font(ND.F.body(11, .bold, relativeTo: .caption2)).tracking(0.8).opacity(0.85)
                Text("Prosjek \(i.fell ? "pao" : "porastao") sa \(Fmt.decimal(i.before)) na \(Fmt.decimal(i.after)) od početka profilakse")
                    .font(ND.F.body(15, .semibold))
                    .lineSpacing(3)
            }
            .foregroundStyle(ND.C.graphite)
            .padding(.vertical, 16).padding(.horizontal, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.ice))
            .accessibilityElement(children: .combine)
        }
        deeperCards(r)
    }

    @ViewBuilder
    private func deeperCards(_ r: InsightsEngine.Result) -> some View {
        let trend = trend
        if shows(.therapy), trend.count > 1 {
            card("PO MJESECIMA", fill: ND.C.cobalt,
                 key: prophylaxis.map { "Napadi i prosječan intenzitet po mjesecu. Puna boja: uz \($0.name)." }
                    ?? "Napadi i prosječan intenzitet po mjesecu.") {
                Columns(columns: trend.enumerated().map { i, m in
                    .init(id: i, label: Fmt.monthsShort[AppCalendar.calendar.component(.month, from: m.start) - 1],
                          value: m.count, note: m.meanIntensity.map(Fmt.decimal) ?? "—",
                          solid: prophylaxis == nil || m.onProphylaxis)
                })
            }
        }
        if shows(.therapy), r.medications.count > 1 {
            card("LIJEKOVI", fill: ND.C.lilac, key: "Koliko puta je lijek pomogao.") {
                VStack(spacing: 8) {
                    ForEach(r.medications, id: \.name) { m in
                        row(Fmt.sentence(m.name), "\(m.helped) od \(m.taken)")
                    }
                }
            }
        }
        if shows(.weather), let peak = InsightsEngine.Peak(r.dayParts) {
            card("DOBA DANA", number: "\(peak.count) od \(r.attackCount)", fill: ND.C.jade,
                 key: "napada počinje \(InsightsEngine.DayPart(rawValue: peak.index)!.when)") {
                Columns(columns: InsightsEngine.DayPart.allCases.map {
                    .init(id: $0.rawValue, label: $0.title, value: r.dayParts[$0.rawValue])
                })
            }
        }
        if shows(.weather), let peak = InsightsEngine.Peak(r.weekdays) {
            card("DAN U SEDMICI", number: "\(peak.count) od \(r.attackCount)", fill: ND.C.ice, light: true,
                 key: "napada počinje u \(Fmt.weekdaysAccusative[peak.index])") {
                Columns(columns: r.weekdays.enumerated().map { i, n in
                    .init(id: i, label: Fmt.weekdaysLetter[i], value: n)
                }, color: ND.C.cobalt)
            }
        }
        if shows(.sleep, .weather), let p = r.triggerPair {
            card("ZAJEDNO", number: "\(p.count) od \(r.attackCount)", fill: ND.C.cobalt,
                 key: "napada uz \(p.first) i \(p.second) istog dana") { EmptyView() }
        }
        if filter == .all, r.durationByType.count > 1 {
            card("TRAJANJE", fill: ND.C.jade, key: "Prosječno trajanje po tipu napada.") {
                VStack(spacing: 8) {
                    ForEach(r.durationByType, id: \.type) { d in
                        row("\(d.type.title) (\(d.count))", Fmt.hours(d.meanHours) + " h")
                    }
                }
            }
        }
    }

    /// Full-width insight card: label, optional big number, one-line key, then the content.
    private func card<Content: View>(_ label: String, number: String? = nil, fill: Color, light: Bool = false,
                                     key: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(ND.F.body(11, .bold, relativeTo: .caption2)).tracking(0.8).opacity(0.85)
            if let number {
                Text(number).font(ND.F.display(40)).padding(.top, 8)
            }
            Text(key)
                .font(ND.F.body(15))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 6)
            content().padding(.top, 14)
        }
        .foregroundStyle(light ? ND.C.graphite : .white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ND.R.card).fill(fill))
        .accessibilityElement(children: .combine)
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).font(ND.F.body(15, .semibold))
            Spacer()
            Text(value).font(ND.F.display(24))
        }
    }

    private func sleepCard(_ s: InsightsEngine.SleepInsight) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SAN").font(ND.F.body(11, .bold, relativeTo: .caption2)).tracking(0.8).opacity(0.85)
            Text("\(s.afterShortNight) od \(s.total)".uppercased())
                .font(ND.F.display(46))
                .padding(.top, 8)
            Text("napada nakon noći kraće od 6 sati")
                .font(ND.F.body(15))
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 6) {
                bar("< 6 h", value: s.afterShortNight, of: s.total, solid: true)
                bar("6 h i više", value: s.total - s.afterShortNight, of: s.total, solid: false)
            }
            .padding(.top, 12)
        }
        .foregroundStyle(.white)
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.jade))
        .accessibilityElement(children: .combine)
    }

    private func bar(_ label: String, value: Int, of total: Int, solid: Bool) -> some View {
        HStack(spacing: 8) {
            Text(label).font(ND.F.body(12, relativeTo: .caption)).opacity(0.9).frame(width: 70, alignment: .leading)
            Capsule()
                .fill(solid ? Color.white : Color.white.opacity(0.4))
                .frame(width: max(12, 200 * CGFloat(value) / CGFloat(max(total, 1))), height: 12)
            Text("\(value)").font(ND.F.body(12, .bold, relativeTo: .caption))
        }
    }
}

/// Small column chart: count above each column, label (and an optional note) below.
private struct Columns: View {
    struct Column: Identifiable {
        let id: Int
        let label: String
        let value: Int
        var note: String? = nil
        var solid = true
    }

    let columns: [Column]
    var color: Color = .white
    private let maxHeight: CGFloat = 64

    var body: some View {
        let top = CGFloat(max(columns.map(\.value).max() ?? 0, 1))
        HStack(alignment: .bottom, spacing: 6) {
            ForEach(columns) { c in
                VStack(spacing: 4) {
                    Text("\(c.value)").font(ND.F.body(12, .bold, relativeTo: .caption))
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color.opacity(c.solid ? 1 : 0.4))
                        .frame(height: max(3, maxHeight * CGFloat(c.value) / top))
                    Text(c.label).font(ND.F.body(12, relativeTo: .caption)).lineLimit(1).minimumScaleFactor(0.8)
                    if let note = c.note {
                        Text(note).font(ND.F.body(11, relativeTo: .caption2)).opacity(0.85)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
