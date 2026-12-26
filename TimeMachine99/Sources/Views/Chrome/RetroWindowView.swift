import SwiftUI

struct RetroWindowView<Content: View>: View {
    let os: RetroOS
    let state: RetroWindowState
    let isFocused: Bool
    let containerSize: CGSize
    let onFocus: () -> Void
    let onClose: () -> Void
    let onMinimize: () -> Void
    let onMaximize: () -> Void
    let onShade: () -> Void
    let onMove: (CGSize) -> Void
    @ViewBuilder let content: () -> Content

    @State private var dragTranslation: CGSize = .zero

    private var windowWidth: CGFloat {
        if state.isMaximized {
            return max(260, containerSize.width - 6)
        }
        return min(max(300, containerSize.width - 28), 540)
    }

    private var windowHeight: CGFloat {
        if state.isShaded { return 30 }
        if state.isMaximized {
            return max(260, containerSize.height - 6)
        }
        return min(max(340, containerSize.height - 64), 600)
    }

    var body: some View {
        VStack(spacing: 0) {
            titleBar
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            if !state.isMaximized {
                                dragTranslation = value.translation
                            }
                        }
                        .onEnded { value in
                            if !state.isMaximized {
                                onMove(value.translation)
                            }
                            dragTranslation = .zero
                        }
                )
                .onTapGesture(count: 2) {
                    if os == .macOS9 {
                        onShade()
                    } else {
                        onMaximize()
                    }
                }

            if !state.isShaded {
                content()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.white)
                    .padding(os == .win98 ? 3 : 2)
                    .background(os.windowSurface)
            }
        }
        .frame(width: windowWidth, height: windowHeight)
        .retroBevel(sunken: false, surface: os.windowSurface)
        .shadow(color: Color.black.opacity(state.isMaximized ? 0.0 : 0.35), radius: 6, x: 3, y: 4)
        .offset(
            x: state.isMaximized ? 0 : state.offset.width + dragTranslation.width,
            y: state.isMaximized ? 0 : state.offset.height + dragTranslation.height
        )
        .zIndex(state.zIndex)
        .simultaneousGesture(
            TapGesture().onEnded {
                onFocus()
            }
        )
    }

    @ViewBuilder
    private var titleBar: some View {
        if os == .macOS9 {
            macOS9TitleBar
        } else {
            win98TitleBar
        }
    }

    private var win98TitleBar: some View {
        HStack(spacing: 4) {
            Image(systemName: state.id.systemSymbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
            Text(state.id.title(for: os))
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer(minLength: 4)
            win98ControlButton(symbol: "minus", action: onMinimize)
            win98ControlButton(symbol: state.isMaximized ? "square.on.square" : "square", action: onMaximize)
            win98ControlButton(symbol: "xmark", action: onClose)
        }
        .padding(.horizontal, 5)
        .frame(height: 26)
        .background(
            LinearGradient(
                gradient: Gradient(colors: isFocused
                    ? [os.activeTitleStart, os.activeTitleEnd]
                    : [Color(white: 0.50), Color(white: 0.65)]),
                startPoint: .leading,
                endPoint: .trailing
            )
        )
        .padding([.top, .horizontal], 3)
    }

    private func win98ControlButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9, weight: .heavy))
                .foregroundColor(.black)
                .frame(width: 18, height: 17)
                .retroBevel(sunken: false, surface: Color(red: 0.753, green: 0.753, blue: 0.753))
        }
        .buttonStyle(.plain)
    }

    private var macOS9TitleBar: some View {
        HStack(spacing: 6) {
            // Classic Platinum close box on the left
            Button(action: onClose) {
                Rectangle()
                    .fill(Color(white: 0.85))
                    .frame(width: 14, height: 14)
                    .overlay(Rectangle().stroke(Color(white: 0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)

            platinumStripes

            Text(state.id.title(for: os))
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(isFocused ? .black : Color(white: 0.45))
                .lineLimit(1)
                .padding(.horizontal, 4)

            platinumStripes

            // Zoom box
            Button(action: onMaximize) {
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Color(white: 0.85)).frame(width: 14, height: 14)
                    Rectangle().stroke(Color(white: 0.25), lineWidth: 1).frame(width: 8, height: 8)
                }
                .overlay(Rectangle().stroke(Color(white: 0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)

            // WindowShade collapse box
            Button(action: onShade) {
                ZStack {
                    Rectangle().fill(Color(white: 0.85)).frame(width: 14, height: 14)
                    Rectangle().fill(Color(white: 0.25)).frame(width: 10, height: 2)
                }
                .overlay(Rectangle().stroke(Color(white: 0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 6)
        .frame(height: 24)
        .background(Color(white: 0.84))
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Color(white: 0.45)),
            alignment: .bottom
        )
    }

    private var platinumStripes: some View {
        VStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { _ in
                Rectangle()
                    .fill(isFocused ? Color(white: 0.48) : Color(white: 0.72))
                    .frame(height: 1)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
