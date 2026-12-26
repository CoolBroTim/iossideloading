import SwiftUI

struct MineCell {
    var hasMine = false
    var isRevealed = false
    var isFlagged = false
    var adjacentMines = 0
}

enum MineDifficulty: String, CaseIterable, Identifiable {
    case beginner = "9x9"
    case intermediate = "12x12"

    var id: String { rawValue }
    var rows: Int { self == .beginner ? 9 : 12 }
    var cols: Int { self == .beginner ? 9 : 12 }
    var mineCount: Int { self == .beginner ? 10 : 22 }
}

struct MinesweeperView: View {
    @State private var difficulty: MineDifficulty = .beginner
    @State private var grid: [[MineCell]] = []
    @State private var gameOver = false
    @State private var won = false
    @State private var flagMode = false
    @State private var secondsElapsed = 0
    @State private var isStarted = false
    private let gameClock = Timer.publish(every: 1.0, on: .main, in: .common).autoconnect()

    private var flagsPlaced: Int {
        grid.flatMap { $0 }.filter { $0.isFlagged }.count
    }

    var body: some View {
        VStack(spacing: 8) {
            // Difficulty & Flag toggle bar
            HStack(spacing: 6) {
                ForEach(MineDifficulty.allCases) { diff in
                    Button(diff.rawValue) {
                        difficulty = diff
                        resetGame()
                    }
                    .buttonStyle(RetroButtonStyle(surface: difficulty == diff ? Color(white: 0.85) : Color(red: 0.753, green: 0.753, blue: 0.753)))
                }
                Spacer()
                Button(action: { flagMode.toggle() }) {
                    Label(flagMode ? "Flag: ON" : "Dig", systemImage: flagMode ? "flag.fill" : "hammer.fill")
                        .font(.system(size: 11, weight: .bold))
                }
                .buttonStyle(RetroButtonStyle(surface: flagMode ? Color.yellow.opacity(0.8) : Color(red: 0.753, green: 0.753, blue: 0.753)))
            }

            // Classic LCD Header
            HStack {
                ledCounter(max(0, difficulty.mineCount - flagsPlaced))
                Spacer()
                Button(action: resetGame) {
                    Text(gameOver ? "😵" : (won ? "😎" : "🙂"))
                        .font(.system(size: 20))
                        .frame(width: 34, height: 34)
                        .retroBevel(sunken: false)
                }
                .buttonStyle(.plain)
                Spacer()
                ledCounter(min(999, secondsElapsed))
            }
            .padding(6)
            .retroBevel(sunken: true)

            // Minefield Grid
            GeometryReader { geo in
                let cols = difficulty.cols
                let rows = difficulty.rows
                let cellSize = max(18, min((geo.size.width - 8) / CGFloat(cols), (geo.size.height - 8) / CGFloat(rows)))
                VStack(spacing: 1) {
                    ForEach(0..<rows, id: \.self) { r in
                        HStack(spacing: 1) {
                            ForEach(0..<cols, id: \.self) { c in
                                cellView(row: r, col: c, size: cellSize)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .retroBevel(sunken: true)
            }

            if gameOver || won {
                Text(won ? "You cleared the minefield in \(secondsElapsed)s!" : "BOOM! Tap the smiley to play again.")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(won ? .green : .red)
            }
        }
        .padding(8)
        .background(Color(red: 0.753, green: 0.753, blue: 0.753))
        .onAppear {
            if grid.isEmpty { resetGame() }
        }
        .onReceive(gameClock) { _ in
            if isStarted && !gameOver && !won {
                secondsElapsed += 1
            }
        }
    }

    private func ledCounter(_ value: Int) -> some View {
        Text(String(format: "%03d", value))
            .font(.system(size: 20, weight: .bold, design: .monospaced))
            .foregroundColor(.red)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.black)
            .retroBevel(sunken: true, surface: .black)
    }

    @ViewBuilder
    private func cellView(row: Int, col: Int, size: CGFloat) -> some View {
        if row < grid.count && col < grid[row].count {
            let cell = grid[row][col]
            Button(action: { handleTap(row: row, col: col) }) {
                ZStack {
                    if cell.isRevealed {
                        Rectangle()
                            .fill(cell.hasMine ? Color.red : Color(white: 0.78))
                            .overlay(Rectangle().stroke(Color(white: 0.55), lineWidth: 0.5))
                        if cell.hasMine {
                            Text("💣").font(.system(size: size * 0.58))
                        } else if cell.adjacentMines > 0 {
                            Text("\(cell.adjacentMines)")
                                .font(.system(size: size * 0.58, weight: .heavy, design: .monospaced))
                                .foregroundColor(numberColor(cell.adjacentMines))
                        }
                    } else {
                        Rectangle()
                            .fill(Color(red: 0.753, green: 0.753, blue: 0.753))
                            .retroBevel(sunken: false)
                        if cell.isFlagged {
                            Text("🚩").font(.system(size: size * 0.55))
                        }
                    }
                }
                .frame(width: size, height: size)
            }
            .buttonStyle(.plain)
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.35).onEnded { _ in
                    toggleFlag(row: row, col: col)
                }
            )
        }
    }

    private func numberColor(_ n: Int) -> Color {
        switch n {
        case 1: return .blue
        case 2: return Color(red: 0, green: 0.5, blue: 0)
        case 3: return .red
        case 4: return Color(red: 0, green: 0, blue: 0.5)
        case 5: return Color(red: 0.5, green: 0, blue: 0)
        case 6: return Color(red: 0, green: 0.5, blue: 0.5)
        default: return .black
        }
    }

    private func resetGame() {
        gameOver = false
        won = false
        isStarted = false
        secondsElapsed = 0
        grid = Array(repeating: Array(repeating: MineCell(), count: difficulty.cols), count: difficulty.rows)
    }

    private func placeMines(excludingRow safeR: Int, col safeC: Int) {
        var candidates: [(Int, Int)] = []
        for r in 0..<difficulty.rows {
            for c in 0..<difficulty.cols {
                if abs(r - safeR) <= 1 && abs(c - safeC) <= 1 { continue }
                candidates.append((r, c))
            }
        }
        candidates.shuffle()
        for pos in candidates.prefix(difficulty.mineCount) {
            grid[pos.0][pos.1].hasMine = true
        }
        for r in 0..<difficulty.rows {
            for c in 0..<difficulty.cols {
                var count = 0
                for dr in -1...1 {
                    for dc in -1...1 where !(dr == 0 && dc == 0) {
                        let nr = r + dr, nc = c + dc
                        if nr >= 0 && nr < difficulty.rows && nc >= 0 && nc < difficulty.cols && grid[nr][nc].hasMine {
                            count += 1
                        }
                    }
                }
                grid[r][c].adjacentMines = count
            }
        }
    }

    private func handleTap(row: Int, col: Int) {
        guard !gameOver && !won else { return }
        if flagMode {
            toggleFlag(row: row, col: col)
            return
        }
        guard !grid[row][col].isFlagged && !grid[row][col].isRevealed else { return }

        if !isStarted {
            isStarted = true
            placeMines(excludingRow: row, col: col)
        }

        if grid[row][col].hasMine {
            revealAllMines()
            gameOver = true
            return
        }

        floodReveal(row: row, col: col)
        checkWin()
    }

    private func toggleFlag(row: Int, col: Int) {
        guard !gameOver && !won && !grid[row][col].isRevealed else { return }
        grid[row][col].isFlagged.toggle()
    }

    private func floodReveal(row: Int, col: Int) {
        var queue = [(row, col)]
        while !queue.isEmpty {
            let (r, c) = queue.removeFirst()
            guard r >= 0 && r < difficulty.rows && c >= 0 && c < difficulty.cols else { continue }
            if grid[r][c].isRevealed || grid[r][c].isFlagged || grid[r][c].hasMine { continue }
            grid[r][c].isRevealed = true
            if grid[r][c].adjacentMines == 0 {
                for dr in -1...1 {
                    for dc in -1...1 where !(dr == 0 && dc == 0) {
                        queue.append((r + dr, c + dc))
                    }
                }
            }
        }
    }

    private func revealAllMines() {
        for r in 0..<difficulty.rows {
            for c in 0..<difficulty.cols where grid[r][c].hasMine {
                grid[r][c].isRevealed = true
            }
        }
    }

    private func checkWin() {
        let remainingSafe = grid.flatMap { $0 }.filter { !$0.hasMine && !$0.isRevealed }.count
        if remainingSafe == 0 {
            won = true
        }
    }
}
