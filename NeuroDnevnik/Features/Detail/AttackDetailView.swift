import SwiftUI

struct AttackDetailView: View {
    let attackID: UUID

    var body: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            BackButton()
            DisplayTitle(text: "Zapis")
            Spacer()
        }
        .padding(.horizontal, ND.S.screenH)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
