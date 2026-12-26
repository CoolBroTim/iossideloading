import SwiftUI
import UIKit

/// Interactive 16x16 Pixel-Art Sprite Studio exporting compact 256-hex strings for `spr(hex, x, y, scale)`.
struct SpriteEditorView: View {
    @EnvironmentObject var storage: AppletStorage
    @State private var pixels: [Int] = Array(repeating: 0, count: 256)
    @State private var selectedColorIndex: Int = 15
    @State private var mirrorX: Bool = true
    @State private var copiedBanner: String?

    var body: some View {
        let theme = storage.theme
        let palette = theme.framebufferPalette

        ScrollView {
            VStack(spacing: 12) {
                // Header
                HStack {
                    Text("SPRITE STUDIO 16x16")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundColor(theme.primary)
                    Spacer()
                    Button(mirrorX ? "MIRROR:ON" : "MIRROR:OFF") {
                        mirrorX.toggle()
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(mirrorX ? theme.background : theme.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(mirrorX ? theme.primary : theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary, lineWidth: 1))
                    .cornerRadius(4)

                    Button("CLEAR") {
                        pixels = Array(repeating: 0, count: 256)
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(.red)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.red.opacity(0.6), lineWidth: 1))
                }
                .padding(.horizontal, 12)
                .padding(.top, 6)

                // Interactive 16x16 Pixel Grid
                GeometryReader { geo in
                    let side = min(geo.size.width, 320)
                    let cell = side / 16.0
                    Canvas { ctx, size in
                        let step = size.width / 16.0
                        for row in 0..<16 {
                            for col in 0..<16 {
                                let idx = pixels[row * 16 + col]
                                let rect = CGRect(x: CGFloat(col) * step, y: CGFloat(row) * step, width: step, height: step)
                                ctx.fill(Path(rect), with: .color(colorFromUInt32(palette[idx & 0x0F])))
                                ctx.stroke(Path(rect), with: .color(Color.white.opacity(0.10)), lineWidth: 0.5)
                            }
                        }
                    }
                    .frame(width: side, height: side)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(theme.primary, lineWidth: 2))
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { val in
                                let col = Int(val.location.x / max(1, cell))
                                let row = Int(val.location.y / max(1, cell))
                                guard row >= 0 && row < 16 && col >= 0 && col < 16 else { return }
                                pixels[row * 16 + col] = selectedColorIndex
                                if mirrorX {
                                    pixels[row * 16 + (15 - col)] = selectedColorIndex
                                }
                            }
                    )
                    .frame(maxWidth: .infinity)
                }
                .frame(height: 326)
                .padding(.horizontal, 12)

                // 16-Color Palette Picker (0 = Transparent/Erase)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                    ForEach(0..<16, id: \.self) { idx in
                        Button(action: { selectedColorIndex = idx }) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 4)
                                    .fill(colorFromUInt32(palette[idx]))
                                    .frame(height: 30)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4)
                                            .stroke(selectedColorIndex == idx ? Color.white : theme.primary.opacity(0.3), lineWidth: selectedColorIndex == idx ? 2.5 : 1)
                                    )
                                Text(idx == 0 ? "X" : String(format: "%X", idx))
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(idx == 0 || idx == 1 ? .white : .black)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)

                // Export Actions
                HStack(spacing: 8) {
                    Button("COPY LUA SPR()") {
                        let snippet = "local MY_SPR = \"\(exportHex())\"\n-- spr(MY_SPR, 64, 64, 2)"
                        UIPasteboard.general.string = snippet
                        flashBanner("Copied Lua snippet!")
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.background)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(theme.primary)
                    .cornerRadius(4)

                    Button("COPY JS SPR()") {
                        let snippet = "const MY_SPR = \"\(exportHex())\";\n// spr(MY_SPR, 64, 64, 2);"
                        UIPasteboard.general.string = snippet
                        flashBanner("Copied JS snippet!")
                    }
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(theme.background)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(theme.secondary)
                    .cornerRadius(4)
                }
                .padding(.horizontal, 12)

                if let banner = copiedBanner {
                    Text(banner)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(.green)
                }
            }
            .padding(.bottom, 16)
        }
        .onAppear {
            loadHex(CyberApplet.defaultSpriteHex)
        }
    }

    private func loadHex(_ hex: String) {
        let chars = Array(hex.lowercased())
        guard chars.count >= 256 else { return }
        for i in 0..<256 {
            pixels[i] = Int(String(chars[i]), radix: 16) ?? 0
        }
    }

    private func exportHex() -> String {
        pixels.map { String(format: "%x", $0 & 0x0F) }.joined()
    }

    private func flashBanner(_ msg: String) {
        copiedBanner = msg
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            copiedBanner = nil
        }
    }

    private func colorFromUInt32(_ rgba: UInt32) -> Color {
        let r = Double(rgba & 0xFF) / 255.0
        let g = Double((rgba >> 8) & 0xFF) / 255.0
        let b = Double((rgba >> 16) & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }
}
