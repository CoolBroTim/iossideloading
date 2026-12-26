import Darwin
import Foundation
import Network

/// Embedded lightweight Wi-Fi Web IDE HTTP server (port 8080) using Network.framework.
/// Lets you edit and upload Lua/JS applets straight into LiveContainer from any PC/Mac browser.
@MainActor
final class LocalWebUploader: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var serverURLText: String = "Stopped"

    private var listener: NWListener?
    nonisolated private static let netQueue = DispatchQueue(label: "com.cyberdeckos.webide")
    private weak var storage: AppletStorage?

    func attachStorage(_ storage: AppletStorage) {
        self.storage = storage
    }

    func toggle() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    func start() {
        stop()
        do {
            let port = NWEndpoint.Port(rawValue: 8080)!
            let listener = try NWListener(using: .tcp, on: port)
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    guard let self = self else { return }
                    switch state {
                    case .ready:
                        self.isRunning = true
                        let ip = Self.localWiFiIPAddress() ?? "localhost"
                        self.serverURLText = "http://\(ip):8080/"
                    case .failed(let err):
                        self.isRunning = false
                        self.serverURLText = "Error: \(err.localizedDescription)"
                    case .cancelled:
                        self.isRunning = false
                        self.serverURLText = "Stopped"
                    default:
                        break
                    }
                }
            }
            listener.newConnectionHandler = { [weak self] conn in
                self?.handleConnection(conn)
            }
            listener.start(queue: Self.netQueue)
            self.listener = listener
        } catch {
            isRunning = false
            serverURLText = "Failed: \(error.localizedDescription)"
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
        serverURLText = "Stopped"
    }

    nonisolated private func handleConnection(_ conn: NWConnection) {
        conn.start(queue: Self.netQueue)
        conn.receive(minimumIncompleteLength: 1, maximumLength: 262_144) { [weak self] data, _, _, _ in
            guard let self = self, let data = data, let request = String(data: data, encoding: .utf8) else {
                conn.cancel()
                return
            }
            Task { @MainActor in
                let response = self.routeHTTPRequest(request)
                let outData = response.data(using: .utf8) ?? Data()
                conn.send(content: outData, completion: .contentProcessed { _ in
                    conn.cancel()
                })
            }
        }
    }

    private func routeHTTPRequest(_ raw: String) -> String {
        let lines = raw.components(separatedBy: "\r\n")
        guard let reqLine = lines.first else {
            return httpResponse(status: "400 Bad Request", contentType: "text/plain", body: "Bad Request")
        }
        let parts = reqLine.split(separator: " ")
        let method = parts.count > 0 ? String(parts[0]) : "GET"
        let path = parts.count > 1 ? String(parts[1]) : "/"

        if method == "GET" && path == "/api/applets" {
            let list = storage?.applets ?? []
            if let data = try? JSONEncoder().encode(list), let json = String(data: data, encoding: .utf8) {
                return httpResponse(status: "200 OK", contentType: "application/json", body: json)
            }
            return httpResponse(status: "500 Error", contentType: "application/json", body: "[]")
        }

        if method == "POST" && path == "/api/save" {
            if let bodyRange = raw.range(of: "\r\n\r\n") {
                let bodyStr = String(raw[bodyRange.upperBound...])
                if let bodyData = bodyStr.data(using: .utf8),
                   let obj = try? JSONSerialization.jsonObject(with: bodyData) as? [String: String],
                   let title = obj["title"],
                   let langRaw = obj["language"],
                   let code = obj["code"],
                   let storage = storage {
                    let lang = AppletLanguage(rawValue: langRaw) ?? .lua
                    if let existingId = obj["id"], var existing = storage.applets.first(where: { $0.id == existingId }) {
                        existing.title = title
                        existing.code = code
                        storage.updateApplet(existing)
                    } else {
                        var created = storage.createApplet(title: title, language: lang)
                        created.code = code
                        storage.updateApplet(created)
                    }
                    return httpResponse(status: "200 OK", contentType: "application/json", body: "{\"ok\":true}")
                }
            }
            return httpResponse(status: "400 Bad Request", contentType: "application/json", body: "{\"ok\":false}")
        }

        return httpResponse(status: "200 OK", contentType: "text/html; charset=utf-8", body: webIDEHTML)
    }

    private func httpResponse(status: String, contentType: String, body: String) -> String {
        let len = body.utf8.count
        return "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(len)\r\nConnection: close\r\n\r\n\(body)"
    }

    private static func localWiFiIPAddress() -> String? {
        var address: String?
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        for ptr in sequence(first: firstAddr, next: { $0.pointee.ifa_next }) {
            let interface = ptr.pointee
            let addrFamily = interface.ifa_addr.pointee.sa_family
            if addrFamily == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                if name == "en0" || name == "en1" {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    getnameinfo(interface.ifa_addr, socklen_t(interface.ifa_addr.pointee.sa_len),
                                &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST)
                    address = String(cString: hostname)
                    break
                }
            }
        }
        return address
    }

    private var webIDEHTML: String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Cyberdeck OS // Wi-Fi Web IDE</title>
        <style>
          body { background: #100b04; color: #ffb000; font-family: ui-monospace, Menlo, monospace; margin: 0; padding: 18px; }
          h1 { margin-top: 0; font-size: 20px; border-bottom: 1px solid #ffb000; padding-bottom: 8px; }
          .row { display: flex; gap: 10px; flex-wrap: wrap; margin-bottom: 10px; }
          select, input, button { background: #1e1508; color: #ffb000; border: 1px solid #ffb000; padding: 8px 10px; font-family: inherit; }
          button { cursor: pointer; font-weight: bold; }
          button:hover { background: #ffb000; color: #100b04; }
          textarea { width: 100%; height: 62vh; background: #181006; color: #ffd97d; border: 1px solid #ffb000; padding: 12px; font-family: inherit; font-size: 13px; box-sizing: border-box; }
          #status { margin-left: 10px; color: #66ff88; }
        </style>
        </head>
        <body>
          <h1>CYBERDECK OS // WI-FI WEB IDE</h1>
          <div class="row">
            <select id="picker" onchange="selectApplet()"></select>
            <input id="title" placeholder="Applet Title" />
            <select id="lang"><option value="lua">Lua 5.4</option><option value="js">JavaScript</option></select>
            <button onclick="newApplet()">+ New</button>
            <button onclick="saveApplet()">Push to iPhone</button>
            <span id="status"></span>
          </div>
          <textarea id="code"></textarea>
          <script>
            let applets = [];
            let currentId = "";
            async function load() {
              const r = await fetch('/api/applets');
              applets = await r.json();
              const sel = document.getElementById('picker');
              sel.innerHTML = '';
              applets.forEach((a, i) => {
                const opt = document.createElement('option');
                opt.value = i;
                opt.textContent = '[' + a.language.toUpperCase() + '] ' + a.title;
                sel.appendChild(opt);
              });
              if (applets.length) { sel.value = 0; selectApplet(); }
            }
            function selectApplet() {
              const a = applets[document.getElementById('picker').value];
              if (!a) return;
              currentId = a.id;
              document.getElementById('title').value = a.title;
              document.getElementById('lang').value = a.language;
              document.getElementById('code').value = a.code;
            }
            function newApplet() {
              currentId = "";
              document.getElementById('title').value = "NEW_APPLET";
              document.getElementById('code').value = "function init()\\n  log('hello cyberdeck!')\\nend\\nfunction update(dt) end\\nfunction draw()\\n  cls(0)\\n  text('HELLO FROM WI-FI!', 10, 74, 15)\\nend\\n";
            }
            async function saveApplet() {
              const payload = {
                id: currentId,
                title: document.getElementById('title').value,
                language: document.getElementById('lang').value,
                code: document.getElementById('code').value
              };
              const r = await fetch('/api/save', { method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify(payload) });
              document.getElementById('status').textContent = r.ok ? 'Saved to Cyberdeck!' : 'Error saving';
              await load();
            }
            load();
          </script>
        </body>
        </html>
        """
    }
}
