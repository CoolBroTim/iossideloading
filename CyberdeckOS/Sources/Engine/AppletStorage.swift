import Foundation
import SwiftUI

private final class ThreadSafeKVBox: @unchecked Sendable {
    private var store: [String: [String: String]] = [:]
    private let lock = NSLock()
    private let url: URL

    init(url: URL) {
        self.url = url
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([String: [String: String]].self, from: data) {
            self.store = decoded
        }
    }

    func get(appletID: String, key: String) -> String? {
        lock.lock()
        let val = store[appletID]?[key]
        lock.unlock()
        return val
    }

    func set(appletID: String, key: String, value: String) {
        lock.lock()
        var dict = store[appletID] ?? [:]
        dict[key] = value
        store[appletID] = dict
        let snapshot = store
        lock.unlock()

        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: url, options: .atomic)
        }
    }
}

@MainActor
final class AppletStorage: ObservableObject {
    @Published var applets: [CyberApplet] = []
    @Published var theme: CyberTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "cyberdeck.theme") }
    }
    @Published var scanlinesEnabled: Bool {
        didSet { UserDefaults.standard.set(scanlinesEnabled, forKey: "cyberdeck.scanlines") }
    }
    @Published var soundMuted: Bool {
        didSet {
            UserDefaults.standard.set(soundMuted, forKey: "cyberdeck.muted")
            RetroSynthEngine.shared.isMuted = soundMuted
        }
    }

    private let appletsURL: URL
    nonisolated private let kvBox: ThreadSafeKVBox

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        self.appletsURL = docs.appendingPathComponent("cyberdeck_applets.json")
        self.kvBox = ThreadSafeKVBox(url: docs.appendingPathComponent("cyberdeck_kv.json"))

        let savedTheme = UserDefaults.standard.string(forKey: "cyberdeck.theme").flatMap(CyberTheme.init(rawValue:)) ?? .amberCRT
        self.theme = savedTheme
        self.scanlinesEnabled = UserDefaults.standard.object(forKey: "cyberdeck.scanlines") as? Bool ?? true
        self.soundMuted = UserDefaults.standard.object(forKey: "cyberdeck.muted") as? Bool ?? false
        RetroSynthEngine.shared.isMuted = self.soundMuted

        loadAll()
    }

    private func loadAll() {
        if let data = try? Data(contentsOf: appletsURL),
           let decoded = try? JSONDecoder().decode([CyberApplet].self, from: data),
           !decoded.isEmpty {
            applets = decoded
            // Ensure any new built-in applets are present
            for builtIn in BuiltInApplets.all where !applets.contains(where: { $0.id == builtIn.id }) {
                applets.append(builtIn)
            }
        } else {
            applets = BuiltInApplets.all
            saveApplets()
        }
    }

    func saveApplets() {
        if let data = try? JSONEncoder().encode(applets) {
            try? data.write(to: appletsURL, options: .atomic)
        }
    }

    func createApplet(title: String, language: AppletLanguage) -> CyberApplet {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalTitle = cleanTitle.isEmpty ? "UNTITLED_\(applets.count + 1)" : cleanTitle.uppercased()
        let template: String
        if language == .lua {
            template = """
            -- \(finalTitle) (Lua 5.4)
            local x, y = 80, 80

            function init()
              log("\(finalTitle) booted!")
            end

            function update(dt)
              if btn(0) then x = x - 70 * dt end
              if btn(1) then x = x + 70 * dt end
              if btn(2) then y = y - 70 * dt end
              if btn(3) then y = y + 70 * dt end
              if touch_down() then
                x, y = touch_x(), touch_y()
              end
              if btn(4) then
                sfx(520, 0.05, 0, 0.2)
              end
            end

            function draw()
              cls(0)
              text("\(finalTitle)", 4, 4, 15)
              circf(math.floor(x), math.floor(y), 8, 10)
              text("DRAG OR D-PAD", 4, 150, 7)
            end
            """
        } else {
            template = """
            // \(finalTitle) (JavaScript / JavaScriptCore)
            let x = 80, y = 80;

            function init() {
              log("\(finalTitle) booted! JIT=" + sys_jit());
            }

            function update(dt) {
              if (btn(0)) x -= 70 * dt;
              if (btn(1)) x += 70 * dt;
              if (btn(2)) y -= 70 * dt;
              if (btn(3)) y += 70 * dt;
              if (touch_down()) {
                x = touch_x();
                y = touch_y();
              }
              if (btn(4)) sfx(620, 0.05, 1, 0.2);
            }

            function draw() {
              cls(0);
              text("\(finalTitle)", 4, 4, 15);
              circf(Math.floor(x), Math.floor(y), 8, 12);
              text("DRAG OR D-PAD", 4, 150, 7);
            }
            """
        }

        let created = CyberApplet(
            title: finalTitle,
            subtitle: "Custom \(language.displayName) applet",
            author: "USER",
            language: language,
            iconSymbol: language == .lua ? "chevron.left.forwardslash.chevron.right" : "curlybraces",
            code: template,
            isBuiltIn: false
        )
        applets.insert(created, at: 0)
        saveApplets()
        return created
    }

    func updateApplet(_ applet: CyberApplet) {
        if let idx = applets.firstIndex(where: { $0.id == applet.id }) {
            var copy = applet
            copy.updatedAt = Date()
            applets[idx] = copy
            saveApplets()
        }
    }

    func duplicateApplet(_ applet: CyberApplet) -> CyberApplet {
        let clone = CyberApplet(
            title: "\(applet.title) COPY",
            subtitle: applet.subtitle,
            author: "USER",
            language: applet.language,
            iconSymbol: applet.iconSymbol,
            code: applet.code,
            spriteHex: applet.spriteHex,
            isBuiltIn: false
        )
        applets.insert(clone, at: 0)
        saveApplets()
        return clone
    }

    func deleteApplet(id: String) {
        applets.removeAll { $0.id == id && !$0.isBuiltIn }
        saveApplets()
    }

    func resetBuiltIn(id: String) {
        guard let original = BuiltInApplets.all.first(where: { $0.id == id }),
              let idx = applets.firstIndex(where: { $0.id == id }) else { return }
        applets[idx] = original
        saveApplets()
    }

    // MARK: - Thread-safe per-applet persistent key-value storage

    nonisolated func getValue(appletID: String, key: String) -> String? {
        kvBox.get(appletID: appletID, key: key)
    }

    nonisolated func setValue(appletID: String, key: String, value: String) {
        kvBox.set(appletID: appletID, key: key, value: value)
    }
}
