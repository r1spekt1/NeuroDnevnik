import SwiftUI

struct Avatar: View {
    let initial: String
    var action: (() -> Void)? = nil

    var body: some View {
        if let action {
            Button(action: action) { circle }
                .buttonStyle(.plain)
                .accessibilityLabel("Podešavanja")
        } else {
            circle.accessibilityHidden(true)
        }
    }

    private var circle: some View {
        Text(initial)
            .font(ND.F.body(16, .bold))
            .foregroundStyle(.white)
            .frame(width: 40, height: 40)
            .background(Circle().fill(ND.C.lilac))
    }
}

/// Back chevron used on pushed screens.
struct BackButton: View {
    @Environment(\.dismiss) private var dismiss
    var systemName = "chevron.left"
    var action: (() -> Void)? = nil

    var body: some View {
        Button { if let action { action() } else { dismiss() } } label: {
            Image(systemName: systemName)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(ND.C.text)
                .frame(width: 40, height: 40, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(systemName == "chevron.down" ? "Zatvori" : "Nazad")
    }
}

/// 1 pt dashed rule (Home, under the display title).
struct DashedRule: View {
    var body: some View {
        Line()
            .stroke(ND.C.line, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .frame(height: 1)
    }

    private nonisolated struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 0, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            return p
        }
    }
}
