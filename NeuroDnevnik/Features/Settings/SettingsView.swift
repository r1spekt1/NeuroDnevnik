import SwiftUI

struct SettingsView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            BackButton()
            DisplayTitle(text: "Podešavanja", size: 52)
            Spacer()
        }
        .padding(.horizontal, ND.S.screenH)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
