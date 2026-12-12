import SwiftUI

struct QuickEntryView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading) {
            BackButton(systemName: "chevron.down") { dismiss() }
            Spacer()
        }
        .padding(.horizontal, ND.S.screenH)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ND.C.bg.ignoresSafeArea())
    }
}
