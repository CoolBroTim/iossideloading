import SwiftUI

struct RetroAppContentRouter: View {
    let app: RetroAppID

    var body: some View {
        switch app {
        case .browser:
            RetroBrowserView()
        case .minesweeper:
            MinesweeperView()
        case .paint:
            RetroPaintView()
        case .notepad:
            RetroNotepadView()
        case .irc:
            RetroIRCView()
        case .calculator:
            RetroCalculatorView()
        case .settings:
            TimeSettingsView()
        }
    }
}

struct RootShellView: View {
    @EnvironmentObject var store: TimeMachineStore
    @EnvironmentObject var wm: WindowManager

    var body: some View {
        ZStack {
            switch store.currentOS {
            case .win98:
                Win98DesktopView()
            case .macOS9:
                MacOS9DesktopView()
            case .iPhoneOS1:
                iPhoneOS1ShellView()
            }

            if store.crtScanlinesEnabled {
                CRTOverlayView(intensity: store.currentOS == .iPhoneOS1 ? 0.08 : 0.14)
            }
        }
    }
}
