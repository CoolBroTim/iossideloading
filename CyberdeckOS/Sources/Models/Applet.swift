import Foundation

enum AppletLanguage: String, CaseIterable, Identifiable, Codable {
    case lua = "lua"
    case javascript = "js"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lua: return "Lua 5.4"
        case .javascript: return "JavaScript"
        }
    }

    var badgeText: String {
        switch self {
        case .lua: return "LUA"
        case .javascript: return "JS"
        }
    }

    var fileExtension: String {
        switch self {
        case .lua: return "lua"
        case .javascript: return "js"
        }
    }
}

struct CyberApplet: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var subtitle: String
    var author: String
    var language: AppletLanguage
    var iconSymbol: String
    var code: String
    var spriteHex: String
    var isBuiltIn: Bool
    var updatedAt: Date

    init(
        id: String = UUID().uuidString,
        title: String,
        subtitle: String,
        author: String = "CYBERDECK",
        language: AppletLanguage,
        iconSymbol: String = "terminal.fill",
        code: String,
        spriteHex: String = CyberApplet.defaultSpriteHex,
        isBuiltIn: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.author = author
        self.language = language
        self.iconSymbol = iconSymbol
        self.code = code
        self.spriteHex = spriteHex
        self.isBuiltIn = isBuiltIn
        self.updatedAt = updatedAt
    }

    static let defaultSpriteHex: String = [
        "000000ffff000000",
        "0000ffffffff0000",
        "000ffffffffff000",
        "00ff00ffff00ff00",
        "00ff00ffff00ff00",
        "00ffffffffffff00",
        "00ffffffffffff00",
        "00ff88ffff88ff00",
        "00ffffffffffff00",
        "000ff000000ff000",
        "0000ffffffff0000",
        "00000ff00ff00000",
        "0000ff0000ff0000",
        "000ff000000ff000",
        "0000000000000000",
        "0000000000000000"
    ].joined()
}
