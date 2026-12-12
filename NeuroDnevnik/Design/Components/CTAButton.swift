import SwiftUI

/// Cobalt call to action: Anton title + caption on the left, white circle with an icon on the right.
struct CTAButton: View {
    let title: String
    let caption: String
    let icon: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text(title.uppercased())
                        .font(ND.F.display(30))
                        .lineLimit(1)
                    Text(caption)
                        .font(ND.F.body(13, relativeTo: .footnote))
                        .opacity(0.85)
                }
                .foregroundStyle(.white)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(ND.C.cobalt)
                    .frame(width: 60, height: 60)
                    .background(Circle().fill(.white))
            }
            .padding(.vertical, 20).padding(.leading, 24).padding(.trailing, 20)
            .background(RoundedRectangle(cornerRadius: ND.R.cta).fill(ND.C.cobalt))
            .contentShape(RoundedRectangle(cornerRadius: ND.R.cta))
        }
        .buttonStyle(PressScaleStyle())
    }
}

/// Cobalt container with an inner white card (Confirm: "SAČUVAJ ZAPIS").
struct InnerCTAButton: View {
    let title: String
    var icon = "checkmark"
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title.uppercased())
                    .font(ND.F.display(26))
                    .foregroundStyle(ND.C.graphite)
                Spacer()
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(Circle().fill(ND.C.graphite))
            }
            .padding(.vertical, 16).padding(.leading, 20).padding(.trailing, 14)
            .background(RoundedRectangle(cornerRadius: ND.R.innerCTA).fill(ND.C.clinic))
            .padding(10)
            .background(RoundedRectangle(cornerRadius: ND.R.cta).fill(ND.C.cobalt))
        }
        .buttonStyle(PressScaleStyle())
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
