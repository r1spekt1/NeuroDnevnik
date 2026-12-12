import SwiftUI

/// Capsule chip. Default: light; active: cobalt; tint overrides the fill (white text).
struct Chip: View {
    let title: String
    var active = false
    var tint: Color? = nil

    var body: some View {
        Text(title)
            .font(ND.F.body(13, .semibold, relativeTo: .caption))
            .lineLimit(1)
            .padding(.vertical, 8).padding(.horizontal, 14)
            .foregroundStyle(active || tint != nil ? .white : ND.C.graphite)
            .background(Capsule().fill(tint ?? (active ? ND.C.cobalt : ND.C.clinic)))
    }
}

/// A row of selectable chips.
struct ChipRow<T: Hashable>: View {
    let items: [T]
    let title: (T) -> String
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 6) {
            ForEach(items, id: \.self) { item in
                Button { selection = item } label: { Chip(title: title(item), active: item == selection) }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(item == selection ? .isSelected : [])
            }
        }
    }
}

/// Small trailing pill used on white cards ("Dodaj", "kasnije").
struct StatusPill: View {
    enum Style { case cobalt, ice }
    let title: String
    var style: Style = .cobalt

    var body: some View {
        Text(title)
            .font(ND.F.body(12, .bold, relativeTo: .caption))
            .padding(.vertical, 6).padding(.horizontal, 12)
            .foregroundStyle(style == .cobalt ? Color.white : ND.C.graphite)
            .background(Capsule().fill(style == .cobalt ? ND.C.cobalt : ND.C.ice))
    }
}
