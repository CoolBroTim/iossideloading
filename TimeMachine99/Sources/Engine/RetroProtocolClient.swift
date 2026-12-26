import Foundation
import Network
import Security

enum RetroProtocolError: LocalizedError {
    case invalidURL
    case timeout
    case networkFailure(String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid retro protocol URL."
        case .timeout: return "Connection timed out."
        case .networkFailure(let msg): return msg
        case .emptyResponse: return "Server returned an empty response."
        }
    }
}

/// Real RFC 1436 Gopher (port 70 TCP) and Project Gemini (port 1965 TLS) client using Network.framework.
final class RetroProtocolClient {
    static let shared = RetroProtocolClient()
    private let queue = DispatchQueue(label: "com.timemachine99.retroproto", qos: .userInitiated)

    // MARK: - Gopher (gopher://host[:port]/[type][selector])

    func fetchGopherHTML(urlString: String) async throws -> String {
        guard let url = URL(string: urlString), let host = url.host, !host.isEmpty else {
            throw RetroProtocolError.invalidURL
        }
        let portNum = UInt16(url.port ?? 70)
        guard let port = NWEndpoint.Port(rawValue: portNum) else {
            throw RetroProtocolError.invalidURL
        }

        var path = url.path
        var itemType: Character = "1"
        var selector = ""

        if path.hasPrefix("/") {
            path.removeFirst()
        }
        if let first = path.first, ["0", "1", "7", "h", "i"].contains(first) {
            itemType = first
            selector = String(path.dropFirst())
        } else {
            selector = path
        }
        if let query = url.query, !query.isEmpty {
            selector += "\t\(query)"
        }

        let payload = "\(selector)\r\n".data(using: .utf8) ?? Data()
        let rawData = try await performConnection(host: host, port: port, useTLS: false, requestData: payload)
        let text = String(data: rawData, encoding: .utf8) ?? String(data: rawData, encoding: .isoLatin1) ?? ""

        if itemType == "0" {
            return renderPlainTextHTML(title: urlString, body: text)
        } else {
            return renderGophermapHTML(urlString: urlString, raw: text)
        }
    }

    // MARK: - Gemini (gemini://host[:port]/path)

    func fetchGeminiHTML(urlString: String, redirectDepth: Int = 0) async throws -> String {
        guard redirectDepth < 4 else {
            throw RetroProtocolError.networkFailure("Too many Gemini redirects.")
        }
        guard let url = URL(string: urlString), let host = url.host, !host.isEmpty else {
            throw RetroProtocolError.invalidURL
        }
        let portNum = UInt16(url.port ?? 1965)
        guard let port = NWEndpoint.Port(rawValue: portNum) else {
            throw RetroProtocolError.invalidURL
        }

        let canonicalURL = url.path.isEmpty ? "\(urlString)/" : urlString
        let payload = "\(canonicalURL)\r\n".data(using: .utf8) ?? Data()
        let rawData = try await performConnection(host: host, port: port, useTLS: true, requestData: payload)

        guard let headerEndRange = rawData.range(of: Data([0x0D, 0x0A])) else {
            throw RetroProtocolError.emptyResponse
        }
        let headerData = rawData[..<headerEndRange.lowerBound]
        let bodyData = rawData[headerEndRange.upperBound...]
        let headerLine = String(data: headerData, encoding: .utf8) ?? ""

        let parts = headerLine.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: false)
        let statusCode = Int(parts.first ?? "") ?? 0
        let meta = parts.count > 1 ? String(parts[1]) : ""

        if statusCode >= 30 && statusCode < 40 {
            let nextURL: String
            if meta.lowercased().hasPrefix("gemini://") {
                nextURL = meta
            } else if let resolved = URL(string: meta, relativeTo: url)?.absoluteString {
                nextURL = resolved
            } else {
                throw RetroProtocolError.networkFailure("Invalid redirect target: \(meta)")
            }
            return try await fetchGeminiHTML(urlString: nextURL, redirectDepth: redirectDepth + 1)
        }

        if statusCode < 20 || statusCode >= 30 {
            throw RetroProtocolError.networkFailure("Gemini status \(statusCode): \(meta)")
        }

