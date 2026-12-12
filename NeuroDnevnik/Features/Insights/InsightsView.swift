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

    private var result: InsightsEngine.Result {
        let w = InsightsEngine.window(months: 3, today: app.now)
        return InsightsEngine.compute(attacks: InsightsEngine.records(attacks), days: InsightsEngine.records(contexts),
                                      from: w.from, to: w.to,
                                      prophylaxisSince: plans.first { $0.isProphylaxis }?.since,
                                      isAcute: InsightsEngine.isAcute)
    }

    var body: some View {
        let r = result
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gapTight) {
                TopBar(path: $path)
                VStack(alignment: .leading, spacing: 18) {
                    Text("3 mjeseca · \(r.attackCount) napada")
                        .font(ND.F.body(13, relativeTo: .footnote))
                        .foregroundStyle(ND.C.muted)
                    DisplayTitle(text: "Uvidi")
                }
                ChipRow(items: Filter.allCases, title: \.rawValue, selection: $filter)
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
        if (filter == .all || filter == .sleep) && r.sleep.isShown {
            sleepCard(r.sleep)
        }
        let showPressure = (filter == .all || filter == .weather) && r.pressure.isShown
        let showMed = (filter == .all || filter == .therapy) && r.medication != nil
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
        if (filter == .all || filter == .therapy), let i = r.intensity {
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
            Text("Napad nakon kratke noći u \(Int((s.rateShort * 100).rounded()))% dana, inače \(Int((s.rateNormal * 100).rounded()))%.")
                .font(ND.F.body(11, relativeTo: .caption2))
                .opacity(0.8)
                .padding(.top, 10)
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
