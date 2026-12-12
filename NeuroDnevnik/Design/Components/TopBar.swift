import SwiftUI

/// Back chevron + avatar (→ Settings) on pushed screens.
struct TopBar: View {
    @Environment(AppState.self) private var app
    var path: Binding<[Route]>? = nil

    var body: some View {
        HStack {
            BackButton()
            Spacer()
            if let path {
                Avatar(initial: app.initial) { path.wrappedValue.append(.settings) }
            } else {
                Avatar(initial: app.initial)
            }
        }
    }
}
