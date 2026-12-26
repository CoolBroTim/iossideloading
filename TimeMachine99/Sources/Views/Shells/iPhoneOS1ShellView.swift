import SwiftUI

struct iPhoneOS1ShellView: View {
    @EnvironmentObject var store: TimeMachineStore
    @EnvironmentObject var wm: WindowManager
    @State private var isLocked = true
    @State private var sliderOffset: CGFloat = 0
    @State private var clockString = ""
    @State private var dateString = ""

    private let clockTimer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    private let dockApps: [RetroAppID] = [.browser, .notepad, .irc, .settings]
    private let gridApps: [RetroAppID] = [.browser, .notepad, .minesweeper, .paint, .calculator, .irc, .settings]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                // Iconic 2007 Black Status Bar
                classicStatusBar

                if isLocked {
                    lockScreenView
                } else if let active = wm.activeIOS1App {
                    // Glossy Blue-Steel Navigation Bar + Active App
                    VStack(spacing: 0) {
                        glossyNavBar(title: active.title(for: .iPhoneOS1))
                        RetroAppContentRouter(app: active)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    springBoardView
                }
            }
        }
        .onAppear { updateClock() }
        .onReceive(clockTimer) { _ in updateClock() }
    }

    private var classicStatusBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { idx in
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: 3, height: CGFloat(4 + idx * 2))
                }
            }
            Text("AT&T")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
            Text("E")
                .font(.system(size: 10, weight: .heavy))
                .foregroundColor(.black)
                .padding(.horizontal, 3)
                .background(Color.white)
                .cornerRadius(2)

            Spacer()

            Text(clockString)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)

            Spacer()

            Text("\(String(store.targetYear))")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.green)

            // Classic glossy green battery icon
            HStack(spacing: 1) {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(Color.white, lineWidth: 1)
                    .frame(width: 22, height: 11)
                    .overlay(
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.green)
                            .padding(2)
                    )
                Rectangle()
                    .fill(Color.white)
                    .frame(width: 2, height: 5)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 24)
        .background(Color.black)
    }

    // MARK: - 2007 Slide-to-Unlock Lock Screen

    private var lockScreenView: some View {
        ZStack {
            // Iconic Earth-from-space blue/black wallpaper homage
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.02, green: 0.05, blue: 0.14),
                    Color(red: 0.05, green: 0.28, blue: 0.56),
                    Color(red: 0.01, green: 0.08, blue: 0.18),
                    Color.black
                ]),
                startPoint: .top,
                endPoint: .bottom
            )

            VStack {
                // Translucent glossy clock header
                VStack(spacing: 4) {
                    Text(clockString)
                        .font(.system(size: 62, weight: .thin, design: .default))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.7), radius: 2, y: 1)
                    Text(dateString)
                        .font(.system(size: 16, weight: .regular))
                        .foregroundColor(Color.white.opacity(0.9))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(Color.black.opacity(0.45))

                Spacer()

                // Slide to Unlock Track
                VStack(spacing: 12) {
                    GeometryReader { geo in
                        let maxSlide = max(1, geo.size.width - 74)
                        ZStack(alignment: .leading) {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(
                                    LinearGradient(
                                        gradient: Gradient(colors: [Color(white: 0.10), Color(white: 0.22)]),
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(Color.white.opacity(0.28), lineWidth: 1)
                                )

                            Text("slide to unlock")
                                .font(.system(size: 20, weight: .regular))
                                .foregroundColor(Color.white.opacity(max(0.1, 0.72 - Double(sliderOffset / maxSlide))))
                                .frame(maxWidth: .infinity)
                                .padding(.leading, 32)

                            // Silver arrow thumb
                            RoundedRectangle(cornerRadius: 11)
                                .fill(
                                    LinearGradient(
                                        gradient: Gradient(colors: [Color.white, Color(white: 0.72)]),
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(width: 66, height: 46)
                                .overlay(
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(Color(white: 0.40))
                                )
                                .padding(4)
                                .offset(x: sliderOffset)
                                .gesture(
                                    DragGesture()
                                        .onChanged { value in
                                            sliderOffset = min(max(0, value.translation.width), maxSlide)
                                        }
                                        .onEnded { _ in
                                            if sliderOffset > maxSlide * 0.65 {
                                                if store.uiSoundsEnabled {
                                                    DialUpModemSynth.shared.playOSStartupChime(for: .iPhoneOS1)
                                                }
                                                withAnimation(.easeOut(duration: 0.2)) {
                                                    isLocked = false
                                                    sliderOffset = 0
                                                }
                                            } else {
                                                withAnimation(.spring()) {
                                                    sliderOffset = 0
                                                }
                                            }
                                        }
                                )
                        }
                    }
                    .frame(height: 54)
                    .padding(.horizontal, 26)
                }
                .padding(.vertical, 22)
                .frame(maxWidth: .infinity)
                .background(Color.black.opacity(0.55))
            }
        }
    }

    // MARK: - 2007 Glossy SpringBoard

    private var springBoardView: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 20) {
                    ForEach(gridApps) { app in
                        glossyAppIcon(app)
                    }

                    // Quick OS Jump Icons right on SpringBoard
                    Button(action: {
                        store.switchOS(to: .win98)
                        if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: .win98) }
                    }) {
                        customGlossyIcon(title: "Win98", symbol: "pc", colors: [Color(red: 0.0, green: 0.55, blue: 0.55), Color(red: 0.0, green: 0.30, blue: 0.35)])
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        store.switchOS(to: .macOS9)
                        if store.uiSoundsEnabled { DialUpModemSynth.shared.playOSStartupChime(for: .macOS9) }
                    }) {
                        customGlossyIcon(title: "MacOS 9", symbol: "desktopcomputer", colors: [Color(white: 0.72), Color(white: 0.42)])
                    }
                    .buttonStyle(.plain)

                    Button(action: {
                        withAnimation { isLocked = true }
                    }) {
                        customGlossyIcon(title: "Lock", symbol: "lock.fill", colors: [Color(white: 0.35), Color(white: 0.14)])
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 18)
                .padding(.top, 22)
            }

            Spacer(minLength: 0)

            // Classic Reflective Silver Dock
            HStack(spacing: 18) {
                ForEach(dockApps) { app in
                    glossyAppIcon(app)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    gradient: Gradient(colors: [Color(white: 0.55), Color(white: 0.32), Color(white: 0.22)]),
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(Rectangle().frame(height: 1).foregroundColor(Color.white.opacity(0.45)), alignment: .top)
        }
        .background(Color.black)
    }

    private func glossyAppIcon(_ app: RetroAppID) -> some View {
        Button(action: {
            if store.uiSoundsEnabled { DialUpModemSynth.shared.playClick(for: .iPhoneOS1) }
            wm.activeIOS1App = app
        }) {
            customGlossyIcon(title: app.iconLabel(for: .iPhoneOS1), symbol: app.systemSymbol, colors: iOS1Colors(for: app))
        }
        .buttonStyle(.plain)
    }

    private func customGlossyIcon(title: String, symbol: String, colors: [Color]) -> some View {
        VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 13)
                    .fill(LinearGradient(gradient: Gradient(colors: colors), startPoint: .top, endPoint: .bottom))
                    .frame(width: 58, height: 58)
                Image(systemName: symbol)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.35), radius: 1, y: 1)
                // Signature 2007 curved glossy top highlight
                VStack {
                    RoundedRectangle(cornerRadius: 13)
                        .fill(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0.10)]),
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 58, height: 28)
                    Spacer()
                }
                .frame(width: 58, height: 58)
                .clipShape(RoundedRectangle(cornerRadius: 13))
            }
            .shadow(color: .black.opacity(0.5), radius: 3, y: 2)

            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)
        }
    }

    private func glossyNavBar(title: String) -> some View {
        HStack {
            Button(action: {
                if store.uiSoundsEnabled { DialUpModemSynth.shared.playClick(for: .iPhoneOS1) }
                wm.activeIOS1App = nil
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "house.fill")
                    Text("Home")
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    LinearGradient(
                        gradient: Gradient(colors: [Color(red: 0.34, green: 0.45, blue: 0.60), Color(red: 0.18, green: 0.28, blue: 0.42)]),
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .cornerRadius(6)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.black.opacity(0.45), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Spacer()

            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.5), radius: 1, y: -1)

            Spacer()

            Button("OS") {
                wm.activeIOS1App = .settings
            }
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.25))
            .cornerRadius(6)
        }
        .padding(.horizontal, 10)
        .frame(height: 42)
        .background(
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.56, green: 0.66, blue: 0.78),
                    Color(red: 0.36, green: 0.47, blue: 0.62),
                    Color(red: 0.26, green: 0.38, blue: 0.53)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(Rectangle().frame(height: 1).foregroundColor(Color.black.opacity(0.6)), alignment: .bottom)
    }

    private func iOS1Colors(for app: RetroAppID) -> [Color] {
        switch app {
        case .browser: return [Color(red: 0.22, green: 0.66, blue: 0.96), Color(red: 0.08, green: 0.36, blue: 0.75)]
        case .notepad: return [Color(red: 0.96, green: 0.85, blue: 0.34), Color(red: 0.72, green: 0.54, blue: 0.14)]
        case .minesweeper: return [Color(red: 0.88, green: 0.24, blue: 0.22), Color(red: 0.52, green: 0.08, blue: 0.08)]
        case .paint: return [Color(red: 0.72, green: 0.36, blue: 0.88), Color(red: 0.40, green: 0.14, blue: 0.58)]
        case .calculator: return [Color(red: 0.88, green: 0.52, blue: 0.16), Color(red: 0.58, green: 0.28, blue: 0.06)]
        case .irc: return [Color(red: 0.26, green: 0.82, blue: 0.30), Color(red: 0.10, green: 0.52, blue: 0.14)]
        case .settings: return [Color(white: 0.64), Color(white: 0.34)]
        }
    }

    private func updateClock() {
        let tf = DateFormatter()
        tf.dateFormat = "h:mm"
        clockString = tf.string(from: Date())

        let df = DateFormatter()
        df.dateFormat = "EEEE, MMMM d"
        dateString = df.string(from: Date())
    }
}
