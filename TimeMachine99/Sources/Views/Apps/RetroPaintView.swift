import SwiftUI

enum PaintTool: String, CaseIterable, Identifiable {
    case pencil = "Pencil"
    case brush = "Brush"
    case line = "Line"
    case rect = "Rect"
    case circle = "Oval"
    case eraser = "Eraser"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .pencil: return "pencil"
        case .brush: return "paintbrush.fill"
        case .line: return "line.diagonal"
        case .rect: return "rectangle"
        case .circle: return "circle"
        case .eraser: return "eraser.fill"
        }
    }
}

struct PaintStroke: Identifiable {
    let id = UUID()
    let tool: PaintTool
    let color: Color
    let lineWidth: CGFloat
    var points: [CGPoint]
}

struct RetroPaintView: View {
    @State private var selectedTool: PaintTool = .pencil
    @State private var selectedColor: Color = .black
    @State private var lineWidth: CGFloat = 3
    @State private var strokes: [PaintStroke] = []
    @State private var activeStroke: PaintStroke?
    @State private var savedBanner: String?

    private let palette: [Color] = [
        .black, Color(white: 0.5), Color(red: 0.5, green: 0, blue: 0), Color(red: 0.5, green: 0.5, blue: 0),
        Color(red: 0, green: 0.5, blue: 0), Color(red: 0, green: 0.5, blue: 0.5), Color(red: 0, green: 0, blue: 0.5), Color(red: 0.5, green: 0, blue: 0.5),
        .white, Color(white: 0.75), .red, .yellow,
        .green, .cyan, .blue, Color(red: 1, green: 0, blue: 1)
    ]

    var body: some View {
        VStack(spacing: 4) {
            // Tool Strip
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(PaintTool.allCases) { tool in
                        Button(action: { selectedTool = tool }) {
                            Image(systemName: tool.symbol)
                                .frame(width: 20, height: 18)
                        }
                        .buttonStyle(RetroButtonStyle(surface: selectedTool == tool ? Color(white: 0.90) : Color(red: 0.753, green: 0.753, blue: 0.753)))
                    }

                    Divider().frame(height: 20)

                    Button("Undo") {
                        if !strokes.isEmpty { strokes.removeLast() }
                    }
                    .buttonStyle(RetroButtonStyle())

                    Button("Clear") {
                        strokes.removeAll()
                    }
                    .buttonStyle(RetroButtonStyle())

                    Button("Save") {
                        saveDrawingToDocuments()
                    }
                    .buttonStyle(RetroButtonStyle())
                }
                .padding(.horizontal, 4)
            }
            .padding(.top, 4)

            // Drawing Canvas
            GeometryReader { geo in
                Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                    for stroke in strokes {
                        draw(stroke: stroke, in: &context)
                    }
                    if let active = activeStroke {
                        draw(stroke: active, in: &context)
                    }
                }
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let color = selectedTool == .eraser ? Color.white : selectedColor
                            let width: CGFloat = selectedTool == .brush ? max(8, lineWidth * 2.5) : (selectedTool == .eraser ? 16 : lineWidth)
                            if activeStroke == nil {
                                activeStroke = PaintStroke(tool: selectedTool, color: color, lineWidth: width, points: [value.startLocation])
                            }
                            if selectedTool == .line || selectedTool == .rect || selectedTool == .circle {
                                activeStroke?.points = [value.startLocation, value.location]
                            } else {
                                activeStroke?.points.append(value.location)
                            }
                        }
                        .onEnded { _ in
                            if let finished = activeStroke {
                                strokes.append(finished)
                            }
                            activeStroke = nil
                        }
                )
                .retroBevel(sunken: true, surface: .white)
            }
            .padding(.horizontal, 4)

            // Classic 16-Color Palette Bar
            HStack(spacing: 6) {
                Rectangle()
                    .fill(selectedColor)
                    .frame(width: 26, height: 26)
                    .retroBevel(sunken: true, surface: selectedColor)

                LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 2), count: 8), spacing: 2) {
                    ForEach(0..<palette.count, id: \.self) { idx in
                        Button(action: {
                            selectedColor = palette[idx]
                            if selectedTool == .eraser { selectedTool = .pencil }
                        }) {
                            Rectangle()
                                .fill(palette[idx])
                                .frame(width: 20, height: 14)
                                .overlay(Rectangle().stroke(Color.black.opacity(0.6), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }

                Spacer()

                if let banner = savedBanner {
                    Text(banner)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(.blue)
                }
            }
            .padding(6)
            .background(Color(red: 0.753, green: 0.753, blue: 0.753))
        }
        .background(Color(red: 0.753, green: 0.753, blue: 0.753))
    }

    private func draw(stroke: PaintStroke, in context: inout GraphicsContext) {
        guard let first = stroke.points.first else { return }
        let style = StrokeStyle(lineWidth: stroke.lineWidth, lineCap: .round, lineJoin: .round)

        switch stroke.tool {
        case .pencil, .brush, .eraser:
            var path = Path()
            path.move(to: first)
            for pt in stroke.points.dropFirst() {
                path.addLine(to: pt)
            }
            context.stroke(path, with: .color(stroke.color), style: style)
        case .line:
            guard let last = stroke.points.last else { return }
            var path = Path()
            path.move(to: first)
            path.addLine(to: last)
            context.stroke(path, with: .color(stroke.color), style: style)
        case .rect:
            guard let last = stroke.points.last else { return }
            let rect = CGRect(
                x: min(first.x, last.x),
                y: min(first.y, last.y),
                width: abs(last.x - first.x),
                height: abs(last.y - first.y)
            )
            context.stroke(Path(rect), with: .color(stroke.color), style: style)
        case .circle:
            guard let last = stroke.points.last else { return }
            let rect = CGRect(
                x: min(first.x, last.x),
                y: min(first.y, last.y),
                width: abs(last.x - first.x),
                height: abs(last.y - first.y)
            )
            context.stroke(Path(ellipseIn: rect), with: .color(stroke.color), style: style)
        }
    }

    private func saveDrawingToDocuments() {
        let renderer = ImageRenderer(content:
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.white))
                for stroke in strokes {
                    draw(stroke: stroke, in: &context)
                }
            }
            .frame(width: 640, height: 480)
        )
        renderer.scale = 1.0
        if let uiImage = renderer.uiImage, let png = uiImage.pngData(),
           let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let filename = "paint_\(Int(Date().timeIntervalSince1970)).png"
            let url = docs.appendingPathComponent(filename)
            try? png.write(to: url)
            savedBanner = "Saved \(filename)"
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                savedBanner = nil
            }
        }
    }
}
