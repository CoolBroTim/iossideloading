import SwiftUI

struct MacOS9DesktopView: View {
    @EnvironmentObject var store: TimeMachineStore
    @EnvironmentObject var wm: WindowManager
    @State private var showAppleMenu = false
    @State private var clockString = ""

    private let clockTimer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 0) {
            // Classic Platinum Top Menu Bar
            menuBar

            GeometryReader { geo in
                ZStack {
                    // Subtle Platinum Slate Desktop Pattern
                    ZStack {
                        RetroOS.macOS9.desktopColor
                        Canvas { ctx, size in
                            let dot = Color.white.opacity(0.06)
                            var y: CGFloat = 0
                            while y < size.height {
                                var x: CGFloat = (Int(y) % 8 == 0) ? 0 : 4
                                while x < size.width {
                                    ctx.fill(Path(CGRect(x: x, y: y, width: 2, height: 2)), with: .color(dot))
                                    x += 8
                                }
                                y += 4
                            }
                        }
                    }
                    .onTapGesture {
                        showAppleMenu = false
                    }

                    // Classic Right-Aligned Mac Finder Icons
                    HStack {
                        Spacer()
                        LazyVGrid(columns: [GridItem(.fixed(78))], spacing: 14) {
                            ForEach(RetroAppID.allCases) { app in
                                macDesktopIcon(app)
                            }
                        }
                        .padding(12)
                    }
                    .frame(maxHeight: .infinity, alignment: .top)

                    // Floating / Maximized Platinum Windows
                    ForEach(wm.visibleWindows) { win in
                        RetroWindowView(
                            os: .macOS9,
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

                    // Apple Menu Dropdown
                    if showAppleMenu {
                        VStack {
                            HStack {
                                appleMenuDropdown
                                Spacer()
                            }
                            Spacer()
                        }
                        .zIndex(9999)
                    }

                    // Classic Floating Bottom Control Strip
                    VStack {
                        Spacer()
                        HStack {
                            controlStrip
                            Spacer()
                        }
                        .padding(8)
                    }
                    .zIndex(5000)
                }
            }
        }
        .background(RetroOS.macOS9.windowSurface)
        .onAppear { updateClock() }
        .onReceive(clockTimer) { _ in updateClock() }
    }

    private var menuBar: some View {
        HStack(spacing: 12) {
            Button(action: {
                showAppleMenu.toggle()
                if store.uiSoundsEnabled { DialUpModemSynth.shared.playClick(for: .macOS9) }
            }) {
                HStack(spacing: 3) {
                    Image(systemName: "applelogo")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(showAppleMenu ? Color(red: 0.20, green: 0.35, blue: 0.72) : Color.clear)
            }
            .buttonStyle(.plain)

            Text(wm.focusedApp?.iconLabel(for: .macOS9) ?? "Finder")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.black)

            Button("File") { wm.open(.notepad) }
                .font(.system(size: 12))
                .foregroundColor(.black)

            Button("Special") { wm.open(.settings) }
                .font(.system(size: 12))
                .foregroundColor(.black)

            Spacer()

            Text("Year: \(String(store.targetYear))")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(Color(red: 0.15, green: 0.25, blue: 0.65))

            Text(clockString)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.black)
        }
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(Color(white: 0.88))
        .overlay(Rectangle().frame(height: 1).foregroundColor(Color(white: 0.35)), alignment: .bottom)
    }

    private func macDesktopIcon(_ app: RetroAppID) -> some View {
        Button(action: {
            showAppleMenu = false
            if store.uiSoundsEnabled { DialUpModemSynth.shared.playClick(for: .macOS9) }
            wm.open(app)
        }) {
            VStack(spacing: 3) {
                ZStack {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color(white: 0.90))
                        .frame(width: 40, height: 40)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black, lineWidth: 1))
                    Image(systemName: app.systemSymbol)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(Color(red: 0.18, green: 0.26, blue: 0.52))
                }
                Text(app.iconLabel(for: .macOS9))
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.white.opacity(0.88))
                    .lineLimit(1)
            }
            .frame(width: 74)
        }
        .buttonStyle(.plain)
    }

    private var appleMenuDropdown: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("About This Macintosh (1999)")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.black)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            Divider()
            ForEach(RetroAppID.allCases) { app in
                Button(action: {
                    showAppleMenu = false
                    wm.open(app)
                }) {
                    HStack(spacing: 8) {
                        Image(systemName: app.systemSymbol).frame(width: 16)
                        Text(app.title(for: .macOS9))
                            .font(.system(size: 12))
                        Spacer()
                    }
                    .foregroundColor(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
            Divider()
            Button("Boot into Windows 98") {
                showAppleMenu = false
                store.switchOS(to: .win98)
                if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: .win98) }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.blue)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            Button("Boot into iPhone OS 1") {
                showAppleMenu = false
                store.switchOS(to: .iPhoneOS1)
                if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: .iPhoneOS1) }
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.blue)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .frame(width: 225)
        .retroBevel(sunken: false, surface: Color(white: 0.90))
        .shadow(color: .black.opacity(0.3), radius: 4, x: 2, y: 2)
        .padding(.leading, 4)
    }

    private var controlStrip: some View {
        HStack(spacing: 6) {
            Button(action: { wm.open(.browser, maximized: true) }) {
                Image(systemName: "globe")
            }
            .buttonStyle(RetroButtonStyle(surface: RetroOS.macOS9.windowSurface))

            Button(action: { wm.open(.settings) }) {
                Text("\(String(store.targetYear))")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
            }
            .buttonStyle(RetroButtonStyle(surface: RetroOS.macOS9.windowSurface))

            Button(action: { store.crtScanlinesEnabled.toggle() }) {
                Image(systemName: store.crtScanlinesEnabled ? "tv.fill" : "tv")
            }
            .buttonStyle(RetroButtonStyle(surface: RetroOS.macOS9.windowSurface))

            Button("OS") {
                let next: RetroOS = .iPhoneOS1
                store.switchOS(to: next)
                if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: next) }
            }
            .buttonStyle(RetroButtonStyle(surface: RetroOS.macOS9.windowSurface))
        }
        .padding(4)
        .retroBevel(sunken: false, surface: RetroOS.macOS9.windowSurface)
    }

    private func updateClock() {
        let df = DateFormatter()
        df.dateFormat = "h:mm a"
        clockString = df.string(from: Date())
    }
}
