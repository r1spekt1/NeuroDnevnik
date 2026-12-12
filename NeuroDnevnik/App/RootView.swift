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
