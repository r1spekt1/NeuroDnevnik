import SwiftUI
import Charts

/// The report "paper": used as the in-app preview (compact, one column) and as the A4 PDF page (two columns).
struct ReportPaper: View {
    let data: ReportData
    var compact = true

    private var r: InsightsEngine.Result { data.insights }
    /// Bar panels show at most this many rows, so the A4 page keeps its height.
    private let maxBars = 4

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 18 : 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Neuro Dnevnik · izvještaj").font(ND.F.fixed(15, .bold))
                Text("\(data.patient) · \(data.periodText)").font(ND.F.fixed(11)).foregroundStyle(ND.C.cardMuted)
            }
            HStack(spacing: 8) {
                stat("\(r.attackCount)", "napada")
                stat(data.meanIntensityText, "intenzitet")
                stat(data.meanDurationText, "trajanje")
                stat(r.medication.map { "\($0.taken)×" } ?? "—", r.medication?.name ?? "akutni lijek")
            }
            section("Napadi po sedmici") {
                WeeklyChart(weeks: r.weekly).frame(height: compact ? 100 : 80)
            }
            if compact {
                months
                factors
                dayParts
                weekdays
                medications
                durations
            } else {
                Grid(alignment: .topLeading, horizontalSpacing: 28, verticalSpacing: 14) {
                    GridRow { months; factors }
                    GridRow { dayParts; weekdays }
                    GridRow { medications; durations }
                }
            }
            if let p = data.prophylaxis {
                Text(prophylaxisText(p)).font(ND.F.fixed(10)).foregroundStyle(ND.C.paperText)
            }
        }
        .foregroundStyle(ND.C.graphite)
    }

    // MARK: Panels

    private var months: some View {
        section("Napadi i intenzitet po mjesecu") {
            ColumnChart(columns: r.monthly.enumerated().map { i, m in
                .init(id: i, label: Fmt.monthShort(m.start), value: m.count,
                      note: m.meanIntensity.map(Fmt.decimal) ?? "—", solid: data.prophylaxis == nil || m.onProphylaxis)
            }, color: ND.C.cobalt, fixed: true, maxHeight: compact ? 50 : 40)
        }
    }

    private var factors: some View {
        section("Uz napad") {
            ForEach(r.factorCounts.prefix(maxBars), id: \.name) { f in
                bar(f.name, Double(f.count) / Double(max(r.attackCount, 1)), "\(f.count)/\(r.attackCount)")
            }
        }
    }

    private var dayParts: some View {
        section("Početak napada") {
            ColumnChart(columns: InsightsEngine.DayPart.allCases.map {
                .init(id: $0.rawValue, label: $0.title, value: r.dayParts[$0.rawValue])
            }, color: ND.C.cobalt, fixed: true, maxHeight: compact ? 40 : 30)
        }
    }

    private var weekdays: some View {
        section("Dan u sedmici") {
            ColumnChart(columns: r.weekdays.enumerated().map { i, n in
                .init(id: i, label: Fmt.weekdaysLetter[i], value: n)
            }, color: ND.C.cobalt, fixed: true, maxHeight: compact ? 40 : 30)
        }
    }

    private var medications: some View {
        section("Lijek pomogao") {
            ForEach(r.medications.prefix(maxBars), id: \.name) { m in
                bar(m.name, Double(m.helped) / Double(m.taken), "\(m.helped)/\(m.taken)")
            }
        }
    }

    private var durations: some View {
        let longest = r.durationByType.map(\.meanHours).max() ?? 1
        return section("Trajanje po tipu") {
            ForEach(r.durationByType.prefix(maxBars), id: \.type) { d in
                bar(d.type.title, d.meanHours / longest, Fmt.hours(d.meanHours) + " h")
            }
        }
    }

    private func prophylaxisText(_ name: String) -> String {
        var parts = ["Profilaksa: \(name)" + (data.prophylaxisSince.map { " od \(Fmt.numericDate($0))" } ?? "")]
        if let i = r.intensity { parts.append("intenzitet \(Fmt.decimal(i.before)) → \(Fmt.decimal(i.after))") }
        if r.monthly.contains(where: \.onProphylaxis) { parts.append("puna boja: uz profilaksu") }
        return parts.joined(separator: " · ")
    }

    // MARK: Pieces

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(ND.F.fixed(11, .semibold)).foregroundStyle(ND.C.cardMuted)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func stat(_ value: String, _ key: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.custom(ND.F.anton, fixedSize: 22)).lineLimit(1).minimumScaleFactor(0.7)
            Text(key).font(ND.F.fixed(10)).foregroundStyle(ND.C.paperText).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(ND.C.ice))
    }

    /// Label, a horizontal bar filled to `fraction`, and the count.
    private func bar(_ label: String, _ fraction: Double, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label).lineLimit(1).minimumScaleFactor(0.8).frame(width: compact ? 104 : 92, alignment: .leading)
            Capsule().fill(ND.C.paperLine)
                .frame(height: 8)
                .overlay(alignment: .leading) {
                    GeometryReader { g in
                        Capsule().fill(ND.C.cobalt).frame(width: fraction > 0 ? max(8, g.size.width * min(fraction, 1)) : 0)
                    }
                }
            Text(value).fontWeight(.semibold).frame(width: 36, alignment: .trailing)
        }
        .font(ND.F.fixed(10))
    }
}

