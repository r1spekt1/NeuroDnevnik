import SwiftUI

/// The whole spoken (or typed) text on a dark card, as on Quick entry.
struct TranscriptCard: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("TRANSKRIPT")
                .font(ND.F.body(11, .bold, relativeTo: .caption2))
                .tracking(0.8)
                .foregroundStyle(ND.C.ice)
            Text("„\(text)“")
                .font(ND.F.body(17))
                .lineSpacing(5)
                .foregroundStyle(ND.C.text)
                .textSelection(.enabled)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.surface))
        .accessibilityElement(children: .combine)
    }
}
