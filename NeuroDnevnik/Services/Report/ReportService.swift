import SwiftUI
import CoreImage.CIFilterBuiltins

/// Everything the report (preview, PDF, QR) shows for one period.
struct ReportData {
    struct Row: Identifiable {
        let id = UUID()
        let date: Date
        let type: String
        let intensity: String
        let duration: String
        let medication: String
        let effect: String
    }

    let patient: String
    let months: Int
    let insights: InsightsEngine.Result
    let prophylaxis: String?
    let prophylaxisSince: Date?
    let rows: [Row]
    let generatedAt: Date

    var periodText: String {
        let cal = AppCalendar.calendar
        let last = cal.date(byAdding: .day, value: -1, to: insights.to)!
        let sameYear = cal.component(.year, from: insights.from) == cal.component(.year, from: last)
        return "\(Fmt.shortDate(insights.from, year: !sameYear)) – \(Fmt.shortDate(last))"
    }

    var meanIntensityText: String { insights.meanIntensity.map(Fmt.decimal) ?? "—" }
    var meanDurationText: String { insights.meanDurationHours.map { Fmt.hours($0) + " h" } ?? "—" }
    /// Factors present with the attacks, most frequent first: the "Uz napad" chart and the QR summary.
    var topFactors: ArraySlice<InsightsEngine.FactorCount> { insights.factorCounts.prefix(Self.maxBars) }
    /// Bar panels show at most this many rows, so the A4 page keeps its height.
    static let maxBars = 4

    /// Short plain-text summary for the QR code (not the PDF itself).
    var summary: String {
        var lines = ["Neuro Dnevnik · \(patient) · \(periodText)",
                     "Napada: \(insights.attackCount); prosj. intenzitet \(meanIntensityText)/10; prosj. trajanje \(meanDurationText)"]
        if !topFactors.isEmpty {
            lines.append("Uz napad: " + topFactors.map { "\($0.name) \($0.count)/\(insights.attackCount)" }.joined(separator: ", "))
        }
        if let m = insights.medication {
            lines.append("\(Fmt.sentence(m.name)): \(m.taken)× (pomogao \(m.helped)×)")
        }
        if let p = prophylaxis {
            var line = "Profilaksa: \(p)"
            if let i = insights.intensity { line += "; intenzitet \(Fmt.decimal(i.before)) → \(Fmt.decimal(i.after))" }
            lines.append(line)
        }
        lines.append("Zapažanja iz dnevnika, nisu dijagnoza.")
        return lines.joined(separator: "\n")
    }
}

enum ReportService {
    static let a4 = CGSize(width: 595, height: 842)

    static func makeData(attacks: [Attack], contexts: [DailyContext], plans: [TherapyPlan],
                         patient: String, months: Int, today: Date) -> ReportData {
        let w = InsightsEngine.window(months: months, today: today)
        let prophylaxis = plans.first { $0.isProphylaxis }
        let insights = InsightsEngine.compute(attacks: InsightsEngine.records(attacks), days: InsightsEngine.records(contexts),
                                              from: w.from, to: w.to, prophylaxisSince: prophylaxis?.since,
                                              isAcute: InsightsEngine.isAcute)
        let rows = attacks.filter { $0.date >= w.from && $0.date < w.to }
            .sorted { $0.date < $1.date }
            .map { a in
                ReportData.Row(date: a.date, type: a.type.title,
                               intensity: a.intensity.map { "\($0)/10" } ?? "—",
                               duration: a.durationMinutes.map(Fmt.duration) ?? "—",
                               medication: a.medications.map { Fmt.sentence($0.name) }.joined(separator: ", ").ifEmpty("—"),
                               effect: a.mainMedication.map { $0.effect.title } ?? "—")
            }
        return ReportData(patient: patient, months: months, insights: insights,
                          prophylaxis: prophylaxis.map { "\($0.name) \($0.dose)" }, prophylaxisSince: prophylaxis?.since,
                          rows: rows, generatedAt: today)
    }

    /// One A4 page, rendered from SwiftUI with ImageRenderer.
    @MainActor
    static func makePDF(_ data: ReportData) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "Neuro-Dnevnik-izvjestaj.pdf")
        let renderer = ImageRenderer(content: ReportPDFView(data: data).frame(width: a4.width, height: a4.height))
        renderer.proposedSize = ProposedViewSize(a4)
        var ok = false
        renderer.render { _, draw in
            var box = CGRect(origin: .zero, size: a4)
            guard let pdf = CGContext(url as CFURL, mediaBox: &box, nil) else { return }
            pdf.beginPDFPage(nil)
            draw(pdf)
            pdf.endPDFPage()
            pdf.closePDF()
            ok = true
        }
        return ok ? url : nil
    }

    static func qrImage(_ text: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 10, y: 10)),
              let cg = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
