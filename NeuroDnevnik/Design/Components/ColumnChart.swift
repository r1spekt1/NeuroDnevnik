import SwiftUI

/// Small column chart: count above each column, label (and an optional note) below.
/// Insights cards use Dynamic Type fonts; the report paper (`fixed`) uses fixed sizes.
struct ColumnChart: View {
    struct Column: Identifiable {
        let id: Int
        let label: String
        let value: Int
        var note: String? = nil
        var solid = true
    }

    let columns: [Column]
    var color: Color = .white
    var fixed = false
    var maxHeight: CGFloat = 64

    private func font(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        fixed ? ND.F.fixed(size, weight) : ND.F.body(size, weight, relativeTo: .caption)
    }

    var body: some View {
        let top = CGFloat(max(columns.map(\.value).max() ?? 0, 1))
        HStack(alignment: .bottom, spacing: fixed ? 4 : 6) {
            ForEach(columns) { c in
                VStack(spacing: fixed ? 2 : 4) {
                    Text("\(c.value)").font(font(fixed ? 9 : 12, .bold))
                    RoundedRectangle(cornerRadius: fixed ? 3 : 4)
                        .fill(color.opacity(c.solid ? 1 : 0.4))
                        .frame(maxWidth: fixed ? 26 : .infinity)
                        .frame(height: max(3, maxHeight * CGFloat(c.value) / top))
                    Text(c.label).font(font(fixed ? 9 : 12)).lineLimit(1).minimumScaleFactor(0.8)
                    if let note = c.note {
                        Text(note).font(font(fixed ? 8 : 11)).opacity(0.85)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
