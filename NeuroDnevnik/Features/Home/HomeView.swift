import SwiftUI
import SwiftData

struct HomeView: View {
    @Binding var path: [Route]
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var attacks: [Attack]
    @Query private var contexts: [DailyContext]
    @Query private var plans: [TherapyPlan]

    @State private var showEntry = false
    @State private var showTherapy = false

    private var now: Date { app.now }
    private var todayContext: DailyContext? {
        contexts.first { AppCalendar.calendar.isDate($0.day, inSameDayAs: now) }
    }
    private var prophylaxis: TherapyPlan? { plans.first { $0.isProphylaxis } }
    private var recent: [Attack] {
        // The demo clock starts at 07:12, before the seeded 07:30 attack: hide seeded attacks
        // that have not happened yet; the user's own entries always show.
        attacks.filter { $0.extractor != "demo" || $0.date <= now }
            .sorted { $0.date > $1.date }.prefix(3).map { $0 }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: ND.S.gap) {
                HStack {
                    Text("Zdravo, \(app.firstName)")
                        .font(ND.F.body(19, .semibold, relativeTo: .title3))
                        .foregroundStyle(ND.C.text)
                    Spacer()
                    Avatar(initial: app.initial) { path.append(.settings) }
                }
                VStack(alignment: .leading, spacing: 18) {
                    Text(Fmt.weekdayDayMonth(now))
                        .font(ND.F.body(13, relativeTo: .footnote))
                        .foregroundStyle(ND.C.muted)
                    DisplayTitle(text: "Tvoj dan")
                }
                DashedRule()
                chips
                tiles
                recentSection
            }
            .padding(.horizontal, ND.S.screenH)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .background(ND.C.bg.ignoresSafeArea())
        .overlay(alignment: .bottom) { toast.padding(.bottom, 190) }
        .fullScreenCover(isPresented: $showEntry) {
            QuickEntryView()
        }
        .task(id: app.useDemoDate) {
            // Real date: fetch today's pressure (Open-Meteo) and HealthKit data. Demo data stays as is.
            guard !app.useDemoDate else { return }
            await ContextService().refresh(day: app.now, in: context)
        }
        .sheet(isPresented: $showTherapy) {
            TherapySheet(plan: prophylaxis, context: todayContext)
                .presentationDetents([.medium])
        }
    }

    // MARK: Sections

    private var chips: some View {
        HStack(spacing: 6) {
            Chip(title: "Danas", active: true)
            Button { path.append(.calendar) } label: { Chip(title: "Sedmica") }
            Button { path.append(.calendar) } label: { Chip(title: "Mjesec") }
            Button { showTherapy = true } label: { Chip(title: "Terapija") }
        }
        .buttonStyle(.plain)
    }

    private var tiles: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                sleepTile
                pressureTile
                therapyTile
            }
        }
        .contentMargins(.horizontal, ND.S.screenH, for: .scrollContent)
        .scrollIndicators(.hidden)
        .padding(.horizontal, -ND.S.screenH)
    }

    private var sleepTile: some View {
        let hours = todayContext?.sleepHours
        return Tile(icon: "moon.fill",
                    value: hours.map(Fmt.sleep) ?? "—",
                    key: "san noćas",
                    badge: hours.flatMap { isShortSleep($0) ? "manje" : nil },
                    fill: ND.C.jade)
            .accessibilityLabel("San noćas: \(hours.map(Fmt.sleep) ?? "nema podatka")")
    }

    private var pressureTile: some View {
        let p = todayContext?.pressureMslHpa
        let change = todayContext?.pressureChange24hHpa
        let badge: String? = change.flatMap { $0 < -3 ? "pada" : ($0 > 3 ? "raste" : nil) }
        return Tile(icon: "waveform.path.ecg",
                    value: p.map { "\(Int($0.rounded())) hPa" } ?? "—",
                    key: "pritisak", badge: badge, fill: ND.C.lilac)
    }

    private var therapyTile: some View {
        Button { toggleTherapy() } label: {
            Tile(icon: "pill",
                 value: prophylaxis?.timeText ?? "—",
                 key: prophylaxis?.name ?? "terapija",
                 badge: todayContext?.prophylaxisTaken == true ? "uzeto ✓" : nil,
                 fill: ND.C.ice, light: true)
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityHint("Dodirni da označiš da je terapija uzeta")
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Posljednji zapisi").font(ND.F.body(15)).foregroundStyle(ND.C.muted)
                Spacer()
                Button("Sve") { path.append(.calendar) }
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
            }
            .padding(.bottom, 4)
            if recent.isEmpty {
                Text("Još nema zapisa. Kad napad krene, drži dugme ispod.")
                    .font(ND.F.body(16))
                    .foregroundStyle(ND.C.muted)
                    .padding(.vertical, 16)
            } else {
                ForEach(recent) { a in
                    Button { path.append(.attack(a.id)) } label: {
                        ListItemRow(title: a.titleWithIntensity, meta: meta(a))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var bottomBar: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                Button { path.append(.calendar) } label: { Chip(title: "Kalendar") }
                Button { path.append(.insights) } label: { Chip(title: "Uvidi") }
                Button { path.append(.report) } label: { Chip(title: "Izvještaj") }
                Spacer()
            }
            .buttonStyle(.plain)
            CTAButton(title: "Napad sada", caption: "Drži i reci šta se dešava", icon: "mic") {
                showEntry = true
            }
            .accessibilityLabel("Napad sada. Snimi glasom šta se dešava.")
        }
        .padding(.horizontal, ND.S.screenH)
        .padding(.top, 8)
        .padding(.bottom, 4)
        .background(ND.C.bg)
    }

    @ViewBuilder
    private var toast: some View {
        if let text = app.toast {
            Text(text)
                .font(ND.F.body(15, .semibold))
                .foregroundStyle(.white)
                .padding(.vertical, 10).padding(.horizontal, 18)
                .background(Capsule().fill(ND.C.jade))
                .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    // MARK: Helpers

    private func meta(_ a: Attack) -> String {
        var parts = [Fmt.dayMonth(a.date)]
        if let d = a.durationMinutes { parts.append(Fmt.duration(d)) }
        return parts.joined(separator: " · ")
    }

    /// Short: < 6 h or more than 1 h under the personal mean.
    private func isShortSleep(_ hours: Double) -> Bool {
        let all = contexts.compactMap(\.sleepHours)
        let mean = all.isEmpty ? hours : all.reduce(0, +) / Double(all.count)
        return hours < 6 || hours < mean - 1
    }

    private func toggleTherapy() {
        if let ctx = todayContext {
            ctx.prophylaxisTaken.toggle()
        } else {
            context.insert(DailyContext(day: app.today, prophylaxisTaken: true, source: "manual"))
        }
        try? context.save()
    }
}

/// Therapy overview: prophylaxis plan and today's "uzeto" toggle.
struct TherapySheet: View {
    let plan: TherapyPlan?
    let context: DailyContext?
    @Environment(\.modelContext) private var modelContext
    @Environment(AppState.self) private var app

    var body: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            Text("Terapija").font(ND.F.body(13)).foregroundStyle(ND.C.muted)
            DisplayTitle(text: "Profilaksa", size: 44)
            if let plan {
                WhiteCard {
                    FieldRow(label: "Lijek", value: "\(plan.name) \(plan.dose)", showDivider: false)
                    FieldRow(label: "Vrijeme", value: plan.timeText)
                    FieldRow(label: "Od", value: plan.since.map { Fmt.dayMonth($0) + " " + String(AppCalendar.calendar.component(.year, from: $0)) + "." })
                }
                Toggle(isOn: Binding(
                    get: { context?.prophylaxisTaken ?? false },
                    set: { setTaken($0) })) {
                    Text("Danas uzeto").font(ND.F.body(17, .semibold)).foregroundStyle(ND.C.text)
                }
                .tint(ND.C.jade)
            } else {
                Text("Nema plana terapije. Dodaj ga u podešavanjima.")
                    .font(ND.F.body(16)).foregroundStyle(ND.C.muted)
            }
            Spacer()
        }
        .padding(ND.S.screenH)
        .padding(.top, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ND.C.bg.ignoresSafeArea())
    }

    private func setTaken(_ taken: Bool) {
        if let context {
            context.prophylaxisTaken = taken
        } else {
            modelContext.insert(DailyContext(day: app.today, prophylaxisTaken: taken, source: "manual"))
        }
        try? modelContext.save()
    }
}
