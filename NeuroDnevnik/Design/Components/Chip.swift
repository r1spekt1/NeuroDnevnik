import SwiftUI

/// Equal-width segments in one dark bar; the selected one is cobalt. Filters and report periods.
struct SegmentedBar<T: Hashable>: View {
    let items: [T]
    let title: (T) -> String
    @Binding var selection: T

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.self) { item in
                let on = item == selection
                Button { selection = item } label: {
                    Text(title(item))
                        .font(ND.F.body(15, .semibold, relativeTo: .subheadline))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .foregroundStyle(on ? .white : ND.C.text)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(RoundedRectangle(cornerRadius: 12).fill(on ? ND.C.cobalt : .clear))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 16).fill(ND.C.surface))
    }
}

/// Rounded-rectangle button content: primary (cobalt) or secondary (dark surface).
struct ActionLabel: View {
    let title: String
    var icon: String? = nil
    var primary = false
    var wide = false

    var body: some View {
        HStack(spacing: 8) {
            if let icon { Image(systemName: icon).font(.system(size: 16, weight: .semibold)) }
            Text(title).font(ND.F.body(16, .semibold)).lineLimit(1).minimumScaleFactor(0.85)
        }
        .foregroundStyle(primary ? .white : ND.C.text)
        .padding(.horizontal, 12)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: 50)
        .background(RoundedRectangle(cornerRadius: 16).fill(primary ? ND.C.cobalt : ND.C.surface))
        .contentShape(RoundedRectangle(cornerRadius: 16))
    }
}

struct ActionButton: View {
    let title: String
    var icon: String? = nil
    var primary = false
    var wide = false
    var action: () -> Void

    var body: some View {
        Button(action: action) { ActionLabel(title: title, icon: icon, primary: primary, wide: wide) }
            .buttonStyle(PressScaleStyle())
    }
}

/// "Gotovo" in a sheet header: plain text, no capsule.
struct DoneButton: View {
    var action: () -> Void

    var body: some View {
        Button("Gotovo", action: action)
            .font(ND.F.body(17, .semibold))
            .foregroundStyle(ND.C.ice)
    }
}

/// Trailing mark on a field row: something to add, or a question for later.
enum FieldAccessory {
    case add, later

    var view: some View {
        Image(systemName: self == .add ? "plus.circle.fill" : "clock.fill")
            .font(.system(size: 24))
            .foregroundStyle(self == .add ? ND.C.cobalt : ND.C.cardMuted)
            .accessibilityLabel(self == .add ? "Dodaj" : "Kasnije")
    }
}

/// One fact in big letters (type, time, medication; date, intensity, duration). Tap to edit when it has an action.
/// Put three in an HStack with `.fixedSize(horizontal: false, vertical: true)` so they share one height.
struct SummaryTile: View {
    let label: String
    let value: String
    var highlighted = false
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) { content }
                .buttonStyle(PressScaleStyle())
                .accessibilityLabel("\(label): \(value)")
        } else {
            content.accessibilityElement(children: .combine)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label.uppercased())
                .font(ND.F.body(11, .bold, relativeTo: .caption2))
                .tracking(0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundStyle(highlighted ? Color.white.opacity(0.85) : ND.C.ice)
            Text(value)
                .font(ND.F.display(22))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 84, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 18).fill(highlighted ? ND.C.cobalt : ND.C.surface))
        .contentShape(RoundedRectangle(cornerRadius: 18))
    }
}

/// A short note on a dark card with an icon, instead of a loose grey line under the content.
struct NoteCard: View {
    let text: String
    var icon = "info.circle.fill"

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(ND.C.ice)
            Text(text)
                .font(ND.F.body(15, .semibold))
                .foregroundStyle(ND.C.text)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 16).fill(ND.C.surface))
        .accessibilityElement(children: .combine)
    }
}

/// A full-width row to pick one or several options in an edit sheet.
struct SelectRow: View {
    let title: String
    let on: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title).font(ND.F.body(17))
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 20))
            }
            .foregroundStyle(on ? .white : ND.C.text)
            .padding(.vertical, 12).padding(.horizontal, 16)
            .background(RoundedRectangle(cornerRadius: 16).fill(on ? ND.C.cobalt : ND.C.surface))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
