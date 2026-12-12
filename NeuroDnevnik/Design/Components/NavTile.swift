import SwiftUI

/// Big navigation button on Home: icon over an Anton label, on a dark card.
struct NavTile: View {
    let icon: String
    let title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(ND.C.ice)
                Text(title.uppercased())
                    .font(ND.F.display(20))
                    .foregroundStyle(ND.C.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 80, alignment: .bottomLeading)
            .background(RoundedRectangle(cornerRadius: 22).fill(ND.C.surface))
            .contentShape(RoundedRectangle(cornerRadius: 22))
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(title)
    }
}
