import SwiftUI
import Charts

/// The report "paper" of the A4 PDF page (the app shows `ReportOverview` instead).
struct ReportPaper: View {
    let data: ReportData

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Neuro Dnevnik · izvještaj").font(ND.F.fixed(15, .bold))
                Text("\(data.patient) · \(data.periodText)").font(ND.F.fixed(11)).foregroundStyle(ND.C.cardMuted)
            }
            HStack(spacing: 8) {
                stat("\(data.insights.attackCount)", "napada")
                stat(data.meanIntensityText, "prosj. intenzitet")
                if let m = data.insights.medication {
                    stat("\(m.taken)×", m.name)
                } else {
                    stat("—", "akutni lijek")
                }
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Napadi po sedmici").font(ND.F.fixed(11)).foregroundStyle(ND.C.cardMuted)
                WeeklyChart(weeks: data.insights.weekly)
                    .frame(height: 90)
            }
            VStack(spacing: 0) {
                row("Profilaksa", data.prophylaxis ?? "—")
                row("Česti okidači", data.triggersText)
                row("Prosječno trajanje", data.meanDurationText)
                if let i = data.insights.intensity {
                    row("Intenzitet prije / od profilakse", "\(Fmt.decimal(i.before)) → \(Fmt.decimal(i.after))")
                }
                if data.insights.hasEnoughData {
                    row("Napadi nakon noći < 6 h", "\(data.insights.sleep.afterShortNight) od \(data.insights.sleep.total)")
                    row("Napadi u danima pada pritiska > 5 hPa", "\(data.insights.pressure.onDropDays) od \(data.insights.pressure.total)")
                }
                ForEach(data.patternRows, id: \.key) { row($0.key, $0.value) }
            }
        }
        .foregroundStyle(ND.C.graphite)
    }

    private func stat(_ value: String, _ key: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.custom(ND.F.anton, fixedSize: 22))
            Text(key).font(ND.F.fixed(10)).foregroundStyle(ND.C.paperText).lineLimit(1).minimumScaleFactor(0.8)
        }
        .padding(.vertical, 8).padding(.horizontal, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(ND.C.ice))
    }

    private func row(_ key: String, _ value: String) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(ND.C.paperLine).frame(height: 1)
            HStack {
                Text(key).foregroundStyle(ND.C.cardMuted)
                Spacer()
                Text(value).multilineTextAlignment(.trailing)
            }
            .font(ND.F.fixed(11))
            .padding(.vertical, 3)
        }
    }
}

/// Weekly attack counts (Swift Charts), month labels under the first week of each month.
struct WeeklyChart: View {
    let weeks: [InsightsEngine.WeekBucket]
    /// On a dark card (the app); light on the PDF paper.
    var dark = false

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
                    .foregroundStyle(dark ? ND.C.ice : ND.C.cobalt)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 4, topTrailingRadius: 4))
            }
            RuleMark(y: .value("Nula", 0))
                .foregroundStyle(dark ? ND.C.line : ND.C.cardLine)
                .lineStyle(StrokeStyle(lineWidth: 1))
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            AxisMarks(values: labelWeeks) { value in
                AxisValueLabel(centered: true) {
                    if let d = value.as(Date.self) {
                        let mid = AppCalendar.calendar.date(byAdding: .day, value: 3, to: d)!
                        Text(Fmt.monthsShort[AppCalendar.calendar.component(.month, from: mid) - 1])
                            .font(dark ? ND.F.body(13, .semibold) : ND.F.fixed(10))
                            .foregroundStyle(dark ? ND.C.text : ND.C.cardMuted)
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
    private let maxRows = 12

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ReportPaper(data: data)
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
