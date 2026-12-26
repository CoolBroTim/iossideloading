import SwiftUI

enum CyberTab: String, CaseIterable, Identifiable {
    case deck = "DECK"
    case run = "CRT"
    case code = "CODE"
    case sprite = "SPR"
    case hardware = "SYS"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .deck: return "square.grid.2x2.fill"
        case .run: return "tv.fill"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .sprite: return "paintbrush.pointed.fill"
        case .hardware: return "cpu.fill"
        }
    }
}

struct CyberdeckRootView: View {
    @EnvironmentObject var storage: AppletStorage
    @EnvironmentObject var runtime: CyberRuntime
    @EnvironmentObject var webIDE: LocalWebUploader

    @State private var selectedTab: CyberTab = .deck
    @State private var editingAppletID: String?
    @State private var clockText: String = ""

    private let clockTimer = Timer.publish(every: 10, on: .main, in: .common).autoconnect()

    var body: some View {
        let theme = storage.theme
        VStack(spacing: 0) {
            // Top Cyberdeck Status HUD
            topHUD

            // Active Tab View
            Group {
                switch selectedTab {
                case .deck:
                    DeckLauncherView(
                        onLaunch: { applet in
                            editingAppletID = applet.id
                            runtime.launch(applet)
                            selectedTab = .run
                        },
                        onEdit: { applet in
                            editingAppletID = applet.id
                            selectedTab = .code
                        }
                    )
                case .run:
                    AppletRunnerView(onEditActive: {
                        editingAppletID = runtime.activeApplet?.id ?? storage.applets.first?.id
                        selectedTab = .code
                    })
                case .code:
                    CodeEditorView(editingAppletID: $editingAppletID) { applet in
                        runtime.launch(applet)
                        selectedTab = .run
                    }
                case .sprite:
                    SpriteEditorView()
                case .hardware:
                    HardwareLabView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Bottom Hardware Console Navigation Bar
            bottomTabBar
        }
        .background(theme.background.ignoresSafeArea())
        .preferredColorScheme(theme.isLightTheme ? .light : .dark)
        .onAppear {
            runtime.attachStorage(storage)
            webIDE.attachStorage(storage)
            updateClock()
        }
        .onReceive(clockTimer) { _ in updateClock() }
    }

    private var topHUD: some View {
        let theme = storage.theme
        return HStack(spacing: 8) {
            Text("CYBERDECK//OS")
                .font(.system(size: 13, weight: .black, design: .monospaced))
                .foregroundColor(theme.primary)

            Text(runtime.jitEnabled ? "JIT:ON" : "JIT:OFF")
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .foregroundColor(runtime.jitEnabled ? .black : theme.primary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(runtime.jitEnabled ? Color.green : theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(runtime.jitEnabled ? Color.green : theme.primary.opacity(0.6), lineWidth: 1))
                .cornerRadius(3)

            Spacer()

            if webIDE.isRunning {
                Image(systemName: "wifi")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.green)
            }

            Button(action: cycleTheme) {
                Text(theme.displayName.uppercased())
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(theme.secondary.opacity(0.6), lineWidth: 1))
            }
            .buttonStyle(.plain)

            Text(clockText)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(theme.surface)
        .overlay(Rectangle().frame(height: 1).foregroundColor(theme.primary.opacity(0.45)), alignment: .bottom)
    }

    private var bottomTabBar: some View {
        let theme = storage.theme
        return HStack(spacing: 0) {
            ForEach(CyberTab.allCases) { tab in
                let isSelected = selectedTab == tab
                Button(action: { selectedTab = tab }) {
                    VStack(spacing: 3) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 15, weight: .bold))
                        Text(tab.rawValue)
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    }
                    .foregroundColor(isSelected ? theme.background : theme.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(isSelected ? theme.primary : Color.clear)
                }
                .buttonStyle(.plain)
            }
        }
        .background(theme.surface)
        .overlay(Rectangle().frame(height: 1).foregroundColor(theme.primary.opacity(0.45)), alignment: .top)
    }

    private func cycleTheme() {
        let all = CyberTheme.allCases
        if let idx = all.firstIndex(of: storage.theme) {
            let next = all[(idx + 1) % all.count]
            storage.theme = next
            runtime.applyTheme(next)
        }
    }

    private func updateClock() {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        clockText = df.string(from: Date())
    }
}
