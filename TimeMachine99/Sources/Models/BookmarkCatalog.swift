import Foundation

struct RetroBookmark: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var url: String
    var yearHint: Int?
    var category: String
    var iconName: String

    init(id: String = UUID().uuidString, title: String, url: String, yearHint: Int? = nil, category: String = "Classic Web", iconName: String = "globe") {
        self.id = id
        self.title = title
        self.url = url
        self.yearHint = yearHint
        self.category = category
        self.iconName = iconName
    }
}

enum BookmarkCatalog {
    static let defaults: [RetroBookmark] = [
        RetroBookmark(id: "yahoo99", title: "Yahoo! Directory", url: "http://www.yahoo.com/", yearHint: 1999, category: "Portals", iconName: "magnifyingglass"),
        RetroBookmark(id: "google99", title: "Google! Beta", url: "http://www.google.com/", yearHint: 1999, category: "Portals", iconName: "magnifyingglass.circle"),
        RetroBookmark(id: "spacejam96", title: "Space Jam (1996)", url: "http://www.spacejam.com/", yearHint: 1997, category: "Icons", iconName: "sparkles"),
        RetroBookmark(id: "apple98", title: "Apple Computer", url: "http://www.apple.com/", yearHint: 1998, category: "Tech", iconName: "desktopcomputer"),
        RetroBookmark(id: "slashdot99", title: "Slashdot: News for Nerds", url: "http://slashdot.org/", yearHint: 1999, category: "Tech", iconName: "terminal"),
        RetroBookmark(id: "microsoft98", title: "Microsoft.com", url: "http://www.microsoft.com/", yearHint: 1998, category: "Tech", iconName: "window.ceiling"),
        RetroBookmark(id: "wiki01", title: "Wikipedia (2001)", url: "http://www.wikipedia.com/", yearHint: 2001, category: "Reference", iconName: "book"),
        RetroBookmark(id: "cnn99", title: "CNN Interactive", url: "http://www.cnn.com/", yearHint: 1999, category: "News", iconName: "newspaper"),
        RetroBookmark(id: "ign99", title: "IGN Games", url: "http://www.ign.com/", yearHint: 1999, category: "Gaming", iconName: "gamecontroller"),
        RetroBookmark(id: "nintendo99", title: "Nintendo.com", url: "http://www.nintendo.com/", yearHint: 1999, category: "Gaming", iconName: "gamecontroller.fill"),
        RetroBookmark(id: "gopher-floodgap", title: "Floodgap Gopher", url: "gopher://gopher.floodgap.com/", yearHint: nil, category: "Gopher & Gemini", iconName: "network"),
        RetroBookmark(id: "gopher-sdf", title: "SDF Public Gopher", url: "gopher://sdf.org/", yearHint: nil, category: "Gopher & Gemini", iconName: "network"),
        RetroBookmark(id: "gemini-home", title: "Project Gemini", url: "gemini://geminiprotocol.net/", yearHint: nil, category: "Gopher & Gemini", iconName: "antenna.radiowaves.left.and.right"),
        RetroBookmark(id: "frogfind", title: "FrogFind! Retro Search", url: "http://frogfind.com/", yearHint: nil, category: "Live Retro", iconName: "hare")
    ]
}
