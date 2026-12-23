import SwiftUI

/// The colors of the app icon: a green ring on a dark tile. Everything else is the Mac's own.
enum Look {
    static let night = LinearGradient(colors: [Color(hex: 0x2A2F3B), Color(hex: 0x11141C)], startPoint: .top, endPoint: .bottom)
    /// For drawing on the dark tile.
    static let ring = Color(hex: 0x33D180)
    /// Behind white text.
    static let action = Color(hex: 0x0D8550)
    /// For text and symbols on the Mac's own background.
    static let accent = Color(light: 0x0B7A48, dark: 0x33D180)
    static let caution = Color(light: 0x8F5600, dark: 0xF0B14A)
    static let trouble = Color(light: 0xB3261E, dark: 0xFF8A80)

    static let card = Color(nsColor: .controlBackgroundColor)
    static let line = Color(nsColor: .separatorColor)

    /// Each kind of finding keeps its color. They can be told apart by people who are color-blind.
    static func color(of scan: Scan) -> Color {
        switch scan {
        case .junk: return Color(hex: 0x26A567)
        case .developer: return Color(hex: 0x3987E5)
        case .largeFiles: return Color(hex: 0xC98500)
        }
    }
}

extension Color {
    init(hex: UInt32) { self.init(nsColor: NSColor(hex: hex)) }

    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light) })
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .background(Look.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Look.line))
    }
}
