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
            VStack(alignment: .leading, spacing: 18) {
                Text("Za kontrolu kod neurologa")
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
                DisplayTitle(text: "Izvještaj")
            }
            HStack(spacing: 6) {
                ChipRow(items: [1, 3, 6], title: { $0 == 1 ? "1 mjesec" : ($0 == 3 ? "3 mjeseca" : "6 mjeseci") },
                        selection: $months)
                Spacer(minLength: 0)
                Button { showQR = true } label: {
                    Image(systemName: "qrcode")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(ND.C.graphite)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(ND.C.clinic))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("QR kod")
            }
            ScrollView {
                ReportPaper(data: data)
                    .padding(18)
                    .background(RoundedRectangle(cornerRadius: ND.R.paper).fill(.white))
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
                    Button { dismiss() } label: { Chip(title: "Gotovo", active: true) }.buttonStyle(.plain)
                }
                Text("Ljekar skenira kod kamerom i dobija kratak pregled kao tekst.")
                    .font(ND.F.body(15)).foregroundStyle(ND.C.muted)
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
