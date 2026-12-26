import Foundation

/// High-speed 160x160 32-bit RGBA pixel framebuffer with built-in 5x7 bitmap pixel font.
final class CyberFramebuffer {
    static let width = 160
    static let height = 160
    static let pixelCount = width * height

    private var pixels: [UInt32]
    private var palette: [UInt32]
    private let lock = NSLock()

    init(theme: CyberTheme = .amberCRT) {
        self.palette = theme.framebufferPalette
        self.pixels = Array(repeating: theme.framebufferPalette[0], count: Self.pixelCount)
    }

    func setTheme(_ theme: CyberTheme) {
        lock.lock()
        palette = theme.framebufferPalette
        lock.unlock()
    }

    func copyPixels(into destination: UnsafeMutableRawPointer) {
        lock.lock()
        pixels.withUnsafeBytes { raw in
            if let base = raw.baseAddress {
                memcpy(destination, base, Self.pixelCount * MemoryLayout<UInt32>.size)
            }
        }
        lock.unlock()
    }

    @inline(__always)
    private func resolveColor(_ index: Int32) -> UInt32 {
        let clamped = Int(index) & 0x0F
        return palette[clamped]
    }

    func cls(_ col: Int32 = 0) {
        lock.lock()
        let c = resolveColor(col)
        for i in 0..<Self.pixelCount {
            pixels[i] = c
        }
        lock.unlock()
    }

    func pix(_ x: Int32, _ y: Int32, _ col: Int32) {
        guard x >= 0 && x < Self.width && y >= 0 && y < Self.height else { return }
        lock.lock()
        pixels[Int(y) * Self.width + Int(x)] = resolveColor(col)
        lock.unlock()
    }

    func line(_ x0: Int32, _ y0: Int32, _ x1: Int32, _ y1: Int32, _ col: Int32) {
        lock.lock()
        let c = resolveColor(col)
        var cx = x0
        var cy = y0
        let dx = abs(x1 - x0)
        let sx: Int32 = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0)
        let sy: Int32 = y0 < y1 ? 1 : -1
        var err = dx + dy

