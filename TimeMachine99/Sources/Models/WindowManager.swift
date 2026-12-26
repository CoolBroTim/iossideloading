import SwiftUI

enum RetroAppID: String, CaseIterable, Identifiable, Codable {
    case browser
    case minesweeper
    case paint
    case notepad
    case irc
    case calculator
    case settings

    var id: String { rawValue }

    func title(for os: RetroOS) -> String {
        switch self {
        case .browser: return os.browserTitle
        case .minesweeper: return os == .macOS9 ? "Mine Sweeper" : "Minesweeper"
        case .paint: return os == .macOS9 ? "Retro Paint" : (os == .iPhoneOS1 ? "Sketch" : "Paint")
        case .notepad: return os.notepadTitle
        case .irc: return os.ircTitle
        case .calculator: return "Calculator"
        case .settings: return os == .iPhoneOS1 ? "Settings" : "Time Machine"
        }
    }

    func iconLabel(for os: RetroOS) -> String {
        switch self {
        case .browser:
            switch os {
            case .win98: return "Internet Explorer"
            case .macOS9: return "Netscape"
            case .iPhoneOS1: return "Safari"
            }
        case .minesweeper: return "Minesweeper"
        case .paint: return os == .iPhoneOS1 ? "Sketch" : "Paint"
        case .notepad: return os.notepadTitle
        case .irc: return os == .iPhoneOS1 ? "Chat" : "IRC Chat"
        case .calculator: return "Calculator"
        case .settings: return os == .iPhoneOS1 ? "Settings" : "Time Dial"
        }
    }

    var systemSymbol: String {
        switch self {
        case .browser: return "globe"
        case .minesweeper: return "flag.fill"
        case .paint: return "paintbrush.fill"
        case .notepad: return "doc.text.fill"
        case .irc: return "bubble.left.and.bubble.right.fill"
        case .calculator: return "plus.forwardslash.minus"
        case .settings: return "clock.arrow.circlepath"
        }
    }
}

struct RetroWindowState: Identifiable {
    let id: RetroAppID
    var isOpen: Bool
    var isMinimized: Bool
    var isMaximized: Bool
    var isShaded: Bool // Classic Mac OS 9 WindowShade!
    var offset: CGSize
    var zIndex: Double
}

@MainActor
final class WindowManager: ObservableObject {
    @Published var windows: [RetroAppID: RetroWindowState] = [:]
    @Published var focusedApp: RetroAppID? = .browser
    @Published var activeIOS1App: RetroAppID? = nil
    private var nextZ: Double = 10

    init() {
        open(.browser, maximized: true)
    }

    var openWindows: [RetroWindowState] {
        windows.values.filter { $0.isOpen }.sorted { $0.zIndex < $1.zIndex }
    }

    var visibleWindows: [RetroWindowState] {
        openWindows.filter { !$0.isMinimized }
    }

    func open(_ app: RetroAppID, maximized: Bool = false) {
        nextZ += 1
        if var existing = windows[app] {
            existing.isOpen = true
            existing.isMinimized = false
            existing.isShaded = false
            if maximized { existing.isMaximized = true }
            existing.zIndex = nextZ
            windows[app] = existing
        } else {
            let cascade = CGFloat((windows.count % 4) * 14)
            windows[app] = RetroWindowState(
                id: app,
                isOpen: true,
                isMinimized: false,
                isMaximized: maximized || app == .browser,
                isShaded: false,
                offset: CGSize(width: cascade, height: cascade),
                zIndex: nextZ
            )
        }
        focusedApp = app
        activeIOS1App = app
    }

    func focus(_ app: RetroAppID) {
        guard var win = windows[app], win.isOpen else { return }
        nextZ += 1
        win.zIndex = nextZ
        win.isMinimized = false
        windows[app] = win
        focusedApp = app
    }

    func close(_ app: RetroAppID) {
        windows[app]?.isOpen = false
        if focusedApp == app {
            focusedApp = visibleWindows.last?.id
        }
        if activeIOS1App == app {
            activeIOS1App = nil
        }
    }

    func toggleMinimize(_ app: RetroAppID) {
        guard var win = windows[app], win.isOpen else { return }
        win.isMinimized.toggle()
        if !win.isMinimized {
            nextZ += 1
            win.zIndex = nextZ
            focusedApp = app
        } else if focusedApp == app {
            focusedApp = windows.values.filter { $0.isOpen && !$0.isMinimized && $0.id != app }.sorted { $0.zIndex < $1.zIndex }.last?.id
        }
        windows[app] = win
    }

    func toggleMaximize(_ app: RetroAppID) {
        guard var win = windows[app], win.isOpen else { return }
        win.isMaximized.toggle()
        win.isShaded = false
        nextZ += 1
        win.zIndex = nextZ
        windows[app] = win
        focusedApp = app
    }

    func toggleShade(_ app: RetroAppID) {
        guard var win = windows[app], win.isOpen else { return }
        win.isShaded.toggle()
        windows[app] = win
    }

    func move(_ app: RetroAppID, by delta: CGSize) {
        guard var win = windows[app], !win.isMaximized else { return }
        win.offset = CGSize(width: win.offset.width + delta.width, height: win.offset.height + delta.height)
        windows[app] = win
    }
}
