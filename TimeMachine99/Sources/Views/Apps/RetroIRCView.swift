import SwiftUI

struct RetroIRCView: View {
    @EnvironmentObject var store: TimeMachineStore
    @StateObject private var irc = IRCClient()
    @State private var draftMessage = ""
    @State private var showServerSheet = false

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack(spacing: 6) {
                Circle()
                    .fill(irc.isConnected ? Color.green : Color.red)
                    .frame(width: 8, height: 8)
                Text(irc.channel)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.black)
                Spacer()
                Button(irc.isOfflineSimMode ? "1999 Room" : "Live IRC") {
                    showServerSheet.toggle()
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            }
            .padding(5)
            .background(store.currentOS.windowSurface)

            if showServerSheet {
                serverConfigPanel
            }

            // Chat log
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(irc.messages) { msg in
                            HStack(alignment: .top, spacing: 4) {
                                Text("[\(msg.timestamp)]")
                                    .foregroundColor(.gray)
                                if msg.isSystem {
                                    Text("\(msg.sender) \(msg.text)")
                                        .foregroundColor(Color(red: 0.0, green: 0.45, blue: 0.0))
                                } else {
                                    Text("<\(msg.sender)>")
                                        .fontWeight(.bold)
                                        .foregroundColor(msg.sender == irc.nickname ? .blue : Color(red: 0.55, green: 0.0, blue: 0.35))
                                    Text(msg.text)
                                        .foregroundColor(.black)
                                }
                            }
                            .font(.system(size: 12, design: .monospaced))
                            .id(msg.id)
                        }
                    }
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .background(Color.white)
                .retroBevel(sunken: true, surface: .white)
                .onChange(of: irc.messages.count) { _ in
                    if let last = irc.messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }

            // Input bar
            HStack(spacing: 4) {
                TextField("Message or /join #channel", text: $draftMessage)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.black)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5)
                    .background(Color.white)
                    .retroBevel(sunken: true, surface: .white)
                    .onSubmit(sendCurrent)

                Button("Send", action: sendCurrent)
                    .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            }
            .padding(5)
            .background(store.currentOS.windowSurface)
        }
    }

    private var serverConfigPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                TextField("Server", text: $irc.serverHost)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .font(.system(size: 11, design: .monospaced))
                    .padding(4)
                    .background(Color.white)
                TextField("Port", text: $irc.serverPort)
                    .keyboardType(.numberPad)
                    .font(.system(size: 11, design: .monospaced))
                    .frame(width: 55)
                    .padding(4)
                    .background(Color.white)
            }
            HStack(spacing: 6) {
                TextField("Nick", text: $irc.nickname)
                    .textInputAutocapitalization(.never)
                    .font(.system(size: 11, design: .monospaced))
                    .padding(4)
                    .background(Color.white)
                TextField("#Channel", text: $irc.channel)
                    .textInputAutocapitalization(.never)
                    .font(.system(size: 11, design: .monospaced))
                    .padding(4)
                    .background(Color.white)
                Toggle("TLS", isOn: $irc.useTLS)
                    .labelsHidden()
                Text("TLS")
                    .font(.system(size: 11))
                    .foregroundColor(.black)
            }
            HStack(spacing: 6) {
                Button("Connect Live") {
                    irc.connectLive()
                    showServerSheet = false
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

                Button("Local #1999-cafe") {
                    irc.startOfflineSimulation()
                    showServerSheet = false
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            }
        }
        .padding(8)
        .background(Color(white: 0.85))
    }

    private func sendCurrent() {
        irc.sendUserInput(draftMessage)
        draftMessage = ""
    }
}
