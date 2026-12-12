import SwiftUI

/// Colored rounded tile: icon well + optional badge on top, value + key at the bottom.
struct Tile: View {
    let icon: String
    let value: String
    let key: String
    var badge: String? = nil
    var fill: Color = ND.C.jade
    var light = false            // ice tile: graphite text
    var width: CGFloat = 150
    var height: CGFloat = 168

    private var fg: Color { light ? ND.C.graphite : .white }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(fg)
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: ND.R.iconWell)
                        .fill(light ? ND.C.graphite.opacity(0.1) : Color.white.opacity(0.18)))
                Spacer()
                if let badge {
                    Text(badge)
                        .font(ND.F.body(11, .bold, relativeTo: .caption2))
                        .foregroundStyle(ND.C.graphite)
                        .padding(.vertical, 4).padding(.horizontal, 8)
                        .background(Capsule().fill(Color.white.opacity(0.9)))
                }
            }
            Spacer(minLength: 0)
            Text(value)
                .font(ND.F.body(21, .bold, relativeTo: .title3))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(key)
                .font(ND.F.body(13, relativeTo: .footnote))
                .opacity(0.9)
                .padding(.top, 2)
                .lineLimit(1)
        }
        .foregroundStyle(fg)
        .padding(14)
        .frame(width: width, height: height, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ND.R.tile).fill(fill))
        .accessibilityElement(children: .combine)
    }
}

/// Big-number tile (calendar stats, insights mini tiles).
struct NumberTile: View {
    var label: String? = nil
    let number: String
    let key: String
    var fill: Color
    var numberSize: CGFloat = 40
    var height: CGFloat = 118

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let label {
                Text(label)
                    .font(ND.F.body(11, .bold, relativeTo: .caption2))
                    .tracking(0.8)
                    .opacity(0.85)
            }
            if label == nil {
                Text(number).font(ND.F.display(numberSize)).padding(.top, 2)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                Text(number).font(ND.F.display(numberSize)).lineLimit(1).minimumScaleFactor(0.6)
            }
            Text(key)
                .font(ND.F.body(13, relativeTo: .footnote))
                .opacity(0.9)
                .padding(.top, 2)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: ND.R.tile).fill(fill))
        .accessibilityElement(children: .combine)
    }
}
