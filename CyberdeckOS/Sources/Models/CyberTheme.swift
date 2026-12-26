import SwiftUI

enum CyberTheme: String, CaseIterable, Identifiable, Codable {
    case amberCRT = "amber"
    case greenPhosphor = "green"
    case casioLCD = "casio"
    case neonDeck = "neon"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .amberCRT: return "Amber CRT"
        case .greenPhosphor: return "Phosphor"
        case .casioLCD: return "Casio LCD"
        case .neonDeck: return "Neon Deck"
        }
    }

    var background: Color {
        switch self {
        case .amberCRT: return Color(red: 0.06, green: 0.04, blue: 0.02)
        case .greenPhosphor: return Color(red: 0.02, green: 0.06, blue: 0.03)
        case .casioLCD: return Color(red: 0.56, green: 0.62, blue: 0.48)
        case .neonDeck: return Color(red: 0.05, green: 0.04, blue: 0.11)
        }
    }

    var surface: Color {
        switch self {
        case .amberCRT: return Color(red: 0.12, green: 0.08, blue: 0.03)
        case .greenPhosphor: return Color(red: 0.05, green: 0.12, blue: 0.06)
        case .casioLCD: return Color(red: 0.62, green: 0.68, blue: 0.54)
        case .neonDeck: return Color(red: 0.10, green: 0.08, blue: 0.20)
        }
    }

    var primary: Color {
        switch self {
        case .amberCRT: return Color(red: 1.0, green: 0.69, blue: 0.0)
        case .greenPhosphor: return Color(red: 0.20, green: 1.0, blue: 0.42)
        case .casioLCD: return Color(red: 0.10, green: 0.14, blue: 0.09)
        case .neonDeck: return Color(red: 0.0, green: 0.92, blue: 1.0)
        }
    }

    var secondary: Color {
        switch self {
        case .amberCRT: return Color(red: 1.0, green: 0.42, blue: 0.10)
        case .greenPhosphor: return Color(red: 0.60, green: 1.0, blue: 0.72)
        case .casioLCD: return Color(red: 0.22, green: 0.27, blue: 0.19)
        case .neonDeck: return Color(red: 1.0, green: 0.22, blue: 0.72)
        }
    }

    var mutedText: Color {
        switch self {
        case .amberCRT: return Color(red: 0.72, green: 0.48, blue: 0.14)
        case .greenPhosphor: return Color(red: 0.18, green: 0.62, blue: 0.30)
        case .casioLCD: return Color(red: 0.26, green: 0.31, blue: 0.22)
        case .neonDeck: return Color(red: 0.56, green: 0.66, blue: 0.88)
        }
    }

    var isLightTheme: Bool {
        self == .casioLCD
    }

    /// 0 = CRT scanline + glow, 1 = Casio LCD pixel matrix
    var metalShaderMode: Int32 {
        self == .casioLCD ? 1 : 0
    }

    /// 16-color RGBA8888 (little-endian 0xAABBGGRR) palette for the 160x160 framebuffer.
    /// Index 0 is background, 7 is crisp primary foreground, 1..15 cover vibrant retro accents.
    var framebufferPalette: [UInt32] {
        switch self {
        case .casioLCD:
            // Classic 4-level LCD grayscale-green mapped across 16 indices
            let c0 = rgba(154, 170, 128)
            let c1 = rgba(114, 130, 94)
            let c2 = rgba(64, 78, 52)
            let c3 = rgba(22, 30, 18)
            return [c0, c3, c2, c2, c2, c1, c1, c3, c3, c2, c2, c2, c2, c1, c2, c1]
        case .amberCRT:
            return [
                rgba(14, 9, 4),      // 0: deep CRT obsidian
                rgba(64, 34, 8),     // 1: dark bronze
                rgba(138, 42, 16),   // 2: burnt crimson
                rgba(48, 92, 46),    // 3: muted emerald
                rgba(176, 98, 22),   // 4: warm ochre
                rgba(98, 72, 42),    // 5: dim amber grey
                rgba(196, 152, 92),  // 6: light parchment
                rgba(255, 224, 148), // 7: bright amber-white
                rgba(255, 64, 48),   // 8: alert red
                rgba(255, 148, 0),   // 9: vivid orange
                rgba(255, 214, 40),  // 10: bright gold
                rgba(104, 224, 96),  // 11: phosphor green
                rgba(76, 186, 255),  // 12: cyan-blue
                rgba(166, 118, 196), // 13: violet
                rgba(255, 118, 164), // 14: pink
                rgba(255, 186, 86)   // 15: signature amber
            ]
        case .greenPhosphor:
            return [
                rgba(6, 16, 8),      // 0: phosphor black
                rgba(18, 52, 26),    // 1
                rgba(110, 44, 44),   // 2
                rgba(24, 98, 44),    // 3
                rgba(142, 112, 32),  // 4
                rgba(58, 96, 66),    // 5
                rgba(156, 218, 168), // 6
                rgba(220, 255, 228), // 7: bright white-green
                rgba(255, 78, 78),   // 8
                rgba(255, 168, 48),  // 9
                rgba(228, 255, 86),  // 10
                rgba(48, 255, 108),  // 11: signature green
                rgba(66, 224, 232),  // 12
                rgba(148, 136, 224), // 13
                rgba(255, 128, 188), // 14
                rgba(128, 255, 164)  // 15
            ]
        case .neonDeck:
            // Classic PICO-8 inspired vibrant 16-color palette
            return [
                rgba(12, 10, 24),    // 0: midnight
                rgba(29, 43, 83),    // 1: dark blue
                rgba(126, 37, 83),   // 2: dark purple
                rgba(0, 135, 81),    // 3: dark green
                rgba(171, 82, 54),   // 4: brown
                rgba(95, 87, 79),    // 5: dark grey
                rgba(194, 195, 199), // 6: light grey
                rgba(255, 241, 232), // 7: white
                rgba(255, 0, 77),    // 8: neon red
                rgba(255, 163, 0),   // 9: orange
                rgba(255, 236, 39),  // 10: yellow
                rgba(0, 228, 54),    // 11: neon green
                rgba(41, 173, 255),  // 12: cyan
                rgba(131, 118, 156), // 13: lavender
                rgba(255, 119, 168), // 14: hot pink
                rgba(255, 204, 170)  // 15: peach
            ]
        }
    }

    private func rgba(_ r: UInt32, _ g: UInt32, _ b: UInt32, _ a: UInt32 = 255) -> UInt32 {
        return (a << 24) | (b << 16) | (g << 8) | r
    }
}