/// Weekly attack counts (Swift Charts), month labels under the first week of each month.
struct WeeklyChart: View {
    let weeks: [InsightsEngine.WeekBucket]

    /// The first week shown and the first week of every new month get a label.
    private var labelWeeks: [Date] {
        let cal = AppCalendar.calendar
        var out: [Date] = []
        var lastMonth: Int?
        for w in weeks {
            let m = cal.component(.month, from: cal.date(byAdding: .day, value: 3, to: w.start)!)
            if m != lastMonth { out.append(w.start); lastMonth = m }
        }
        return out
    }

    var body: some View {
        Chart {
            ForEach(weeks) { w in
                BarMark(x: .value("Sedmica", w.start, unit: .weekOfYear),
                        y: .value("Napadi", w.count))
                    .foregroundStyle(ND.C.cobalt)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
            }
            RuleMark(y: .value("Nula", 0))
                .foregroundStyle(ND.C.cardLine)
                .lineStyle(StrokeStyle(lineWidth: 1))
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: labelWeeks) { value in
                AxisValueLabel(centered: true) {
                    if let d = value.as(Date.self) {
                        let mid = AppCalendar.calendar.date(byAdding: .day, value: 3, to: d)!
                        Text(Fmt.monthsShort[AppCalendar.calendar.component(.month, from: mid) - 1])
                            .font(ND.F.fixed(10))
                            .foregroundStyle(ND.C.cardMuted)
                    }
                }
            }
        }
        .accessibilityLabel("Napadi po sedmici: " + weeks.map { String($0.count) }.joined(separator: ", "))
    }
}

/// The A4 page: header, the paper content, a table of attacks and the disclaimer.
struct ReportPDFView: View {
    let data: ReportData
    /// As many rows as fit on the page under the statistics rows.
    private let maxRows = 10

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ReportPaper(data: data, compact: false)
            VStack(alignment: .leading, spacing: 0) {
                Text("Napadi").font(ND.F.fixed(12, .bold)).padding(.bottom, 6)
                tableRow(["Datum", "Tip", "Int.", "Trajanje", "Lijek", "Efekat"], header: true)
                ForEach(data.rows.suffix(maxRows)) { r in
                    tableRow([Fmt.numericDate(r.date), r.type, r.intensity, r.duration, r.medication, r.effect])
                }
                if data.rows.count > maxRows {
                    Text("Starijih napada u periodu: \(data.rows.count - maxRows) (nisu u tabeli).")
                        .font(ND.F.fixed(9)).foregroundStyle(ND.C.cardMuted).padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
            Rectangle().fill(ND.C.paperLine).frame(height: 1)
            HStack {
                Text("Zapažanja iz dnevnika, nisu dijagnoza.").font(ND.F.fixed(10, .semibold))
                Spacer()
                Text("Izrađeno \(Fmt.numericDate(data.generatedAt)) · podaci ostaju na telefonu")
                    .font(ND.F.fixed(9)).foregroundStyle(ND.C.cardMuted)
            }
        }
        .foregroundStyle(ND.C.graphite)
        .padding(36)
        .frame(width: ReportService.a4.width, height: ReportService.a4.height, alignment: .topLeading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }

    private func tableRow(_ cells: [String], header: Bool = false) -> some View {
        let widths: [CGFloat] = [62, 118, 34, 50, 120, 0]
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(cells.indices, id: \.self) { i in
                    Text(cells[i])
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(width: widths[i] == 0 ? nil : widths[i], alignment: .leading)
                        .frame(maxWidth: widths[i] == 0 ? .infinity : nil, alignment: .leading)
                }
            }
            .font(header ? ND.F.fixed(9, .bold) : ND.F.fixed(9))
            .foregroundStyle(header ? ND.C.cardMuted : ND.C.graphite)
            .padding(.vertical, 2.5)
            Rectangle().fill(ND.C.paperLine).frame(height: 1)
        }
    }
}