        let bodyText = String(data: bodyData, encoding: .utf8) ?? String(data: bodyData, encoding: .isoLatin1) ?? ""
        if meta.lowercased().contains("text/gemini") || meta.isEmpty {
            return renderGemtextHTML(baseURL: url, raw: bodyText)
        } else {
            return renderPlainTextHTML(title: urlString, body: bodyText)
        }
    }

    // MARK: - Low-level Network.framework Socket Helper

    private func performConnection(host: String, port: NWEndpoint.Port, useTLS: Bool, requestData: Data) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let parameters: NWParameters
            if useTLS {
                let tls = NWProtocolTLS.Options()
                // Gemini uses Trust-On-First-Use (self-signed certs are standard in Geminispace)
                sec_protocol_options_set_verify_block(
                    tls.securityProtocolOptions,
                    { _, _, completion in
                        completion(true)
                    },
                    self.queue
                )
                parameters = NWParameters(tls: tls, tcp: NWProtocolTCP.Options())
            } else {
                parameters = NWParameters.tcp
            }

            let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: parameters)
            var finished = false
            let lock = NSLock()
            var accumulated = Data()

            func finish(_ result: Result<Data, Error>) {
                lock.lock()
                defer { lock.unlock() }
                guard !finished else { return }
                finished = true
                connection.cancel()
                continuation.resume(with: result)
            }

            self.queue.asyncAfter(deadline: .now() + 10.0) {
                finish(.failure(RetroProtocolError.timeout))
            }

            func readNext() {
                connection.receive(minimumIncompleteLength: 1, maximumLength: 32768) { data, _, isComplete, error in
                    if let data = data, !data.isEmpty {
                        lock.lock()
                        accumulated.append(data)
                        let overLimit = accumulated.count > 1_500_000
                        lock.unlock()
                        if overLimit {
                            finish(.success(accumulated))
                            return
                        }
                    }
                    if isComplete {
                        lock.lock()
                        let out = accumulated
                        lock.unlock()
                        finish(.success(out))
                    } else if let error = error {
                        lock.lock()
                        let out = accumulated
                        lock.unlock()
                        if !out.isEmpty {
                            finish(.success(out))
                        } else {
                            finish(.failure(RetroProtocolError.networkFailure(error.localizedDescription)))
                        }
                    } else {
                        readNext()
                    }
                }
            }

            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(content: requestData, completion: .contentProcessed { sendErr in
                        if let sendErr = sendErr {
                            finish(.failure(RetroProtocolError.networkFailure(sendErr.localizedDescription)))
                        } else {
                            readNext()
                        }
                    })
                case .failed(let err):
                    finish(.failure(RetroProtocolError.networkFailure(err.localizedDescription)))
                case .waiting(let err):
                    finish(.failure(RetroProtocolError.networkFailure(err.localizedDescription)))
                default:
                    break
                }
            }

            connection.start(queue: self.queue)
        }
    }

    // MARK: - Retro HTML Renderers

    private func renderGophermapHTML(urlString: String, raw: String) -> String {
        var rowsHTML = ""
        let lines = raw.components(separatedBy: .newlines)
        for line in lines {
            if line == "." { break }
            guard let typeChar = line.first else { continue }
            let rest = String(line.dropFirst())
            let fields = rest.components(separatedBy: "\t")
            let display = WaybackEngine.escapeHTML(fields.indices.contains(0) ? fields[0] : "")
            let selector = fields.indices.contains(1) ? fields[1] : ""
            let host = fields.indices.contains(2) ? fields[2] : ""
            let port = fields.indices.contains(3) ? fields[3].trimmingCharacters(in: .whitespacesAndNewlines) : "70"

            switch typeChar {
            case "i":
                rowsHTML += "<div class=\"info\">\(display.isEmpty ? "&nbsp;" : display)</div>\n"
            case "0", "1":
                let badge = typeChar == "1" ? "[DIR]" : "[TXT]"
                let portSuffix = (port.isEmpty || port == "70") ? "" : ":\(port)"
                let cleanSel = selector.hasPrefix("/") ? selector : "/\(selector)"
                let target = "gopher://\(host)\(portSuffix)/\(typeChar)\(cleanSel)"
                let safeTarget = WaybackEngine.escapeHTML(target)
                rowsHTML += "<div class=\"item\"><span class=\"badge\">\(badge)</span> <a href=\"\(safeTarget)\">\(display)</a></div>\n"
            case "h":
                let target = selector.hasPrefix("URL:") ? String(selector.dropFirst(4)) : selector
                let safeTarget = WaybackEngine.escapeHTML(target)
                rowsHTML += "<div class=\"item\"><span class=\"badge\">[WEB]</span> <a href=\"\(safeTarget)\">\(display)</a></div>\n"
            default:
                if !display.isEmpty {
                    rowsHTML += "<div class=\"info\">[\(typeChar)] \(display)</div>\n"
                }
            }
        }

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { background: #0c1220; color: #d8e8ff; font-family: "Courier New", Menlo, monospace; font-size: 13px; padding: 14px; line-height: 1.45; }
          .hdr { color: #ffcc00; border-bottom: 1px dashed #4a6b99; padding-bottom: 8px; margin-bottom: 12px; font-weight: bold; }
          .info { white-space: pre-wrap; color: #a9c0de; }
          .item { margin: 2px 0; }
          .badge { color: #56e39f; font-weight: bold; }
          a { color: #6ec6ff; text-decoration: underline; }
        </style>
        </head>
        <body>
          <div class="hdr">GOPHERSPACE // \(WaybackEngine.escapeHTML(urlString))</div>
          \(rowsHTML)
        </body>
        </html>
        """
    }

    private func renderGemtextHTML(baseURL: URL, raw: String) -> String {
        var html = ""
        var inPre = false
        for line in raw.components(separatedBy: .newlines) {
            if line.hasPrefix("```") {
                inPre.toggle()
                html += inPre ? "<pre>" : "</pre>\n"
                continue
            }
            if inPre {
                html += WaybackEngine.escapeHTML(line) + "\n"
                continue
            }
            if line.hasPrefix("### ") {
                html += "<h3>\(WaybackEngine.escapeHTML(String(line.dropFirst(4))))</h3>\n"
            } else if line.hasPrefix("## ") {
                html += "<h2>\(WaybackEngine.escapeHTML(String(line.dropFirst(3))))</h2>\n"
            } else if line.hasPrefix("# ") {
                html += "<h1>\(WaybackEngine.escapeHTML(String(line.dropFirst(2))))</h1>\n"
            } else if line.hasPrefix("=>") {
                let body = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
                let split = body.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" })
                let rawTarget = String(split.first ?? "")
                let label = split.count > 1 ? String(split[1]).trimmingCharacters(in: .whitespaces) : rawTarget
                let resolved = URL(string: rawTarget, relativeTo: baseURL)?.absoluteString ?? rawTarget
                html += "<div class=\"link\">=&gt; <a href=\"\(WaybackEngine.escapeHTML(resolved))\">\(WaybackEngine.escapeHTML(label))</a></div>\n"
            } else if line.hasPrefix("* ") {
                html += "<div class=\"li\">&bull; \(WaybackEngine.escapeHTML(String(line.dropFirst(2))))</div>\n"
            } else if line.hasPrefix(">") {
                html += "<blockquote>\(WaybackEngine.escapeHTML(String(line.dropFirst()).trimmingCharacters(in: .whitespaces)))</blockquote>\n"
            } else if line.trimmingCharacters(in: .whitespaces).isEmpty {
                html += "<br>\n"
            } else {
                html += "<p>\(WaybackEngine.escapeHTML(line))</p>\n"
            }
        }
        if inPre { html += "</pre>" }

        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { background: #12101c; color: #ece6ff; font-family: Georgia, "Times New Roman", serif; font-size: 15px; padding: 16px; line-height: 1.55; max-width: 680px; margin: 0 auto; }
          .hdr { font-family: "Courier New", monospace; font-size: 12px; color: #c792ea; border-bottom: 1px solid #3c3457; padding-bottom: 6px; margin-bottom: 12px; }
          h1 { color: #ffcb6b; font-size: 21px; }
          h2 { color: #82aaff; font-size: 18px; }
          h3 { color: #89ddff; font-size: 15px; }
          .link { font-family: "Courier New", monospace; font-size: 13px; margin: 6px 0; color: #c3e88d; }
          a { color: #80cbc4; }
          pre { background: #1d1a2c; padding: 10px; border: 1px solid #3c3457; overflow-x: auto; font-family: "Courier New", monospace; font-size: 12px; }
          blockquote { border-left: 3px solid #c792ea; margin-left: 4px; padding-left: 10px; color: #b7aed4; }
          .li { margin: 3px 0 3px 10px; }
        </style>
        </head>
        <body>
          <div class="hdr">GEMINISPACE // \(WaybackEngine.escapeHTML(baseURL.absoluteString))</div>
          \(html)
        </body>
        </html>
        """
    }

    private func renderPlainTextHTML(title: String, body: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { background: #0c1220; color: #e2eeff; font-family: "Courier New", Menlo, monospace; font-size: 13px; padding: 14px; }
          .hdr { color: #ffcc00; border-bottom: 1px solid #39557a; padding-bottom: 6px; margin-bottom: 10px; }
          pre { white-space: pre-wrap; word-wrap: break-word; }
        </style>
        </head>
        <body>
          <div class="hdr">\(WaybackEngine.escapeHTML(title))</div>
          <pre>\(WaybackEngine.escapeHTML(body))</pre>
        </body>
        </html>
        """
    }
}
