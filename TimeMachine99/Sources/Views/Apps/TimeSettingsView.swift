import SwiftUI

struct TimeSettingsView: View {
    @EnvironmentObject var store: TimeMachineStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // OS Switcher
                groupBox(title: "Operating System Shell") {
                    HStack(spacing: 8) {
                        ForEach(RetroOS.allCases) { os in
                            Button(action: {
                                store.switchOS(to: os, syncYear: false)
                                if store.uiSoundsEnabled {
                                    DialUpModemSynth.shared.playOSStartupChime(for: os)
                                }
                            }) {
                                VStack(spacing: 4) {
                                    Image(systemName: osIcon(os))
                                        .font(.system(size: 20))
                                    Text(os.displayName)
                                        .font(.system(size: 11, weight: .bold))
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                            }
                            .buttonStyle(RetroButtonStyle(
                                surface: store.currentOS == os ? Color.yellow.opacity(0.65) : store.currentOS.windowSurface
                            ))
                        }
                    }
                }

                // Era Year Time Dial
                groupBox(title: "Internet Time Dial: \(String(store.targetYear))") {
                    VStack(alignment: .leading, spacing: 6) {
                        Slider(
                            value: Binding(
                                get: { Double(store.targetYear) },
                                set: { store.targetYear = Int($0.rounded()) }
                            ),
                            in: 1996...2009,
                            step: 1
                        )
                        HStack {
                            Text("1996").font(.system(size: 10, design: .monospaced))
                            Spacer()
                            Text("1999").font(.system(size: 10, weight: .bold, design: .monospaced))
                            Spacer()
                            Text("2003").font(.system(size: 10, design: .monospaced))
                            Spacer()
                            Text("2007").font(.system(size: 10, design: .monospaced))
                            Spacer()
                            Text("2009").font(.system(size: 10, design: .monospaced))
                        }
                        .foregroundColor(.black)

                        Text("All HTTP/HTTPS sites opened in the browser automatically resolve to the nearest Internet Archive Wayback Machine snapshot for \(String(store.targetYear)).")
                            .font(.system(size: 11))
                            .foregroundColor(Color(white: 0.25))
                    }
                }

                // Audio & Display Preferences
                groupBox(title: "CRT Display & 56k Modem") {
                    VStack(spacing: 8) {
                        Toggle("CRT Scanlines & Vignette", isOn: $store.crtScanlinesEnabled)
                        Toggle("56k Dial-Up Handshake Audio", isOn: $store.dialUpSoundEnabled)
                        Toggle("Retro OS Clicks & Chimes", isOn: $store.uiSoundsEnabled)
                        Toggle("Force 1999 Serif CSS Filter", isOn: $store.retroCSSFilterEnabled)
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.black)

                    HStack(spacing: 8) {
                        Button("Test 56k Dial-Up") {
                            DialUpModemSynth.shared.playDialUpHandshake()
                        }
                        .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

                        Button("Play Startup Chime") {
                            DialUpModemSynth.shared.playOSStartupChime(for: store.currentOS)
                        }
                        .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
                    }
                    .padding(.top, 4)
                }

                // Bookmarks Management
                groupBox(title: "Classic Bookmarks (\(store.bookmarks.count))") {
                    HStack {
                        Text("Restore curated 1996–2008 Wayback, Gopher, and Gemini portals.")
                            .font(.system(size: 11))
                            .foregroundColor(Color(white: 0.25))
                        Spacer()
                        Button("Reset") {
                            store.resetBookmarks()
                        }
                        .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
                    }
                }
            }
            .padding(12)
        }
        .background(store.currentOS.windowSurface)
    }

    private func osIcon(_ os: RetroOS) -> String {
        switch os {
        case .win98: return "pc"
        case .macOS9: return "desktopcomputer"
        case .iPhoneOS1: return "iphone.gen1"
        }
    }

    private func groupBox<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Color(red: 0.0, green: 0.0, blue: 0.5))
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .retroBevel(sunken: false, surface: Color(white: 0.84))
    }
}
