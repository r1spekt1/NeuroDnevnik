import SwiftUI

struct CalendarView: View {
    @Binding var path: [Route]

    var body: some View {
        VStack(alignment: .leading, spacing: ND.S.gap) {
            BackButton()
            DisplayTitle(text: "Kalendar")
            Spacer()
        }
        .padding(.horizontal, ND.S.screenH)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
