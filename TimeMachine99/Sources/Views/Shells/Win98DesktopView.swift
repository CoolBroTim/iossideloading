import SwiftUI

struct Win98DesktopView: View {
    @EnvironmentObject var store: TimeMachineStore
    @EnvironmentObject var wm: WindowManager
    @State private var showStartMenu = false
    @State private var clockString = ""

    private let clockTimer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geo in
                ZStack {
                    // Classic Win98 Teal Desktop
                    RetroOS.win98.desktopColor
                        .onTapGesture {
                            showStartMenu = false
                        }

                    // Desktop Icons (top-left vertical columns)
                    HStack {
                        LazyVGrid(columns: [GridItem(.fixed(78)), GridItem(.fixed(78))], alignment: .leading, spacing: 14) {
                            ForEach(RetroAppID.allCases) { app in
                                desktopIcon(app)
                            }
                        }
                        .padding(12)
                        Spacer()
                    }
                    .frame(maxHeight: .infinity, alignment: .top)

                    // Floating / Maximized Windows
                    ForEach(wm.visibleWindows) { win in
                        RetroWindowView(
                            os: .win98,
                            state: win,
                            isFocused: wm.focusedApp == win.id,
                            containerSize: geo.size,
                            onFocus: { wm.focus(win.id) },
                            onClose: { wm.close(win.id) },
                            onMinimize: { wm.toggleMinimize(win.id) },
                            onMaximize: { wm.toggleMaximize(win.id) },
                            onShade: { wm.toggleShade(win.id) },
                            onMove: { delta in wm.move(win.id, by: delta) }
                        ) {
                            RetroAppContentRouter(app: win.id)
                        }
                    }

                    // Classic Start Menu Popup
                    if showStartMenu {
                        VStack {
                            Spacer()
                            HStack {
                                startMenuView
                                Spacer()
                            }
                        }
                        .zIndex(9999)
                    }
                }
            }

            // Classic Win98 Taskbar
            taskbarView
        }
        .background(RetroOS.win98.windowSurface)
        .onAppear { updateClock() }
        .onReceive(clockTimer) { _ in updateClock() }
    }

    private func desktopIcon(_ app: RetroAppID) -> some View {
        Button(action: {
            showStartMenu = false
            if store.uiSoundsEnabled {
                DialUpModemSynth.shared.playClick(for: .win98)
            }
            wm.open(app)
        }) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(red: 0.90, green: 0.92, blue: 0.96).opacity(0.92))
                        .frame(width: 40, height: 40)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.black.opacity(0.6), lineWidth: 1))
                    Image(systemName: app.systemSymbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(iconTint(app))
                }
                Text(app.iconLabel(for: .win98))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                    .shadow(color: .black, radius: 1, x: 1, y: 1)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .frame(width: 72)
        }
        .buttonStyle(.plain)
    }

    private func iconTint(_ app: RetroAppID) -> Color {
        switch app {
        case .browser: return Color(red: 0.0, green: 0.42, blue: 0.85)
        case .minesweeper: return .red
        case .paint: return .purple
        case .notepad: return Color(red: 0.1, green: 0.45, blue: 0.55)
        case .irc: return Color(red: 0.85, green: 0.50, blue: 0.0)
        case .calculator: return Color(red: 0.15, green: 0.50, blue: 0.25)
        case .settings: return Color(red: 0.0, green: 0.20, blue: 0.55)
        }
    }

    private var taskbarView: some View {
        HStack(spacing: 4) {
            // Start Button
            Button(action: {
                showStartMenu.toggle()
                if store.uiSoundsEnabled {
                    DialUpModemSynth.shared.playClick(for: .win98)
                }
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "square.grid.2x2.fill")
                        .font(.system(size: 12))
                        .foregroundColor(Color(red: 0.0, green: 0.45, blue: 0.75))
                    Text("Start")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(.black)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .retroBevel(sunken: showStartMenu, surface: RetroOS.win98.windowSurface)
            }
            .buttonStyle(.plain)

            // Open Window Taskbar Buttons
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 3) {
                    ForEach(wm.openWindows) { win in
                        let isActive = wm.focusedApp == win.id && !win.isMinimized
                        Button(action: {
                            if isActive {
                                wm.toggleMinimize(win.id)
                            } else {
                                wm.focus(win.id)
                            }
                        }) {
                            HStack(spacing: 4) {
                                Image(systemName: win.id.systemSymbol)
                                    .font(.system(size: 10))
                                Text(win.id.iconLabel(for: .win98))
                                    .font(.system(size: 11, weight: isActive ? .bold : .regular))
                                    .lineLimit(1)
                            }
                            .foregroundColor(.black)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 5)
                            .frame(maxWidth: 120)
                            .retroBevel(sunken: isActive, surface: isActive ? Color(white: 0.86) : RetroOS.win98.windowSurface)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // System Tray: Era Badge + Clock
            HStack(spacing: 5) {
                Button(action: { wm.open(.settings) }) {
                    Text("'\(String(store.targetYear).suffix(2))")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(Color(red: 0.0, green: 0.0, blue: 0.55))
                }
                .buttonStyle(.plain)

                Text(clockString)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.black)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .retroBevel(sunken: true, surface: RetroOS.win98.windowSurface)
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 4)
        .background(RetroOS.win98.windowSurface)
        .overlay(Rectangle().frame(height: 1.5).foregroundColor(.white), alignment: .top)
    }

    private var startMenuView: some View {
        HStack(spacing: 0) {
            // Iconic vertical "Windows 98" navy sidebar
            ZStack(alignment: .bottom) {
                LinearGradient(
                    gradient: Gradient(colors: [Color(red: 0.0, green: 0.0, blue: 0.45), Color(red: 0.05, green: 0.35, blue: 0.72)]),
                    startPoint: .bottom,
                    endPoint: .top
                )
                Text("Windows 98")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(-90))
                    .fixedSize()
                    .padding(.bottom, 56)
            }
            .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                ForEach(RetroAppID.allCases) { app in
                    Button(action: {
                        showStartMenu = false
                        wm.open(app)
                    }) {
                        HStack(spacing: 8) {
                            Image(systemName: app.systemSymbol)
                                .frame(width: 18)
                                .foregroundColor(iconTint(app))
                            Text(app.title(for: .win98))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(.black)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                    }
                    .buttonStyle(.plain)
                }

                Divider()

                // Quick OS Switcher inside Start Menu
                Button(action: {
                    showStartMenu = false
                    store.switchOS(to: .macOS9)
                    if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: .macOS9) }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "desktopcomputer").frame(width: 18).foregroundColor(.gray)
                        Text("Switch to Mac OS 9...").font(.system(size: 12, weight: .semibold)).foregroundColor(.black)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.plain)

                Button(action: {
                    showStartMenu = false
                    store.switchOS(to: .iPhoneOS1)
                    if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: .iPhoneOS1) }
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: "iphone").frame(width: 18).foregroundColor(.black)
                        Text("Switch to iPhone OS 1...").font(.system(size: 12, weight: .semibold)).foregroundColor(.black)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                }
                .buttonStyle(.plain)
            }
            .frame(width: 215)
            .padding(.vertical, 4)
        }
        .retroBevel(sunken: false, surface: RetroOS.win98.windowSurface)
        .padding(.leading, 4)
        .padding(.bottom, 2)
    }

    private func updateClock() {
        let df = DateFormatter()
        df.dateFormat = "h:mm a"
        clockString = df.string(from: Date())
    }
}
