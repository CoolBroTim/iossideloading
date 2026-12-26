import SwiftUI

struct CodeEditorView: View {
    @EnvironmentObject var storage: AppletStorage
    @EnvironmentObject var runtime: CyberRuntime
    @Binding var editingAppletID: String?
    var onRunApplet: (CyberApplet) -> Void

    @State private var draftCode: String = ""
    @State private var draftTitle: String = ""
    @State private var showAPISheet = false
    @State private var savedFlash = false

    private var currentApplet: CyberApplet? {
        if let id = editingAppletID, let found = storage.applets.first(where: { $0.id == id }) {
            return found
        }
        return storage.applets.first
    }

    private var quickSnippets: [String] {
        guard let lang = currentApplet?.language else { return [] }
        if lang == .lua {
            return ["cls(0)", "rectf(x, y, 8, 8, 10)", "circf(80, 80, 12, 11)", "text(\"HI\", 4, 4, 7)", "sfx(440, 0.1, 0, 0.25)", "btn(4)", "sensor_lidar(8, 6)", "local ", "function "]
        } else {
            return ["cls(0);", "rectf(x, y, 8, 8, 12);", "circf(80, 80, 12, 14);", "text(\"HI\", 4, 4, 7);", "sfx(520, 0.1, 1, 0.25);", "btn(4)", "sensor_lidar(8, 6)", "let ", "function "]
        }
    }

    var body: some View {
        let theme = storage.theme
        VStack(spacing: 8) {
            // Header Bar
            HStack(spacing: 6) {
                Menu {
                    ForEach(storage.applets) { app in
                        Button("[\(app.language.badgeText)] \(app.title)") {
                            loadIntoDraft(app)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(currentApplet?.language.badgeText ?? "LUA")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .foregroundColor(theme.background)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(theme.secondary)
                            .cornerRadius(3)
                        Text(draftTitle.isEmpty ? "SELECT" : draftTitle)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(theme.primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10))
                            .foregroundColor(theme.primary)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))
                    .cornerRadius(4)
                }

                Spacer()

                Button("API") { showAPISheet = true }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.5), lineWidth: 1))

                Button(action: saveOnly) {
                    Text(savedFlash ? "SAVED" : "SAVE")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button(action: saveAndRun) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                        Text("RUN")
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
            .padding(.horizontal, 10)
            .padding(.top, 6)

            // Quick Insert Bar
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(quickSnippets, id: \.self) { snip in
                        Button(action: { draftCode += "\n" + snip }) {
                            Text(snip)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.primary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 4)
                                .background(theme.surface)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.35), lineWidth: 1))
                                .cornerRadius(4)
                        }
                        .buttonStyle(.plain)
                    }
                    if let app = currentApplet, app.isBuiltIn {
                        Button("RESET BUILT-IN") {
                            storage.resetBuiltIn(id: app.id)
                            if let refreshed = storage.applets.first(where: { $0.id == app.id }) {
                                loadIntoDraft(refreshed)
                            }
                        }
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(.red)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.red.opacity(0.5), lineWidth: 1))
                    }
                }
                .padding(.horizontal, 10)
            }

            // Code Editor TextArea
            TextEditor(text: $draftCode)
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundColor(theme.primary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.primary.opacity(0.5), lineWidth: 1))
                .cornerRadius(6)
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
        }
        .onAppear {
            if let app = currentApplet {
                loadIntoDraft(app)
            }
        }
        .onChange(of: editingAppletID) { _ in
            if let app = currentApplet {
                loadIntoDraft(app)
            }
        }
        .sheet(isPresented: $showAPISheet) {
            apiReferenceSheet
        }
    }

    private func loadIntoDraft(_ app: CyberApplet) {
        editingAppletID = app.id
        draftTitle = app.title
        draftCode = app.code
    }

    private func saveOnly() {
        guard var app = currentApplet else { return }
        app.code = draftCode
        app.title = draftTitle
        storage.updateApplet(app)
        savedFlash = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            savedFlash = false
        }
    }

    private func saveAndRun() {
        guard var app = currentApplet else { return }
        app.code = draftCode
        app.title = draftTitle
        storage.updateApplet(app)
        onRunApplet(app)
    }

    private var apiReferenceSheet: some View {
        let theme = storage.theme
        return ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("CYBERDECK OS // API REF")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.primary)
                    Spacer()
                    Button("CLOSE") { showAPISheet = false }
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.secondary)
                }

                apiBlock("LIFECYCLE (LUA & JS)", [
                    "init() — called once at boot",
                    "update(dt) — called at 60 Hz",
                    "draw() — draw onto 160x160 Metal CRT"
                ])
                apiBlock("GRAPHICS (COLORS 0..15)", [
                    "cls(col) — clear screen",
                    "pix(x, y, col) — set pixel",
                    "line(x0, y0, x1, y1, col)",
                    "rect(x, y, w, h, col) / rectf(...)",
                    "circ(cx, cy, r, col) / circf(...)",
                    "text(str, x, y, col) — 5x7 bitmap font",
                    "spr(hex256, x, y, scale) — 16x16 sprite"
                ])
                apiBlock("INPUT & AUDIO", [
                    "btn(i) — 0:L 1:R 2:U 3:D 4:A 5:B",
                    "touch_x(), touch_y(), touch_down()",
                    "sfx(freq, dur, wave, vol)",
                    "  wave: 0=sq 1=tri 2=saw 3=sin 4=noise"
                ])
                apiBlock("12 PRO MAX SENSORS & SYS", [
                    "sensor_lidar(gx, gy) — 16x12 depth (m)",
                    "sensor_lidar_active() — bool",
                    "sensor_emf() — magnetometer uT",
                    "sensor_pitch(), sensor_roll()",
                    "sensor_ax(), sensor_ay(), sensor_az()",
                    "sensor_pressure() — barometer kPa",
                    "store_get(k) / store_set(k, v)",
                    "sys_time(), sys_fps(), sys_jit(), sys_battery()",
                    "log(msg) — print to console drawer"
                ])
            }
            .padding(16)
        }
        .background(theme.background.ignoresSafeArea())
    }

    private func apiBlock(_ title: String, _ lines: [String]) -> some View {
        let theme = storage.theme
        return VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .monospaced))
                .foregroundColor(theme.secondary)
            ForEach(lines, id: \.self) { line in
                Text(line)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(theme.primary)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.primary.opacity(0.4), lineWidth: 1))
        .cornerRadius(6)
    }
}
