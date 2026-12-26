import SwiftUI
import UIKit

struct HardwareLabView: View {
    @EnvironmentObject var storage: AppletStorage
    @EnvironmentObject var runtime: CyberRuntime
    @EnvironmentObject var webIDE: LocalWebUploader
    @ObservedObject private var sensors = HardwareSensorBridge.shared

    var body: some View {
        let theme = storage.theme
        ScrollView {
            VStack(spacing: 12) {
                // 1. Live 12 Pro Max LiDAR Depth Sonar Card
                deckPanel(title: "LIDAR DEPTH SCANNER (16x12)") {
                    HStack {
                        Text(sensors.isLiDARSupported
                             ? (sensors.isLiDARRunning ? "ARKIT SCENE DEPTH: LIVE" : "LIDAR READY (TAP START)")
                             : "NO LIDAR SENSOR (SIMULATED)")
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(sensors.isLiDARRunning ? .green : theme.mutedText)
                        Spacer()
                        if sensors.isLiDARSupported {
                            Button(sensors.isLiDARRunning ? "STOP LIDAR" : "START LIDAR") {
                                if sensors.isLiDARRunning {
                                    sensors.stopLiDAR()
                                } else {
                                    sensors.startLiDAR()
                                }
                            }
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(theme.background)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(sensors.isLiDARRunning ? Color.red : theme.primary)
                            .cornerRadius(4)
                        }
                    }

                    // Live LiDAR Heatmap Canvas
                    Canvas { ctx, size in
                        let cols = HardwareSensorBridge.lidarCols
                        let rows = HardwareSensorBridge.lidarRows
                        let cw = size.width / CGFloat(cols)
                        let ch = size.height / CGFloat(rows)
                        for r in 0..<rows {
                            for c in 0..<cols {
                                let d = sensors.lidarGridSnapshot[r * cols + c]
                                let norm = max(0.0, min(1.0, Double(d) / 4.5))
                                let color = Color(hue: 0.02 + norm * 0.34, saturation: 0.9, brightness: max(0.25, 1.0 - norm * 0.6))
                                let rect = CGRect(x: CGFloat(c) * cw + 1, y: CGFloat(r) * ch + 1, width: cw - 2, height: ch - 2)
                                ctx.fill(Path(rect), with: .color(color))
                            }
                        }
                    }
                    .frame(height: 150)
                    .background(Color.black)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))
                }

                // 2. Live Hardware Telemetry
                deckPanel(title: "HARDWARE TELEMETRY") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        telemetryBox(label: "MAGNETIC EMF", value: String(format: "%.1f uT", sensors.emfMicroTesla))
                        telemetryBox(label: "BAROMETER", value: String(format: "%.2f kPa", sensors.pressureKPa))
                        telemetryBox(label: "PITCH / ROLL", value: String(format: "%.2f / %.2f", sensors.pitch, sensors.roll))
                        telemetryBox(label: "ACCEL (G)", value: String(format: "%.2f, %.2f", sensors.accelX, sensors.accelY))
                    }
                }

                // 3. JIT & LiveContainer Diagnostics
                deckPanel(title: "JIT & LIVECONTAINER STATUS") {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(runtime.jitEnabled ? Color.green : Color.orange)
                                    .frame(width: 8, height: 8)
                                Text(runtime.jitEnabled ? "JIT ACTIVE (CS_DEBUGGED)" : "JIT-LESS INTERPRETER MODE")
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(theme.primary)
                            }
                            Text(String(format: "csops flags: 0x%08X", runtime.csFlags))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.mutedText)
                            Text("Lua 5.4 runs natively JIT-less at 60fps. JavaScriptCore applets auto-accelerate when launched via LiveContainer + StikDebug JIT.")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.mutedText)
                        }
                        Spacer()
                    }

                    HStack(spacing: 8) {
                        Button("RE-CHECK JIT") {
                            runtime.refreshJITStatus()
                        }
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary, lineWidth: 1))

                        Button("OPEN STIKDEBUG") {
                            if let url = URL(string: "stikdebug://") {
                                UIApplication.shared.open(url)
                            }
                        }
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.background)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(theme.secondary)
                        .cornerRadius(4)
                    }
                }

                // 4. Wi-Fi Web IDE Server
                deckPanel(title: "WI-FI WEB IDE (PC / MAC BROWSER)") {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(webIDE.serverURLText)
                                .font(.system(size: 12, weight: .bold, design: .monospaced))
                                .foregroundColor(webIDE.isRunning ? .green : theme.mutedText)
                            Text("Edit & push Lua/JS applets from a desktop browser straight into LiveContainer.")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(theme.mutedText)
                        }
                        Spacer()
                        Button(webIDE.isRunning ? "STOP" : "START") {
                            webIDE.toggle()
                        }
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.background)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(webIDE.isRunning ? Color.red : theme.primary)
                        .cornerRadius(4)
                    }
                }

                // 5. Cyberdeck Display & Chassis Theme
                deckPanel(title: "CHASSIS THEME & CRT SHADER") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(CyberTheme.allCases) { item in
                            Button(action: {
                                storage.theme = item
                                runtime.applyTheme(item)
                            }) {
                                HStack {
                                    Circle().fill(item.primary).frame(width: 10, height: 10)
                                    Text(item.displayName)
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(storage.theme == item ? theme.background : theme.primary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(storage.theme == item ? theme.primary : theme.background)
                                .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.6), lineWidth: 1))
                                .cornerRadius(4)
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Toggle(isOn: $storage.scanlinesEnabled) {
                        Text("Metal CRT Scanlines & Phosphor Glow")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(theme.primary)
                    }
                    .tint(theme.primary)
                    .padding(.top, 4)
                }
            }
            .padding(12)
        }
        .onAppear {
            runtime.refreshJITStatus()
        }
    }

    private func deckPanel<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        let theme = storage.theme
        return VStack(alignment: .leading, spacing: 8) {
            Text("// \(title)")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(theme.secondary)
            content()
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.surface)
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(theme.primary.opacity(0.45), lineWidth: 1))
        .cornerRadius(6)
    }

    private func telemetryBox(label: String, value: String) -> some View {
        let theme = storage.theme
        return VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(theme.mutedText)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundColor(theme.primary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(theme.background)
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary.opacity(0.35), lineWidth: 1))
        .cornerRadius(4)
    }
}
