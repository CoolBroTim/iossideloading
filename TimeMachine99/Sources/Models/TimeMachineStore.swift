import SwiftUI

struct RetroNote: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var body: String
    var updatedAt: Date

    init(id: String = UUID().uuidString, title: String, body: String, updatedAt: Date = Date()) {
        self.id = id
        self.title = title
        self.body = body
        self.updatedAt = updatedAt
    }
}

@MainActor
final class TimeMachineStore: ObservableObject {
    @Published var currentOS: RetroOS {
        didSet { saveSettings() }
    }
    @Published var targetYear: Int {
        didSet { saveSettings() }
    }
    @Published var crtScanlinesEnabled: Bool {
        didSet { saveSettings() }
    }
    @Published var dialUpSoundEnabled: Bool {
        didSet { saveSettings() }
    }
    @Published var uiSoundsEnabled: Bool {
        didSet { saveSettings() }
    }
    @Published var retroCSSFilterEnabled: Bool {
        didSet { saveSettings() }
    }
    @Published var hasDialedUpThisSession: Bool = false
    @Published var bookmarks: [RetroBookmark] {
        didSet { saveBookmarks() }
    }
    @Published var notes: [RetroNote] {
        didSet { saveNotes() }
    }

    private let defaults = UserDefaults.standard
    private let notesURL: URL
    private let bookmarksURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.notesURL = docs.appendingPathComponent("timemachine_notes.json")
        self.bookmarksURL = docs.appendingPathComponent("timemachine_bookmarks.json")

        let savedOS = defaults.string(forKey: "tm99.os").flatMap(RetroOS.init(rawValue:)) ?? .win98
        let savedYear = defaults.integer(forKey: "tm99.year")
        self.currentOS = savedOS
        self.targetYear = savedYear >= 1996 && savedYear <= 2009 ? savedYear : 1999
        self.crtScanlinesEnabled = defaults.object(forKey: "tm99.crt") as? Bool ?? true
        self.dialUpSoundEnabled = defaults.object(forKey: "tm99.dialup") as? Bool ?? true
        self.uiSoundsEnabled = defaults.object(forKey: "tm99.uisounds") as? Bool ?? true
        self.retroCSSFilterEnabled = defaults.object(forKey: "tm99.retrocss") as? Bool ?? false

        if let data = try? Data(contentsOf: bookmarksURL),
           let loaded = try? JSONDecoder().decode([RetroBookmark].self, from: data),
           !loaded.isEmpty {
            self.bookmarks = loaded
        } else {
            self.bookmarks = BookmarkCatalog.defaults
        }

        if let data = try? Data(contentsOf: notesURL),
           let loaded = try? JSONDecoder().decode([RetroNote].self, from: data),
           !loaded.isEmpty {
            self.notes = loaded
        } else {
            self.notes = [
                RetroNote(
                    title: "README.TXT",
                    body: """
                    WELCOME TO TIMEMACHINE '99!
                    ===========================

                    Tips for exploring the retro web:
                    1. Pick a year (1996-2009) in the browser toolbar or Time Dial.
                    2. Enter any URL like yahoo.com, spacejam.com, or slashdot.org.
                    3. Try real retro protocols too:
                       - gopher://gopher.floodgap.com/
                       - gemini://geminiprotocol.net/
                    4. Switch between Windows 98, Mac OS 9, and iPhone OS 1 anytime from the Time Dial!

                    Remember to back up your floppy disks before Y2K!
                    """
                )
            ]
        }
    }

    func switchOS(to newOS: RetroOS, syncYear: Bool = false) {
        currentOS = newOS
        if syncYear {
            targetYear = newOS.defaultEraYear
        }
    }

    func addBookmark(title: String, url: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanURL = url.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanURL.isEmpty else { return }
        let entry = RetroBookmark(
            title: cleanTitle.isEmpty ? cleanURL : cleanTitle,
            url: cleanURL,
            yearHint: targetYear,
            category: "Saved",
            iconName: "star.fill"
        )
        bookmarks.insert(entry, at: 0)
    }

    func removeBookmark(id: String) {
        bookmarks.removeAll { $0.id == id }
    }

    func resetBookmarks() {
        bookmarks = BookmarkCatalog.defaults
    }

    private func saveSettings() {
        defaults.set(currentOS.rawValue, forKey: "tm99.os")
        defaults.set(targetYear, forKey: "tm99.year")
        defaults.set(crtScanlinesEnabled, forKey: "tm99.crt")
        defaults.set(dialUpSoundEnabled, forKey: "tm99.dialup")
        defaults.set(uiSoundsEnabled, forKey: "tm99.uisounds")
        defaults.set(retroCSSFilterEnabled, forKey: "tm99.retrocss")
    }

    private func saveBookmarks() {
        if let data = try? JSONEncoder().encode(bookmarks) {
            try? data.write(to: bookmarksURL, options: .atomic)
        }
    }

    private func saveNotes() {
        if let data = try? JSONEncoder().encode(notes) {
            try? data.write(to: notesURL, options: .atomic)
        }
    }
}
