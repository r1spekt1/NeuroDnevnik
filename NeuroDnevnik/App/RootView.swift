import SwiftUI
import SwiftData

enum Route: Hashable {
    case calendar
    case insights
    case report
    case settings
    case attack(UUID)
}

/// Home is the hub; every other screen is pushed on this stack.
struct RootView: View {
    @State private var path: [Route] = []
    @Environment(AppState.self) private var app

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(path: $path)
                .navigationDestination(for: Route.self) { route in
                    destination(route)
                        .toolbar(.hidden, for: .navigationBar)
                        .background(ND.C.bg.ignoresSafeArea())
                }
                .toolbar(.hidden, for: .navigationBar)
        }
        .tint(ND.C.cobalt)
        .overlay(alignment: .bottom) {
            // Short confirmations ("Zapis sačuvan", "Ključ sačuvan") above the bottom button, on every screen.
            if let text = app.toast {
                Text(text)
                    .font(ND.F.body(15, .semibold))
                    .foregroundStyle(.white)
                    .padding(.vertical, 10).padding(.horizontal, 18)
                    .background(Capsule().fill(ND.C.jade))
                    .padding(.bottom, 140)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.2), value: app.toast)
    }

    @ViewBuilder
    private func destination(_ route: Route) -> some View {
        switch route {
        case .calendar: CalendarView(path: $path)
        case .insights: InsightsView(path: $path)
        case .report: ReportView(path: $path)
        case .settings: SettingsView()
        case .attack(let id): AttackDetailView(attackID: id)
        }
    }
}
