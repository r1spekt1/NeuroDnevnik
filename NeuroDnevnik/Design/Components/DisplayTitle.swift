import SwiftUI

/// Display title: Anton, uppercase, tight line height (0.95 in the mockup).
struct DisplayTitle: View {
    let text: String
    var size: CGFloat = 62
    var color: Color = ND.C.text

    var body: some View {
        Text(text.uppercased())
            .font(ND.F.display(size))
            .tracking(0.3)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(color)
            // Anton has tall ascender/descender metrics; trim them so the block is ~0.95 × size high.
            .padding(.vertical, -size * 0.27)
            .padding(.top, size * 0.08)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Small caption above a display title + display title, optional trailing avatar.
struct ScreenHeader: View {
    let caption: String
    let title: String
    var titleSize: CGFloat = 62
    var avatar: String? = nil
    var onAvatar: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 18) {
                Text(caption)
                    .font(ND.F.body(13, relativeTo: .footnote))
                    .foregroundStyle(ND.C.muted)
                DisplayTitle(text: title, size: titleSize)
            }
            Spacer(minLength: 8)
            if let avatar {
                Avatar(initial: avatar, action: onAvatar)
            }
        }
    }
}
