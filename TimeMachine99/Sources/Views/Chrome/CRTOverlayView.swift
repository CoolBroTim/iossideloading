import SwiftUI

/// Subtle non-interactive CRT scanline + phosphor vignette overlay.
struct CRTOverlayView: View {
    var intensity: Double = 0.14

    var body: some View {
        ZStack {
            Canvas { context, size in
                let step: CGFloat = 3.0
                var y: CGFloat = 0
                let lineColor = Color.black.opacity(intensity)
                while y < size.height {
                    context.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1.0)), with: .color(lineColor))
                    y += step
                }
            }
            RadialGradient(
                gradient: Gradient(colors: [
                    Color.clear,
                    Color.clear,
                    Color.black.opacity(0.22)
                ]),
                center: .center,
                startRadius: 120,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}
