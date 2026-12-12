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

/// Home list item: intensity badge in its calendar color, type in Anton, date and duration.
struct AttackRow: View {
    let title: String
    let intensity: Int?
    let meta: String

    var body: some View {
        HStack(spacing: 14) {
            Text(intensity.map(String.init) ?? "–")
                .font(ND.F.display(24))
                .foregroundStyle(intensity.map { $0 >= 8 } == true ? ND.C.graphite : .white)
                .frame(width: 48, height: 48)
                .background(RoundedRectangle(cornerRadius: 14).fill(ND.intensityColor(intensity) ?? ND.C.line))
            VStack(alignment: .leading, spacing: 3) {
                Text(title.uppercased())
                    .font(ND.F.display(22))
                    .foregroundStyle(ND.C.text)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(meta)
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(ND.C.muted)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 20).fill(ND.C.surface))
        .contentShape(RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(intensity.map { "jačina \($0) od 10" } ?? "jačina nije rečena"), \(meta)")
    }
}
