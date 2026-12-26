import SwiftUI

struct AppletRunnerView: View {
    @EnvironmentObject var storage: AppletStorage
    @EnvironmentObject var runtime: CyberRuntime
    var onEditActive: () -> Void

    @State private var showConsole = false
    @State private var showGamepad = true

    var body: some View {
        let theme = storage.theme
        VStack(spacing: 8) {
            // Active Applet Action Strip
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(runtime.activeApplet?.title ?? "NO CARTRIDGE")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.primary)
                        .lineLimit(1)
                    Text(String(format: "%.0f FPS • %@ • %@", runtime.fps, runtime.activeApplet?.language.badgeText ?? "--", runtime.jitEnabled ? "JIT:ON" : "JIT-LESS"))
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(theme.mutedText)
                }

                Spacer()

                runnerIconButton(symbol: "arrow.counterclockwise") {
                    if let app = runtime.activeApplet {
                        runtime.launch(app)
                    }
                }

                runnerIconButton(symbol: storage.soundMuted ? "speaker.slash.fill" : "speaker.wave.2.fill") {
                    storage.soundMuted.toggle()
                }

                runnerIconButton(symbol: "terminal") {
                    showConsole.toggle()
                }

                runnerIconButton(symbol: "chevron.left.forwardslash.chevron.right") {
                    onEditActive()
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)

            // Metal 160x160 CRT Display Bezel with direct zero-scroll-conflict touch forwarding
            GeometryReader { geo in
                let side = min(geo.size.width, geo.size.height, 360)
                ZStack {
                    MetalCRTView(
                        runtime: runtime,
                        theme: theme,
                        scanlinesEnabled: storage.scanlinesEnabled
                    )
                    .frame(width: side, height: side)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(theme.primary.opacity(0.85), lineWidth: 2)
                    )
                    .shadow(color: theme.primary.opacity(theme.isLightTheme ? 0.0 : 0.28), radius: 10)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                let nx = Int32((val.location.x / max(1, side)) * Double(CyberFramebuffer.width))
                                let ny = Int32((val.location.y / max(1, side)) * Double(CyberFramebuffer.height))
                                runtime.setTouch(x: nx, y: ny, down: true)
                            }
                            .onEnded { val in
                                let nx = Int32((val.location.x / max(1, side)) * Double(CyberFramebuffer.width))
                                let ny = Int32((val.location.y / max(1, side)) * Double(CyberFramebuffer.height))
                                runtime.setTouch(x: nx, y: ny, down: false)
                            }
                    )
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(minHeight: 230, maxHeight: 356)
            .padding(.horizontal, 12)

            // Runtime Error Banner
            if let err = runtime.lastError {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.red)
                    Text(err)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(.red)
                        .lineLimit(3)
                    Spacer()
                }
                .padding(8)
                .background(Color.red.opacity(0.14))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.red.opacity(0.6), lineWidth: 1))
                .padding(.horizontal, 12)
            }

            // Live Console Drawer (scrollable inside itself so CRT drags stay crisp)
            if showConsole {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("CONSOLE OUTPUT")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(theme.primary)
                        Spacer()
                        Button("CLEAR") { runtime.consoleLines.removeAll() }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(theme.mutedText)
                    }
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(Array(runtime.consoleLines.suffix(20).enumerated()), id: \.offset) { _, line in
                                Text(line)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(line.hasPrefix("ERR:") ? .red : theme.primary.opacity(0.9))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(maxHeight: 90)
                }
                .padding(8)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.primary.opacity(0.4), lineWidth: 1))
                .padding(.horizontal, 12)
            }

            // Virtual Cyberdeck Gamepad
            if showGamepad {
                gamepadView
                    .padding(.horizontal, 12)
            }

            Spacer(minLength: 4)
        }
    }

    private func runnerIconButton(symbol: String, action: @escaping () -> Void) -> some View {
        let theme = storage.theme
        return Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(theme.primary)
                .frame(width: 32, height: 30)
                .background(theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.55), lineWidth: 1))
                .cornerRadius(4)
        }
        .buttonStyle(.plain)
    }

    private var gamepadView: some View {
        let theme = storage.theme
        return HStack(spacing: 16) {
            // D-Pad (0=left, 1=right, 2=up, 3=down)
            VStack(spacing: 4) {
                holdPadButton(label: "▲", index: 2, width: 46, height: 42)
                HStack(spacing: 4) {
                    holdPadButton(label: "◀", index: 0, width: 46, height: 42)
                    Rectangle()
                        .fill(theme.surface)
                        .frame(width: 40, height: 42)
                        .overlay(Circle().fill(theme.primary.opacity(0.25)).frame(width: 14, height: 14))
                    holdPadButton(label: "▶", index: 1, width: 46, height: 42)
                }
                holdPadButton(label: "▼", index: 3, width: 46, height: 42)
            }

            Spacer()

            // Action Buttons (4=A, 5=B)
            HStack(spacing: 14) {
                holdCircleButton(label: "B", index: 5, tint: theme.secondary)
                    .offset(y: 16)
                holdCircleButton(label: "A", index: 4, tint: theme.primary)
                    .offset(y: -12)
            }
            .padding(.trailing, 8)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(theme.surface.opacity(0.75))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(theme.primary.opacity(0.35), lineWidth: 1))
        .cornerRadius(8)
    }

    private func holdPadButton(label: String, index: Int, width: CGFloat, height: CGFloat) -> some View {
        let theme = storage.theme
        return HoldButtonView(
            onDown: { runtime.setButton(index, pressed: true) },
            onUp: { runtime.setButton(index, pressed: false) }
        ) { pressed in
            Text(label)
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundColor(pressed ? theme.background : theme.primary)
                .frame(width: width, height: height)
                .background(pressed ? theme.primary : theme.background)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.primary.opacity(0.75), lineWidth: 1.5))
                .cornerRadius(6)
        }
    }

    private func holdCircleButton(label: String, index: Int, tint: Color) -> some View {
        let theme = storage.theme
        return HoldButtonView(
            onDown: { runtime.setButton(index, pressed: true) },
            onUp: { runtime.setButton(index, pressed: false) }
        ) { pressed in
            Text(label)
                .font(.system(size: 18, weight: .heavy, design: .monospaced))
                .foregroundColor(pressed ? theme.background : tint)
                .frame(width: 56, height: 56)
                .background(pressed ? tint : theme.background)
                .clipShape(Circle())
                .overlay(Circle().stroke(tint, lineWidth: 2))
        }
    }
}

/// Immediate press-and-release touch responder for zero-latency virtual gamepad controls.
private struct HoldButtonView<Label: View>: View {
    let onDown: () -> Void
    let onUp: () -> Void
    @ViewBuilder let label: (Bool) -> Label
    @State private var isPressed = false

    var body: some View {
        label(isPressed)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !isPressed {
                            isPressed = true
                            onDown()
                        }
                    }
                    .onEnded { _ in
                        isPressed = false
                        onUp()
                    }
            )
    }
}
