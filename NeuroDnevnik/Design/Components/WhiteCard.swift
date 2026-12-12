import SwiftUI

/// White (clinic) card with graphite text.
struct WhiteCard<Content: View>: View {
    var vertical: CGFloat = 6
    var horizontal: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .padding(.vertical, vertical).padding(.horizontal, horizontal)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(ND.C.graphite)
            .background(RoundedRectangle(cornerRadius: ND.R.card).fill(ND.C.clinic))
            // Controls (toggles) on a white card need light-mode contrast.
            .environment(\.colorScheme, .light)
    }
}

/// Field row on a white card: uppercase label, value, optional trailing pill.
struct FieldRow: View {
    let label: String
    let value: String?
    var placeholder = "Nije rečeno"
    var pill: String? = nil
    var pillStyle: StatusPill.Style = .cobalt
    var showDivider = true

    var body: some View {
        VStack(spacing: 0) {
            if showDivider { Rectangle().fill(ND.C.cardLine).frame(height: 1) }
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(label.uppercased())
                        .font(ND.F.body(11, .bold, relativeTo: .caption2))
                        .tracking(0.6)
                        .foregroundStyle(ND.C.cardMuted)
                    if let value, !value.isEmpty {
                        Text(value)
                            .font(ND.F.body(16, .semibold))
                            .foregroundStyle(ND.C.graphite)
                    } else {
                        Text(placeholder)
                            .font(ND.F.body(16))
                            .foregroundStyle(ND.C.cardMuted)
                    }
                }
                Spacer()
                if let pill { StatusPill(title: pill, style: pillStyle) }
            }
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
    }
}

/// Home list item: title, meta, trailing arrow, bottom divider.
struct ListItemRow: View {
    let title: String
    let meta: String

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(ND.F.body(18)).foregroundStyle(ND.C.text)
                    Text(meta).font(ND.F.body(12, relativeTo: .caption)).foregroundStyle(ND.C.muted)
                }
                Spacer()
                Text("→")
                    .font(ND.F.body(22))
                    .foregroundStyle(ND.C.text)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 12)
            Rectangle().fill(ND.C.line).frame(height: 1)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
