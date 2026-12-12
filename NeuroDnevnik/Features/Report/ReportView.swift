import SwiftUI
import SwiftData

struct ReportView: View {
    @Binding var path: [Route]
    @Environment(AppState.self) private var app
    @Query private var attacks: [Attack]
    @Query private var contexts: [DailyContext]
    @Query private var plans: [TherapyPlan]

    @State private var months = 3
    @State private var pdfURL: URL?
    @State private var showQR = false

    private var data: ReportData {
        ReportService.makeData(attacks: attacks, contexts: contexts, plans: plans,
                               patient: "\(app.firstName) \(app.lastInitial)", months: months, today: app.now)
    }

    var body: some View {
        let data = data
        VStack(alignment: .leading, spacing: ND.S.gapTight) {
            TopBar(path: $path)
            DisplayTitle(text: "Izvještaj")
            HStack(spacing: 6) {
                SegmentedBar(items: [1, 3, 6], title: { $0 == 1 ? "1 mjesec" : ($0 == 3 ? "3 mjeseca" : "6 mjeseci") },
                        selection: $months)
                Button { showQR = true } label: {
                    Image(systemName: "qrcode")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(ND.C.text)
                        .frame(width: 52, height: 52)
                        .background(RoundedRectangle(cornerRadius: 16).fill(ND.C.surface))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("QR kod")
            }
            ScrollView {
                ReportOverview(data: data)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            shareButton
                .contextMenu { Button("Prikaži QR kod", systemImage: "qrcode") { showQR = true } }
        }
        .padding(.horizontal, ND.S.screenH)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .task(id: "\(months)-\(attacks.count)") {
            // Let the push animation finish before rendering the page.
            try? await Task.sleep(for: .milliseconds(400))
            pdfURL = ReportService.makePDF(data)
        }
        .sheet(isPresented: $showQR) {
            QRSheet(summary: data.summary).presentationDetents([.large])
        }
    }

    @ViewBuilder
    private var shareButton: some View {
        let label = HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text("PODIJELI PDF").font(ND.F.display(30))
                Text("ili prikaži QR kod ljekaru").font(ND.F.body(13, relativeTo: .footnote)).opacity(0.85)
            }
            .foregroundStyle(.white)
            Spacer()
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(ND.C.cobalt)
                .frame(width: 60, height: 60)
                .background(Circle().fill(.white))
        }
        .padding(.vertical, 20).padding(.leading, 24).padding(.trailing, 20)
        .background(RoundedRectangle(cornerRadius: ND.R.cta).fill(ND.C.cobalt))

        if let pdfURL {
            ShareLink(item: pdfURL, preview: SharePreview("Neuro Dnevnik · izvještaj", image: Image(systemName: "doc.richtext"))) {
                label
            }
            .buttonStyle(PressScaleStyle())
        } else {
            label.opacity(0.6)
        }
    }
}

/// The report on screen, in the app's own cards; the PDF keeps the paper layout (`ReportPaper`).
struct ReportOverview: View {
    let data: ReportData

    var body: some View {
        VStack(spacing: 10) {
            SummaryTile(label: data.patient, value: data.periodText)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                NumberTile(number: "\(data.insights.attackCount)", key: "napada", fill: ND.C.jade, numberSize: 36, height: 104)
                NumberTile(number: data.meanIntensityText, key: "prosječna jačina", fill: ND.C.lilac, numberSize: 36, height: 104)
                if let m = data.insights.medication {
                    NumberTile(number: "\(m.taken)×", key: m.name, fill: ND.C.cobalt, numberSize: 36, height: 104)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("NAPADI PO SEDMICI")
                    .font(ND.F.body(11, .bold, relativeTo: .caption2))
                    .tracking(0.8)
                    .foregroundStyle(ND.C.ice)
                WeeklyChart(weeks: data.insights.weekly, dark: true)
                    .frame(height: 110)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.surface))
            WhiteCard {
                FieldRow(label: "Profilaksa", value: data.prophylaxis, placeholder: "Nema", showDivider: false)
                FieldRow(label: "Česti okidači", value: data.insights.topTriggers.isEmpty ? nil : data.triggersText, placeholder: "—")
                FieldRow(label: "Prosječno trajanje", value: data.meanDurationText)
                if let i = data.insights.intensity {
                    FieldRow(label: "Jačina prije / od profilakse", value: "\(Fmt.decimal(i.before)) → \(Fmt.decimal(i.after))")
                }
                ForEach(data.patternRows, id: \.key) { FieldRow(label: $0.key, value: $0.value) }
            }
        }
    }
}

/// QR with a short text summary (not the PDF).
struct QRSheet: View {
    let summary: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gap) {
                HStack {
                    Text("QR KOD").font(ND.F.display(30)).foregroundStyle(ND.C.text)
                    Spacer()
                    DoneButton { dismiss() }
                }
                if let img = ReportService.qrImage(summary) {
                    Image(uiImage: img)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .padding(18)
                        .background(RoundedRectangle(cornerRadius: ND.R.paper).fill(.white))
                        .accessibilityLabel("QR kod sa sažetkom izvještaja")
                }
                Text(summary)
                    .font(ND.F.body(13))
                    .foregroundStyle(ND.C.text)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(ND.C.surface))
            }
            .padding(ND.S.screenH)
        }
        .background(ND.C.bg.ignoresSafeArea())
    }
}
