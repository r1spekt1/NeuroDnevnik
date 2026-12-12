import SwiftUI
import SwiftData
import Speech

struct SettingsView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var plans: [TherapyPlan]
    @AppStorage("therapyReminder") private var therapyReminder = false
    @AppStorage(CloudExtraction.enabledKey) private var cloudExtraction = false
    @State private var apiKeyInput = ""
    @State private var hasAPIKey = CloudExtraction.apiKey != nil
    @State private var checkingCloud = false

    @State private var confirmDemo = false
    @State private var confirmDelete = false
    @State private var refreshing = false
    @State private var contextStatus: String?

    private var prophylaxis: TherapyPlan? { plans.first { $0.isProphylaxis } }

    var body: some View {
        @Bindable var app = app
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gap) {
                BackButton()
                VStack(alignment: .leading, spacing: 18) {
                    Text("Neuro Dnevnik").font(ND.F.body(13, relativeTo: .footnote)).foregroundStyle(ND.C.muted)
                    DisplayTitle(text: "Podešavanja", size: 52)
                }

                section("Profil") {
                    WhiteCard(vertical: 10) {
                        textRow("Ime", text: $app.firstName)
                        Rectangle().fill(ND.C.cardLine).frame(height: 1)
                        textRow("Prezime (inicijal)", text: $app.lastInitial)
                    }
                }

                section("Terapija") {
                    WhiteCard(vertical: 10) {
                        FieldRow(label: "Profilaksa",
                                 value: prophylaxis.map { "\($0.name) \($0.dose) · \($0.timeText ?? "")" },
                                 placeholder: "Nije unesena", showDivider: false)
                        Rectangle().fill(ND.C.cardLine).frame(height: 1)
                        Toggle(isOn: $therapyReminder) {
                            Text("Podsjetnik za terapiju").font(ND.F.body(16, .semibold))
                        }
                        .tint(ND.C.cobalt)
                        .disabled(prophylaxis == nil)
                        .padding(.vertical, 12)
                    }
                }
                .onChange(of: therapyReminder) { _, on in updateReminder(on) }

                section("Podaci") {
                    WhiteCard(vertical: 10) {
                        Toggle(isOn: $app.useDemoDate) {
                            Text("Demo datum (15. 11. 2026)").font(ND.F.body(16, .semibold))
                        }
                        .tint(ND.C.cobalt)
                        .padding(.vertical, 12)
                        Rectangle().fill(ND.C.cardLine).frame(height: 1)
                        actionRow("Učitaj demo podatke") { confirmDemo = true }
                        Rectangle().fill(ND.C.cardLine).frame(height: 1)
                        actionRow("Obriši sve podatke", destructive: true) { confirmDelete = true }
                    }
                    if !app.useDemoDate {
                        Button { Task { await refreshContext() } } label: {
                            HStack {
                                Chip(title: refreshing ? "Osvježavam…" : "Osvježi vrijeme i zdravlje")
                                if let contextStatus {
                                    Text(contextStatus).font(ND.F.body(12)).foregroundStyle(ND.C.muted)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(refreshing)
                    }
                }

                section("Na telefonu") {
                    WhiteCard(vertical: 10) {
                        FieldRow(label: "Izdvajanje zapisa", value: FoundationModelsExtractor.statusText, showDivider: false)
                        FieldRow(label: "Govor u tekst", value: speechStatus)
                        FieldRow(label: "Internet", value: "Samo vremenska prognoza")
                    }
                }

                section("Oblak") {
                    WhiteCard(vertical: 10) {
                        Toggle(isOn: $cloudExtraction) {
                            Text("Claude kad nema AI na telefonu").font(ND.F.body(16, .semibold))
                        }
                        .tint(ND.C.cobalt)
                        .padding(.vertical, 12)
                        if cloudExtraction {
                            Rectangle().fill(ND.C.cardLine).frame(height: 1)
                            SecureField(hasAPIKey ? "Ključ sačuvan · zamijeni" : "Anthropic API ključ", text: $apiKeyInput)
                                .font(ND.F.body(16))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.done)
                                .onSubmit(saveAPIKey)
                                .padding(.vertical, 14)
                        }
                    }
                    if cloudExtraction {
                        HStack {
                            Text("Tekst zapisa ide Anthropicu. Ključ ostaje u Keychainu.")
                                .font(ND.F.body(12)).foregroundStyle(ND.C.muted)
                            Spacer()
                            if hasAPIKey {
                                Button { Task { await checkCloud() } } label: { Chip(title: checkingCloud ? "Provjeravam…" : "Provjeri") }
                                    .buttonStyle(.plain)
                                    .disabled(checkingCloud)
                            }
                        }
                    }
                }

                section("O aplikaciji") {
                    WhiteCard(vertical: 14) {
                        Text(cloudExtraction ? "Podaci ostaju na telefonu, osim teksta za Claude." : "Svi podaci ostaju na telefonu.")
                            .font(ND.F.body(16, .semibold))
                        Text("Zapažanja iz dnevnika, nisu dijagnoza. Napad duži od 5 minuta: pozovi 124.")
                            .font(ND.F.body(14)).foregroundStyle(ND.C.cardMuted).padding(.top, 6)
                        Text("Verzija \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")")
                            .font(ND.F.body(12)).foregroundStyle(ND.C.cardMuted).padding(.top, 10)
                    }
                }
            }
            .padding(.horizontal, ND.S.screenH)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .confirmationDialog("Učitati demo podatke?", isPresented: $confirmDemo, titleVisibility: .visible) {
            Button("Učitaj", role: .destructive) { loadDemo() }
            Button("Otkaži", role: .cancel) {}
        } message: {
            Text("Svi postojeći zapisi biće zamijenjeni demo podacima (Ana, 14 napada).")
        }
        .confirmationDialog("Obrisati sve podatke?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Obriši sve", role: .destructive) { deleteAll() }
            Button("Otkaži", role: .cancel) {}
        } message: {
            Text("Svi zapisi, kontekst i terapija biće trajno obrisani sa telefona. Ovo se ne može poništiti.")
        }
    }

    // MARK: Pieces

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(ND.F.body(11, .bold, relativeTo: .caption2))
                .tracking(0.8)
                .foregroundStyle(ND.C.ice)
            content()
        }
    }

    private func textRow(_ label: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label.uppercased())
                .font(ND.F.body(11, .bold, relativeTo: .caption2)).tracking(0.6)
                .foregroundStyle(ND.C.cardMuted)
            TextField(label, text: text)
                .font(ND.F.body(16, .semibold))
                .foregroundStyle(ND.C.graphite)
                .textInputAutocapitalization(.words)
        }
        .padding(.vertical, 10)
    }

    private func actionRow(_ title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).font(ND.F.body(16, .semibold))
                    .foregroundStyle(destructive ? ND.C.graphite : ND.C.cobalt)
                Spacer()
                if destructive { Image(systemName: "trash").foregroundStyle(ND.C.graphite) }
            }
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var speechStatus: String {
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: "hr-HR")) else { return "Nije dostupno" }
        return r.supportsOnDeviceRecognition ? "Na telefonu" : "Preko interneta"
    }

    // MARK: Actions

    private func saveAPIKey() {
        CloudExtraction.setAPIKey(apiKeyInput)
        apiKeyInput = ""
        hasAPIKey = CloudExtraction.apiKey != nil
        app.showToast(hasAPIKey ? "Ključ sačuvan" : "Ključ obrisan")
    }

    /// One real request with a short sentence, so the key can be checked before the demo.
    private func checkCloud() async {
        guard let key = CloudExtraction.apiKey else { return }
        checkingCloud = true
        defer { checkingCloud = false }
        do {
            let d = try await ClaudeExtractor(apiKey: key).extract("Migrena od jutros, jačina šest.", now: app.now)
            app.showToast(d.intensity == 6 ? "Claude radi" : "Claude odgovara, ali drugačije")
        } catch ClaudeExtractor.Failure.http(let code) {
            app.showToast(code == 401 ? "Ključ nije ispravan" : "Greška \(code)")
        } catch {
            app.showToast("Nema veze sa Claude-om")
        }
    }

    private func loadDemo() {
        try? DemoSeeder.load(into: context, appState: app)
        app.showToast("Demo podaci učitani")
    }

    private func deleteAll() {
        try? DemoSeeder.deleteAll(in: context)
        therapyReminder = false
        app.showToast("Podaci obrisani")
    }

    private func updateReminder(_ on: Bool) {
        guard on, let p = prophylaxis, let hour = p.hour else {
            NotificationService.cancelTherapyReminder()
            return
        }
        Task { await NotificationService.scheduleTherapyReminder(name: p.name, hour: hour, minute: p.minute ?? 0) }
    }

    private func refreshContext() async {
        refreshing = true
        let outcome = await ContextService().refresh(day: app.now, in: context)
        refreshing = false
        contextStatus = [outcome.weather ? "pritisak ✓" : "pritisak ✗", outcome.health ? "zdravlje ✓" : "zdravlje: nema podataka"]
            .joined(separator: " · ")
    }
}
