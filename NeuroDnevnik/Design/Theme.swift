// Theme.swift — Neuro Dnevnik design tokens. Values come from design/mockups.html.
// Do not add colors outside this file.

import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum ND {
    enum C {
        static let bg = Color(hex: 0x0F1D2B)        // graphite
        static let graphite = Color(hex: 0x0F1D2B)
        static let surface = Color(hex: 0x182A3B)
        static let line = Color(hex: 0x2A3F53)
        static let text = Color(hex: 0xF4F7F8)
        static let muted = Color(hex: 0x8EA2B4)
        static let clinic = Color(hex: 0xF4F7F8)
        static let cobalt = Color(hex: 0x1A5FA8)
        static let jade = Color(hex: 0x147A5E)
        static let ice = Color(hex: 0xC3DCEF)
        static let lilac = Color(hex: 0x6E4BA8)
        static let mild = Color(hex: 0x2F4A63)      // intensity "blaga"
        static let futureDay = Color(hex: 0x4F6578)
        static let cardMuted = Color(hex: 0x5A6B7A)
        static let cardLine = Color(hex: 0xDCE4EA)
        static let paperLine = Color(hex: 0xE6ECF0)  // report row dividers (mockup .pr)
        static let paperText = Color(hex: 0x2D3E4E)  // report stat caption (mockup .ps span)
    }

    enum F {
        // PostScript names of the bundled fonts (registered in Info.plist › UIAppFonts)
        static let anton = "Anton-Regular"
        static let regular = "ArchivoRoman-Regular"
        static let semibold = "ArchivoRoman-SemiBold"
        static let bold = "ArchivoRoman-Bold"

        static func display(_ size: CGFloat = 62) -> Font { .custom(anton, fixedSize: size) }
        static func body(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo style: Font.TextStyle = .body) -> Font {
            let name = weight == .bold ? bold : (weight == .semibold ? semibold : regular)
            return .custom(name, size: size, relativeTo: style)
        }
        /// Fixed-size Archivo, for paper/PDF content that must not scale.
        static func fixed(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
            let name = weight == .bold ? bold : (weight == .semibold ? semibold : regular)
            return .custom(name, fixedSize: size)
        }
    }

    enum R {
        static let tile: CGFloat = 26
        static let cta: CGFloat = 28
        static let card: CGFloat = 26
        static let innerCTA: CGFloat = 22
        static let paper: CGFloat = 22
        static let iconWell: CGFloat = 10
    }

    enum S {
        static let screenH: CGFloat = 20
        static let gap: CGFloat = 16
        static let gapTight: CGFloat = 14
    }

    /// Calendar / list color for an attack intensity (see docs/04-insights.md)
    static func intensityColor(_ i: Int?) -> Color? {
        guard let i else { return nil }
        switch i {
        case ...4: return C.mild
        case 5...7: return C.cobalt
        default: return C.ice
        }
    }
}