        while true {
            if cx >= 0 && cx < Self.width && cy >= 0 && cy < Self.height {
                pixels[Int(cy) * Self.width + Int(cx)] = c
            }
            if cx == x1 && cy == y1 { break }
            let e2 = 2 * err
            if e2 >= dy {
                err += dy
                cx += sx
            }
            if e2 <= dx {
                err += dx
                cy += sy
            }
        }
        lock.unlock()
    }

    func rect(_ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32, _ col: Int32) {
        guard w > 0 && h > 0 else { return }
        let x2 = x + w - 1
        let y2 = y + h - 1
        line(x, y, x2, y, col)
        line(x, y2, x2, y2, col)
        line(x, y, x, y2, col)
        line(x2, y, x2, y2, col)
    }

    func rectf(_ x: Int32, _ y: Int32, _ w: Int32, _ h: Int32, _ col: Int32) {
        guard w > 0 && h > 0 else { return }
        let x0 = max(0, Int(x))
        let y0 = max(0, Int(y))
        let x1 = min(Self.width, Int(x + w))
        let y1 = min(Self.height, Int(y + h))
        guard x0 < x1 && y0 < y1 else { return }

        lock.lock()
        let c = resolveColor(col)
        for py in y0..<y1 {
            let rowStart = py * Self.width
            for px in x0..<x1 {
                pixels[rowStart + px] = c
            }
        }
        lock.unlock()
    }

    func circ(_ cx: Int32, _ cy: Int32, _ r: Int32, _ col: Int32) {
        guard r >= 0 else { return }
        lock.lock()
        let c = resolveColor(col)
        var x = r
        var y: Int32 = 0
        var err = 1 - x

        func put(_ px: Int32, _ py: Int32) {
            if px >= 0 && px < Self.width && py >= 0 && py < Self.height {
                pixels[Int(py) * Self.width + Int(px)] = c
            }
        }

        while x >= y {
            put(cx + x, cy + y); put(cx + y, cy + x)
            put(cx - y, cy + x); put(cx - x, cy + y)
            put(cx - x, cy - y); put(cx - y, cy - x)
            put(cx + y, cy - x); put(cx + x, cy - y)
            y += 1
            if err < 0 {
                err += 2 * y + 1
            } else {
                x -= 1
                err += 2 * (y - x + 1)
            }
        }
        lock.unlock()
    }

    func circf(_ cx: Int32, _ cy: Int32, _ r: Int32, _ col: Int32) {
        guard r >= 0 else { return }
        lock.lock()
        let c = resolveColor(col)
        let r2 = r * r
        let y0 = max(0, Int(cy - r))
        let y1 = min(Self.height - 1, Int(cy + r))
        let x0 = max(0, Int(cx - r))
        let x1 = min(Self.width - 1, Int(cx + r))
        if y0 <= y1 && x0 <= x1 {
            for py in y0...y1 {
                let dy = Int32(py) - cy
                let rowStart = py * Self.width
                for px in x0...x1 {
                    let dx = Int32(px) - cx
                    if dx * dx + dy * dy <= r2 {
                        pixels[rowStart + px] = c
                    }
                }
            }
        }
        lock.unlock()
    }

    func spr(_ hex256: String, _ x: Int32, _ y: Int32, _ scale: Int32 = 1) {
        let s = max(1, min(8, Int(scale)))
        let bytes = Array(hex256.utf8)
        guard bytes.count >= 256 else { return }

        lock.lock()
        for row in 0..<16 {
            for col in 0..<16 {
                let ch = bytes[row * 16 + col]
                let idx: Int
                if ch >= 48 && ch <= 57 {
                    idx = Int(ch - 48)
                } else if ch >= 97 && ch <= 102 {
                    idx = Int(ch - 87)
                } else if ch >= 65 && ch <= 70 {
                    idx = Int(ch - 55)
                } else {
                    continue
                }
                if idx == 0 { continue } // 0 is transparent
                let color = palette[idx & 0x0F]
                let bx = Int(x) + col * s
                let by = Int(y) + row * s
                for dy in 0..<s {
                    let py = by + dy
                    guard py >= 0 && py < Self.height else { continue }
                    let rowStart = py * Self.width
                    for dx in 0..<s {
                        let px = bx + dx
                        if px >= 0 && px < Self.width {
                            pixels[rowStart + px] = color
                        }
                    }
                }
            }
        }
        lock.unlock()
    }

    func text(_ str: String, _ x: Int32, _ y: Int32, _ col: Int32) {
        lock.lock()
        let c = resolveColor(col)
        var cursorX = Int(x)
        let startY = Int(y)

        for scalar in str.uppercased().unicodeScalars {
            let code = Int(scalar.value)
            if code == 10 {
                cursorX = Int(x)
                continue
            }
            let glyph = BitmapFont5x7.glyph(for: code)
            for row in 0..<7 {
                let py = startY + row
                guard py >= 0 && py < Self.height else { continue }
                let bits = glyph[row]
                let rowStart = py * Self.width
                for bit in 0..<5 {
                    if (bits & (1 << (4 - bit))) != 0 {
                        let px = cursorX + bit
                        if px >= 0 && px < Self.width {
                            pixels[rowStart + px] = c
                        }
                    }
                }
            }
            cursorX += 6
        }
        lock.unlock()
    }
}

