import SwiftUI

struct RetroCalculatorView: View {
    @EnvironmentObject var store: TimeMachineStore
    @State private var display = "0"
    @State private var storedValue: Double? = nil
    @State private var pendingOp: String? = nil
    @State private var shouldResetDisplay = false

    private let rows: [[String]] = [
        ["C", "±", "%", "÷"],
        ["7", "8", "9", "×"],
        ["4", "5", "6", "−"],
        ["1", "2", "3", "+"],
        ["0", ".", "="]
    ]

    var body: some View {
        let isIOS1 = store.currentOS == .iPhoneOS1
        VStack(spacing: 8) {
            // LCD Display
            HStack {
                Spacer()
                Text(display)
                    .font(.system(size: isIOS1 ? 38 : 28, weight: .bold, design: .monospaced))
                    .foregroundColor(isIOS1 ? Color(red: 0.10, green: 0.16, blue: 0.10) : .black)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, isIOS1 ? 18 : 10)
            .background(isIOS1 ? Color(red: 0.82, green: 0.88, blue: 0.74) : Color.white)
            .retroBevel(sunken: true, surface: isIOS1 ? Color(red: 0.82, green: 0.88, blue: 0.74) : Color.white)

            // Keypad
            VStack(spacing: 6) {
                ForEach(rows, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(row, id: \.self) { key in
                            Button(action: { press(key) }) {
                                Text(key)
                                    .font(.system(size: isIOS1 ? 22 : 17, weight: .bold, design: isIOS1 ? .rounded : .default))
                                    .foregroundColor(buttonTextColor(key, isIOS1: isIOS1))
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(buttonFill(key, isIOS1: isIOS1))
                                    .cornerRadius(isIOS1 ? 8 : 0)
                                    .overlay(
                                        Group {
                                            if isIOS1 {
                                                RoundedRectangle(cornerRadius: 8)
                                                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
                                            }
                                        }
                                    )
                            }
                            .buttonStyle(.plain)
                            .modifier(ConditionalBevel(enabled: !isIOS1))
                            .frame(maxWidth: key == "0" ? .infinity : nil)
                            .layoutPriority(key == "0" ? 2 : 1)
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .padding(10)
        .background(isIOS1 ? Color(white: 0.14) : store.currentOS.windowSurface)
    }

    private func buttonFill(_ key: String, isIOS1: Bool) -> Color {
        if !isIOS1 {
            return store.currentOS.windowSurface
        }
        if ["÷", "×", "−", "+", "="].contains(key) {
            return Color(red: 0.85, green: 0.45, blue: 0.10)
        }
        if ["C", "±", "%"].contains(key) {
            return Color(white: 0.35)
        }
        return Color(white: 0.24)
    }

    private func buttonTextColor(_ key: String, isIOS1: Bool) -> Color {
        if isIOS1 { return .white }
        if ["÷", "×", "−", "+", "="].contains(key) { return .red }
        if key == "C" { return Color(red: 0.6, green: 0, blue: 0) }
        return .blue
    }

    private func press(_ key: String) {
        if store.uiSoundsEnabled {
            DialUpModemSynth.shared.playClick(for: store.currentOS)
        }
        switch key {
        case "C":
            display = "0"
            storedValue = nil
            pendingOp = nil
            shouldResetDisplay = false
        case "±":
            if let v = Double(display), v != 0 {
                display = formatNumber(-v)
            }
        case "%":
            if let v = Double(display) {
                display = formatNumber(v / 100.0)
            }
        case "÷", "×", "−", "+":
            storedValue = Double(display)
            pendingOp = key
            shouldResetDisplay = true
        case "=":
            guard let op = pendingOp, let lhs = storedValue, let rhs = Double(display) else { return }
            let result: Double
            switch op {
            case "+": result = lhs + rhs
            case "−": result = lhs - rhs
            case "×": result = lhs * rhs
            case "÷": result = rhs == 0 ? 0 : lhs / rhs
            default: result = rhs
            }
            display = formatNumber(result)
            storedValue = nil
            pendingOp = nil
            shouldResetDisplay = true
        case ".":
            if shouldResetDisplay {
                display = "0."
                shouldResetDisplay = false
            } else if !display.contains(".") {
                display += "."
            }
        default:
            if shouldResetDisplay || display == "0" {
                display = key
                shouldResetDisplay = false
            } else if display.count < 14 {
                display += key
            }
        }
    }

    private func formatNumber(_ value: Double) -> String {
        if value.isNaN || value.isInfinite { return "Error" }
        if value.truncatingRemainder(dividingBy: 1) == 0 && abs(value) < 1e12 {
            return String(Int64(value))
        }
        return String(format: "%.6g", value)
    }
}

private struct ConditionalBevel: ViewModifier {
    let enabled: Bool
    func body(content: Content) -> some View {
        if enabled {
            content.retroBevel(sunken: false)
        } else {
            content
        }
    }
}
