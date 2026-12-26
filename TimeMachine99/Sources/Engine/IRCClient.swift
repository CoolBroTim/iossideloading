import Foundation
import Network

struct IRCMessage: Identifiable {
    let id = UUID()
    let timestamp: String
    let sender: String
    let text: String
    let isSystem: Bool
}

@MainActor
final class IRCClient: ObservableObject {
    @Published var messages: [IRCMessage] = []
    @Published var isConnected: Bool = false
    @Published var isOfflineSimMode: Bool = true
    @Published var statusText: String = "Connected to #1999-cafe (Simulated)"
    @Published var serverHost: String = "irc.libera.chat"
    @Published var serverPort: String = "6697"
    @Published var useTLS: Bool = true
    @Published var nickname: String = "RetroSurfer99"
    @Published var channel: String = "#1999-cafe"

    private var connection: NWConnection?
    private let netQueue = DispatchQueue(label: "com.timemachine99.irc")
    private var readBuffer = ""
    private var simTimer: Timer?

    private let botChatter: [(String, String)] = [
        ("Neo_99", "anyone else still trying to figure out how they did bullet time in The Matrix?"),
        ("SysOp_Dave", "Reminder: please keep DCC file transfers under 56k bandwidth caps."),
        ("GeocitiesKid", "just added a spinning skull GIF and a Hit Counter to my homepage!!"),
        ("DialupQueen", "brb mom needs to use the landline phone"),
        ("PentiumIII", "upgraded to 128MB of SDRAM today, Quake III Arena is buttery smooth"),
        ("Y2K_Watch", "194 days until January 1, 2000. Did you patch your BIOS yet?"),
        ("WinampFan", "np: Darude - Sandstorm (128kbps MP3) [2:14/3:45]"),
        ("MacHead99", "Bondi Blue iMac is honestly the coolest computer ever designed")
    ]

    init() {
        startOfflineSimulation()
    }

