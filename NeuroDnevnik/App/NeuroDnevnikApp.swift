import SwiftUI
import SwiftData

@main
struct NeuroDnevnikApp: App {
    private let container: ModelContainer
    @State private var appState: AppState

    init() {
        let state = AppState()
        let isTesting = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        container = isTesting ? Persistence.makeInMemory() : Persistence.makeContainer()
        if !isTesting { DemoSeeder.seedIfNeeded(container: container, appState: state) }
        _appState = State(initialValue: state)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .preferredColorScheme(.dark)
        }
        .modelContainer(container)
    }
}
