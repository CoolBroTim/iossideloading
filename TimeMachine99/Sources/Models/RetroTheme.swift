import SwiftUI

enum RetroOS: String, CaseIterable, Identifiable, Codable {
    case win98 = "win98"
    case macOS9 = "macOS9"
    case iPhoneOS1 = "iPhoneOS1"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .win98: return "Windows 98"
        case .macOS9: return "Mac OS 9"
        case .iPhoneOS1: return "iPhone OS 1"
        }
    }

    var shortName: String {
        switch self {
        case .win98: return "Win98"
        case .macOS9: return "MacOS 9"
        case .iPhoneOS1: return "iOS 1"
        }
    }

    var defaultEraYear: Int {
        switch self {
        case .win98: return 1999
        case .macOS9: return 2000
        case .iPhoneOS1: return 2007
        }
    }

    var browserTitle: String {
        switch self {
        case .win98: return "Microsoft Internet Explorer 5"
        case .macOS9: return "Netscape Communicator 4.7"
        case .iPhoneOS1: return "Safari"
        }
    }

    var notepadTitle: String {
        switch self {
        case .win98: return "Notepad"
        case .macOS9: return "SimpleText"
        case .iPhoneOS1: return "Notes"
        }
    }

    var ircTitle: String {
        switch self {
        case .win98: return "mIRC 5.61"
        case .macOS9: return "Ircle 3.0"
        case .iPhoneOS1: return "RetroChat"
        }
    }

    var desktopColor: Color {
        switch self {
        case .win98: return Color(red: 0.0, green: 0.502, blue: 0.502)
        case .macOS9: return Color(red: 0.39, green: 0.44, blue: 0.62)
        case .iPhoneOS1: return Color.black
        }
    }

    var windowSurface: Color {
        switch self {
        case .win98: return Color(red: 0.753, green: 0.753, blue: 0.753)
        case .macOS9: return Color(red: 0.867, green: 0.867, blue: 0.867)
        case .iPhoneOS1: return Color(red: 0.92, green: 0.93, blue: 0.95)
        }
    }

    var activeTitleStart: Color {
        switch self {
        case .win98: return Color(red: 0.0, green: 0.0, blue: 0.502)
        case .macOS9: return Color(red: 0.80, green: 0.80, blue: 0.80)
        case .iPhoneOS1: return Color(red: 0.43, green: 0.53, blue: 0.67)
        }
    }

    var activeTitleEnd: Color {
        switch self {
        case .win98: return Color(red: 0.063, green: 0.518, blue: 0.816)
        case .macOS9: return Color(red: 0.72, green: 0.72, blue: 0.72)
        case .iPhoneOS1: return Color(red: 0.25, green: 0.36, blue: 0.51)
        }
    }
}

// MARK: - Classic Win98 / Platinum Bevel View Modifiers

struct RetroBevelModifier: ViewModifier {
    var sunken: Bool = false
    var surface: Color = Color(red: 0.753, green: 0.753, blue: 0.753)

    func body(content: Content) -> some View {
        content
            .background(surface)
            .overlay(
                GeometryReader { geo in
                    let w = geo.size.width
                    let h = geo.size.height
                    let topLeft: Color = sunken ? Color(white: 0.35) : Color.white
                    let topLeftInner: Color = sunken ? Color.black : Color(white: 0.88)
                    let bottomRight: Color = sunken ? Color.white : Color.black
                    let bottomRightInner: Color = sunken ? Color(white: 0.85) : Color(white: 0.45)

                    Path { p in
                        p.move(to: CGPoint(x: 0, y: h))
                        p.addLine(to: CGPoint(x: 0, y: 0))
                        p.addLine(to: CGPoint(x: w, y: 0))
                    }
                    .stroke(topLeft, lineWidth: 1.5)

                    Path { p in
                        p.move(to: CGPoint(x: 1.5, y: h - 1.5))
                        p.addLine(to: CGPoint(x: 1.5, y: 1.5))
                        p.addLine(to: CGPoint(x: w - 1.5, y: 1.5))
                    }
                    .stroke(topLeftInner, lineWidth: 1)

                    Path { p in
                        p.move(to: CGPoint(x: w, y: 0))
                        p.addLine(to: CGPoint(x: w, y: h))
                        p.addLine(to: CGPoint(x: 0, y: h))
                    }
                    .stroke(bottomRight, lineWidth: 1.5)

                    Path { p in
                        p.move(to: CGPoint(x: w - 1.5, y: 1.5))
                        p.addLine(to: CGPoint(x: w - 1.5, y: h - 1.5))
                        p.addLine(to: CGPoint(x: 1.5, y: h - 1.5))
                    }
                    .stroke(bottomRightInner, lineWidth: 1)
                }
            )
    }
}

extension View {
    func retroBevel(sunken: Bool = false, surface: Color = Color(red: 0.753, green: 0.753, blue: 0.753)) -> some View {
        modifier(RetroBevelModifier(sunken: sunken, surface: surface))
    }
}

struct RetroButtonStyle: ButtonStyle {
    var surface: Color = Color(red: 0.753, green: 0.753, blue: 0.753)

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .regular, design: .default))
            .foregroundColor(.black)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .offset(x: configuration.isPressed ? 1 : 0, y: configuration.isPressed ? 1 : 0)
            .retroBevel(sunken: configuration.isPressed, surface: surface)
    }
}
