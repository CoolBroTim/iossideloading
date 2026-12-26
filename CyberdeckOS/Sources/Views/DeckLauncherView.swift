import SwiftUI

struct DeckLauncherView: View {
    @EnvironmentObject var storage: AppletStorage
    @EnvironmentObject var runtime: CyberRuntime
    var onLaunch: (CyberApplet) -> Void
    var onEdit: (CyberApplet) -> Void

    @State private var showNewSheet = false
    @State private var newTitle = ""
    @State private var newLanguage: AppletLanguage = .lua
    @State private var filterLang: AppletLanguage? = nil

    private var filteredApplets: [CyberApplet] {
        guard let lang = filterLang else { return storage.applets }
        return storage.applets.filter { $0.language == lang }
    }

    var body: some View {
        let theme = storage.theme
        VStack(spacing: 10) {
            // Filter & New Applet Bar
            HStack(spacing: 6) {
                filterPill(title: "ALL", selected: filterLang == nil) { filterLang = nil }
                filterPill(title: "LUA", selected: filterLang == .lua) { filterLang = .lua }
                filterPill(title: "JS", selected: filterLang == .javascript) { filterLang = .javascript }
                Spacer()
                Button(action: { showNewSheet = true }) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus")
                        Text("NEW")
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.background)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(theme.primary)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)

            // Applet Cartridge Cards
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(filteredApplets) { applet in
                        cartridgeCard(applet)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 16)
            }
        }
        .sheet(isPresented: $showNewSheet) {
            newAppletSheet
        }
    }

    private func filterPill(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        let theme = storage.theme
        return Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(selected ? theme.background : theme.primary)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(selected ? theme.primary : theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))
                .cornerRadius(4)
        }
        .buttonStyle(.plain)
    }

    private func cartridgeCard(_ applet: CyberApplet) -> some View {
        let theme = storage.theme
        let isActive = runtime.activeApplet?.id == applet.id && runtime.isRunning

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(theme.background)
                        .frame(width: 42, height: 42)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.primary.opacity(0.7), lineWidth: 1))
                    Image(systemName: applet.iconSymbol)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(theme.primary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(applet.title)
                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                            .foregroundColor(theme.primary)
                            .lineLimit(1)

                        Text(applet.language.badgeText)
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .foregroundColor(theme.background)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(applet.language == .lua ? theme.primary : theme.secondary)
                            .cornerRadius(3)

                        if isActive {
                            Text("LIVE")
                                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                                .foregroundColor(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 2)
                                .background(Color.green)
                                .cornerRadius(3)
                        }
                    }

                    Text(applet.subtitle)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(theme.mutedText)
                        .lineLimit(2)
                }

                Spacer(minLength: 4)
            }

            HStack(spacing: 8) {
                Button(action: { onLaunch(applet) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                        Text("BOOT")
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.background)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(theme.primary)
                    .cornerRadius(4)
                }
                .buttonStyle(.plain)

                Button(action: { onEdit(applet) }) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left.forwardslash.chevron.right")
                        Text("CODE")
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.primary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button(action: {
                    let clone = storage.duplicateApplet(applet)
                    onEdit(clone)
                }) {
                    Text("FORK")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.mutedText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.mutedText.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Spacer()

                if !applet.isBuiltIn {
                    Button(action: { storage.deleteApplet(id: applet.id) }) {
                        Image(systemName: "trash")
                            .font(.system(size: 12))
                            .foregroundColor(.red.opacity(0.85))
                            .padding(6)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(11)
        .background(theme.surface)
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isActive ? theme.primary : theme.primary.opacity(0.32), lineWidth: isActive ? 2 : 1)
        )
        .cornerRadius(6)
    }

    private var newAppletSheet: some View {
        let theme = storage.theme
        return VStack(alignment: .leading, spacing: 14) {
            Text("CREATE NEW CARTRIDGE")
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primary)

            TextField("APPLET_NAME", text: $newTitle)
                .font(.system(size: 14, design: .monospaced))
                .foregroundColor(theme.primary)
                .padding(10)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))

            HStack(spacing: 10) {
                ForEach(AppletLanguage.allCases) { lang in
                    Button(action: { newLanguage = lang }) {
                        Text(lang.displayName)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(newLanguage == lang ? theme.background : theme.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(newLanguage == lang ? theme.primary : theme.surface)
                            .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary, lineWidth: 1))
                            .cornerRadius(4)
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack {
                Button("CANCEL") { showNewSheet = false }
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.mutedText)
                Spacer()
                Button("CREATE & EDIT") {
                    let created = storage.createApplet(title: newTitle, language: newLanguage)
                    newTitle = ""
                    showNewSheet = false
                    onEdit(created)
                }
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(theme.background)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(theme.primary)
                .cornerRadius(4)
            }
            .padding(.top, 8)

            Spacer()
        }
        .padding(18)
        .background(theme.background.ignoresSafeArea())
    }
}