/// Compact 5x7 pixel font for crisp retro Cyberdeck text rendering.
private enum BitmapFont5x7 {
    static let table: [Int: [UInt8]] = [
        32: [0x00,0x00,0x00,0x00,0x00,0x00,0x00], // space
        33: [0x04,0x04,0x04,0x04,0x04,0x00,0x04], // !
        34: [0x0A,0x0A,0x00,0x00,0x00,0x00,0x00], // "
        35: [0x0A,0x1F,0x0A,0x0A,0x1F,0x0A,0x00], // #
        36: [0x04,0x0F,0x14,0x0E,0x05,0x1E,0x04], // $
        37: [0x19,0x19,0x02,0x04,0x08,0x13,0x13], // %
        38: [0x0C,0x12,0x14,0x08,0x15,0x12,0x0D], // &
        39: [0x04,0x04,0x00,0x00,0x00,0x00,0x00], // '
        40: [0x02,0x04,0x08,0x08,0x08,0x04,0x02], // (
        41: [0x08,0x04,0x02,0x02,0x02,0x04,0x08], // )
        42: [0x00,0x0A,0x04,0x1F,0x04,0x0A,0x00], // *
        43: [0x00,0x04,0x04,0x1F,0x04,0x04,0x00], // +
        44: [0x00,0x00,0x00,0x00,0x00,0x04,0x08], // ,
        45: [0x00,0x00,0x00,0x1F,0x00,0x00,0x00], // -
        46: [0x00,0x00,0x00,0x00,0x00,0x0C,0x0C], // .
        47: [0x01,0x01,0x02,0x04,0x08,0x10,0x10], // /
        48: [0x0E,0x11,0x13,0x15,0x19,0x11,0x0E], // 0
        49: [0x04,0x0C,0x04,0x04,0x04,0x04,0x0E], // 1
        50: [0x0E,0x11,0x01,0x02,0x04,0x08,0x1F], // 2
        51: [0x1F,0x02,0x04,0x02,0x01,0x11,0x0E], // 3
        52: [0x02,0x06,0x0A,0x12,0x1F,0x02,0x02], // 4
        53: [0x1F,0x10,0x1E,0x01,0x01,0x11,0x0E], // 5
        54: [0x06,0x08,0x10,0x1E,0x11,0x11,0x0E], // 6
        55: [0x1F,0x01,0x02,0x04,0x08,0x08,0x08], // 7
        56: [0x0E,0x11,0x11,0x0E,0x11,0x11,0x0E], // 8
        57: [0x0E,0x11,0x11,0x0F,0x01,0x02,0x0C], // 9
        58: [0x00,0x0C,0x0C,0x00,0x0C,0x0C,0x00], // :
        59: [0x00,0x04,0x04,0x00,0x04,0x04,0x08], // ;
        60: [0x02,0x04,0x08,0x10,0x08,0x04,0x02], // <
        61: [0x00,0x00,0x1F,0x00,0x1F,0x00,0x00], // =
        62: [0x08,0x04,0x02,0x01,0x02,0x04,0x08], // >
        63: [0x0E,0x11,0x01,0x02,0x04,0x00,0x04], // ?
        64: [0x0E,0x11,0x17,0x15,0x17,0x10,0x0E], // @
        65: [0x0E,0x11,0x11,0x1F,0x11,0x11,0x11], // A
        66: [0x1E,0x11,0x11,0x1E,0x11,0x11,0x1E], // B
        67: [0x0E,0x11,0x10,0x10,0x10,0x11,0x0E], // C
        68: [0x1C,0x12,0x11,0x11,0x11,0x12,0x1C], // D
        69: [0x1F,0x10,0x10,0x1E,0x10,0x10,0x1F], // E
        70: [0x1F,0x10,0x10,0x1E,0x10,0x10,0x10], // F
        71: [0x0E,0x11,0x10,0x17,0x11,0x11,0x0F], // G
        72: [0x11,0x11,0x11,0x1F,0x11,0x11,0x11], // H
        73: [0x0E,0x04,0x04,0x04,0x04,0x04,0x0E], // I
        74: [0x07,0x02,0x02,0x02,0x02,0x12,0x0C], // J
        75: [0x11,0x12,0x14,0x18,0x14,0x12,0x11], // K
        76: [0x10,0x10,0x10,0x10,0x10,0x10,0x1F], // L
        77: [0x11,0x1B,0x15,0x15,0x11,0x11,0x11], // M
        78: [0x11,0x19,0x15,0x13,0x11,0x11,0x11], // N
        79: [0x0E,0x11,0x11,0x11,0x11,0x11,0x0E], // O
        80: [0x1E,0x11,0x11,0x1E,0x10,0x10,0x10], // P
        81: [0x0E,0x11,0x11,0x11,0x15,0x12,0x0D], // Q
        82: [0x1E,0x11,0x11,0x1E,0x14,0x12,0x11], // R
        83: [0x0F,0x10,0x10,0x0E,0x01,0x01,0x1E], // S
        84: [0x1F,0x04,0x04,0x04,0x04,0x04,0x04], // T
        85: [0x11,0x11,0x11,0x11,0x11,0x11,0x0E], // U
        86: [0x11,0x11,0x11,0x11,0x11,0x0A,0x04], // V
        87: [0x11,0x11,0x11,0x15,0x15,0x1B,0x11], // W
        88: [0x11,0x11,0x0A,0x04,0x0A,0x11,0x11], // X
        89: [0x11,0x11,0x0A,0x04,0x04,0x04,0x04], // Y
        90: [0x1F,0x01,0x02,0x04,0x08,0x10,0x1F], // Z
        91: [0x0E,0x08,0x08,0x08,0x08,0x08,0x0E], // [
        92: [0x10,0x10,0x08,0x04,0x02,0x01,0x01], // backslash
        93: [0x0E,0x02,0x02,0x02,0x02,0x02,0x0E], // ]
        94: [0x04,0x0A,0x11,0x00,0x00,0x00,0x00], // ^
        95: [0x00,0x00,0x00,0x00,0x00,0x00,0x1F]  // _
    ]

    static func glyph(for code: Int) -> [UInt8] {
        return table[code] ?? [0x0E,0x11,0x01,0x02,0x04,0x00,0x04]
    }
}
