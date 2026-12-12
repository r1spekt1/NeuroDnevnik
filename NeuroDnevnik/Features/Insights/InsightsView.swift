import SwiftUI

struct InsightsView: View {
    @Binding var path: [Route]

    var body: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            BackButton()
            DisplayTitle(text: "Uvidi")
            Spacer()
        }
        .padding(.horizontal, ND.S.screenH)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