    func startOfflineSimulation() {
        disconnectLive()
        isOfflineSimMode = true
        isConnected = true
        channel = "#1999-cafe"
        statusText = "Connected to #1999-cafe (Local 1999 Room)"
        messages = [
            makeMsg(sender: "***", text: "Now talking in #1999-cafe (TimeMachine '99 Local IRC)", isSystem: true),
            makeMsg(sender: "***", text: "Topic is 'Welcome to 1999! Type /connect to join a real IRC server or chat with the room.'", isSystem: true),
            makeMsg(sender: "SysOp_Dave", text: "Welcome to #1999-cafe, \(nickname)! Grab a Surge soda.", isSystem: false),
            makeMsg(sender: "GeocitiesKid", text: "hey! check out http://www.spacejam.com/ in IE5!", isSystem: false)
        ]

        simTimer?.invalidate()
        simTimer = Timer.scheduledTimer(withTimeInterval: 14.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.isOfflineSimMode else { return }
                if let pick = self.botChatter.randomElement() {
                    self.append(sender: pick.0, text: pick.1, isSystem: false)
                }
            }
        }
    }

    func connectLive() {
        simTimer?.invalidate()
        simTimer = nil
        disconnectLive()

        isOfflineSimMode = false
        let portVal = UInt16(serverPort) ?? (useTLS ? 6697 : 6667)
        guard let port = NWEndpoint.Port(rawValue: portVal) else {
            append(sender: "***", text: "Invalid port number.", isSystem: true)
            return
        }

        statusText = "Connecting to \(serverHost):\(portVal)..."
        append(sender: "***", text: "Connecting to \(serverHost):\(portVal) (\(useTLS ? "TLS" : "TCP"))...", isSystem: true)

        let params: NWParameters = useTLS ? .tls : .tcp
        let conn = NWConnection(host: NWEndpoint.Host(serverHost), port: port, using: params)
        self.connection = conn

        conn.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                guard let self = self else { return }
                switch state {
                case .ready:
                    self.isConnected = true
                    self.statusText = "Connected to \(self.serverHost)"
                    self.append(sender: "***", text: "Socket open. Registering as \(self.nickname)...", isSystem: true)
                    self.sendRaw("NICK \(self.nickname)")
                    self.sendRaw("USER \(self.nickname) 0 * :TimeMachine 99 User")
                    if self.channel.hasPrefix("#") {
                        self.sendRaw("JOIN \(self.channel)")
                    }
                    self.receiveLoop(conn)
                case .failed(let err):
                    self.isConnected = false
                    self.statusText = "Disconnected"
                    self.append(sender: "***", text: "Connection failed: \(err.localizedDescription)", isSystem: true)
                case .cancelled:
                    self.isConnected = false
                default:
                    break
                }
            }
        }
        conn.start(queue: netQueue)
    }

    func disconnectLive() {
        if let conn = connection {
            sendRaw("QUIT :TimeMachine 99 signing off")
            conn.cancel()
        }
        connection = nil
        if !isOfflineSimMode {
            isConnected = false
            statusText = "Disconnected"
        }
    }

    func sendUserInput(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if trimmed.lowercased().hasPrefix("/join ") {
            let target = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            if !target.isEmpty {
                channel = target.hasPrefix("#") ? target : "#\(target)"
                if isOfflineSimMode {
                    append(sender: "***", text: "Joined \(channel) (local room)", isSystem: true)
                } else {
                    sendRaw("JOIN \(channel)")
                }
            }
            return
        }

        if trimmed.lowercased().hasPrefix("/nick ") {
            let newNick = String(trimmed.dropFirst(6)).trimmingCharacters(in: .whitespaces)
            if !newNick.isEmpty {
                nickname = newNick
                if !isOfflineSimMode {
                    sendRaw("NICK \(newNick)")
                }
                append(sender: "***", text: "Nickname changed to \(newNick)", isSystem: true)
            }
            return
        }

        append(sender: nickname, text: trimmed, isSystem: false)

        if isOfflineSimMode {
            let lower = trimmed.lowercased()
            let reply: (String, String)?
            if lower.contains("y2k") || lower.contains("2000") {
                reply = ("Y2K_Watch", "Don't worry, COBOL programmers are working overtime right now!")
            } else if lower.contains("hello") || lower.contains("hi") || lower.contains("hey") {
                reply = ("DialupQueen", "hey \(nickname)!! a/s/l? jk welcome to #1999-cafe :)")
            } else if lower.contains("iphone") || lower.contains("2026") || lower.contains("future") {
                reply = ("Neo_99", "wait what's an iPhone? like a Palm Pilot with a cell phone glued to it??")
            } else if lower.contains("music") || lower.contains("mp3") || lower.contains("napster") {
                reply = ("WinampFan", "Napster just took 42 minutes to download one Blink-182 MP3, totally worth it.")
            } else {
                reply = nil
            }
            if let r = reply {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in
                    self?.append(sender: r.0, text: r.1, isSystem: false)
                }
            }
        } else {
            sendRaw("PRIVMSG \(channel) :\(trimmed)")
        }
    }

    private func sendRaw(_ line: String) {
        guard let conn = connection, let data = "\(line)\r\n".data(using: .utf8) else { return }
        conn.send(content: data, completion: .contentProcessed { _ in })
    }

    private func receiveLoop(_ conn: NWConnection) {
        conn.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, isComplete, error in
            if let data = data, let chunk = String(data: data, encoding: .utf8) {
                Task { @MainActor in
                    self?.handleIncomingChunk(chunk)
                }
            }
            if !isComplete && error == nil {
                Task { @MainActor in
                    self?.receiveLoop(conn)
                }
            }
        }
    }

    private func handleIncomingChunk(_ chunk: String) {
        readBuffer += chunk
        let lines = readBuffer.components(separatedBy: "\r\n")
        readBuffer = lines.last ?? ""
        for line in lines.dropLast() where !line.isEmpty {
            parseIRCLine(line)
        }
    }

    private func parseIRCLine(_ line: String) {
        if line.hasPrefix("PING ") {
            let token = String(line.dropFirst(5))
            sendRaw("PONG \(token)")
            return
        }
        if let privRange = line.range(of: " PRIVMSG ") {
            let prefix = String(line[..<privRange.lowerBound])
            let sender = prefix.dropFirst().split(separator: "!").first.map(String.init) ?? "server"
            let rest = String(line[privRange.upperBound...])
            if let colon = rest.range(of: " :") {
                let text = String(rest[colon.upperBound...])
                append(sender: sender, text: text, isSystem: false)
                return
            }
        }
        append(sender: "SRV", text: line, isSystem: true)
    }

    private func append(sender: String, text: String, isSystem: Bool) {
        messages.append(makeMsg(sender: sender, text: text, isSystem: isSystem))
        if messages.count > 200 {
            messages.removeFirst(messages.count - 200)
        }
    }

    private func makeMsg(sender: String, text: String, isSystem: Bool) -> IRCMessage {
        let df = DateFormatter()
        df.dateFormat = "HH:mm"
        return IRCMessage(timestamp: df.string(from: Date()), sender: sender, text: text, isSystem: isSystem)
    }
}
