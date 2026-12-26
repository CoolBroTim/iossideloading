import Foundation

struct WaybackResolution {
    let playbackURL: URL
    let displayURL: String
    let snapshotTimestamp: String
    let snapshotLabel: String
    let usedDirectFallback: Bool
}

enum WaybackEngine {
    /// Domains that are already modern retro-proxies or live lightweight endpoints and should load directly.
    private static let directLiveHosts: Set<String> = [
        "frogfind.com",
        "www.frogfind.com",
        "68k.news",
        "www.68k.news",
        "theoldnet.com",
        "www.theoldnet.com"
    ]

    static func normalizeInput(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "http://www.yahoo.com/" }
        let lower = trimmed.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") ||
            lower.hasPrefix("gopher://") || lower.hasPrefix("gemini://") ||
            lower.hasPrefix("about:") {
            return trimmed
        }
        if trimmed.contains(" ") || !trimmed.contains(".") {
            // Route plain search terms through FrogFind! retro search engine
            let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            return "http://frogfind.com/?q=\(encoded)"
        }
        return "http://\(trimmed)/"
    }

    static func isDirectLiveURL(_ urlString: String) -> Bool {
        guard let url = URL(string: urlString), let host = url.host?.lowercased() else {
            return false
        }
        return directLiveHosts.contains(host)
    }

    static func resolve(urlString: String, targetYear: Int) async -> WaybackResolution {
        let normalized = normalizeInput(urlString)
        let clampedYear = max(1996, min(2009, targetYear))
        let targetTimestamp = "\(clampedYear)0615000000"

        // Live retro search/news sites bypass Wayback
        if isDirectLiveURL(normalized), let directURL = URL(string: normalized) {
            return WaybackResolution(
                playbackURL: directURL,
                displayURL: normalized,
                snapshotTimestamp: "LIVE",
                snapshotLabel: "Live Retro",
                usedDirectFallback: false
            )
        }

        // If user already passed a web.archive.org URL, extract original and re-target cleanly
        let cleanOriginal = extractOriginalURL(from: normalized)?.originalURL ?? normalized

        // Try Internet Archive CDX API to locate nearest HTTP 200 capture
        if let cdxTimestamp = await queryNearestCDXSnapshot(for: cleanOriginal, targetYear: clampedYear) {
            let replayString = "https://web.archive.org/web/\(cdxTimestamp)if_/\(cleanOriginal)"
            if let replayURL = URL(string: replayString) {
                return WaybackResolution(
                    playbackURL: replayURL,
                    displayURL: cleanOriginal,
                    snapshotTimestamp: cdxTimestamp,
                    snapshotLabel: formatTimestamp(cdxTimestamp),
                    usedDirectFallback: false
                )
            }
        }

        // Fallback: Wayback Machine automatically redirects to the closest capture around targetTimestamp
        let fallbackString = "https://web.archive.org/web/\(targetTimestamp)if_/\(cleanOriginal)"
        let fallbackURL = URL(string: fallbackString) ?? URL(string: "https://web.archive.org/web/19990615000000if_/http://www.yahoo.com/")!
        return WaybackResolution(
            playbackURL: fallbackURL,
            displayURL: cleanOriginal,
            snapshotTimestamp: targetTimestamp,
            snapshotLabel: "~\(clampedYear)",
            usedDirectFallback: true
        )
    }

    private static func queryNearestCDXSnapshot(for targetURL: String, targetYear: Int) async -> String? {
        var components = URLComponents(string: "https://web.archive.org/cdx/search/cdx")
        components?.queryItems = [
            URLQueryItem(name: "url", value: targetURL),
            URLQueryItem(name: "closest", value: "\(targetYear)0615000000"),
            URLQueryItem(name: "filter", value: "statuscode:200"),
            URLQueryItem(name: "limit", value: "1"),
            URLQueryItem(name: "output", value: "json"),
            URLQueryItem(name: "fl", value: "timestamp")
        ]
        guard let url = components?.url else { return nil }

        var request = URLRequest(url: url)
        request.timeoutInterval = 5.0
        request.setValue("TimeMachine99/1.0 (iOS Retro Browser)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return nil }
            guard let rows = try JSONSerialization.jsonObject(with: data) as? [[String]],
                  rows.count >= 2,
                  let ts = rows[1].first,
                  ts.count >= 8 else {
                return nil
            }
            return ts
        } catch {
            return nil
        }
    }

    static func extractOriginalURL(from archiveURLString: String) -> (originalURL: String, timestamp: String)? {
        // Matches https://web.archive.org/web/19991012142301if_/http://www.yahoo.com/
        guard let range = archiveURLString.range(of: "web.archive.org/web/") else { return nil }
        let suffix = String(archiveURLString[range.upperBound...])
        guard let slashIdx = suffix.firstIndex(of: "/") else { return nil }
        let rawToken = String(suffix[..<slashIdx])
        let digits = rawToken.prefix(while: { $0.isNumber })
        let rest = String(suffix[suffix.index(after: slashIdx)...])
        guard !rest.isEmpty else { return nil }
        let normalizedRest: String
        if rest.lowercased().hasPrefix("http://") || rest.lowercased().hasPrefix("https://") {
            normalizedRest = rest
        } else {
            normalizedRest = "http://\(rest)"
        }
        return (normalizedRest, String(digits))
    }

    static func ensureToolbarFreeWaybackURL(_ url: URL) -> URL? {
        let str = url.absoluteString
        guard str.contains("web.archive.org/web/") else { return nil }
        guard let extracted = extractOriginalURL(from: str), !extracted.timestamp.isEmpty else { return nil }
        // Check if already has `if_` or `id_` or `im_` or `js_` or `cs_`
        if str.contains("/web/\(extracted.timestamp)if_/") ||
            str.contains("/web/\(extracted.timestamp)id_/") ||
            str.contains("/web/\(extracted.timestamp)im_/") {
            return nil
        }
        return URL(string: "https://web.archive.org/web/\(extracted.timestamp)if_/\(extracted.originalURL)")
    }

    static func formatTimestamp(_ ts: String) -> String {
        guard ts.count >= 6 else { return ts }
        let year = String(ts.prefix(4))
        let monthStart = ts.index(ts.startIndex, offsetBy: 4)
        let monthEnd = ts.index(ts.startIndex, offsetBy: 6)
        let monthNum = Int(ts[monthStart..<monthEnd]) ?? 0
        let months = ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
        if monthNum >= 1 && monthNum <= 12 {
            return "\(months[monthNum]) \(year)"
        }
        return year
    }

    static func retroErrorHTML(url: String, reason: String, year: Int) -> String {
        let safeURL = escapeHTML(url)
        let safeReason = escapeHTML(reason)
        return """
        <!DOCTYPE html>
        <html>
        <head>
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <style>
          body { font-family: "Times New Roman", Georgia, serif; background: #ffffff; color: #000000; padding: 18px; }
          h1 { font-size: 20px; font-family: Arial, Helvetica, sans-serif; color: #000080; border-bottom: 1px solid #808080; padding-bottom: 6px; }
          .box { background: #efefef; border: 2px inset #cccccc; padding: 12px; font-family: "Courier New", monospace; font-size: 13px; margin: 12px 0; }
          ul { font-size: 14px; line-height: 1.5; }
        </style>
        </head>
        <body>
          <h1>The page cannot be displayed</h1>
          <p>The page you are looking for in <b>\(year)</b> is currently unavailable from the Internet Archive or remote server.</p>
          <div class="box">
            <b>URL:</b> \(safeURL)<br>
            <b>Details:</b> \(safeReason)
          </div>
          <ul>
            <li>Try moving the <b>Time Dial</b> slider to a nearby year (e.g., 1998–2002).</li>
            <li>Check that your iPhone has an active Wi-Fi or cellular connection.</li>
            <li>Try a classic Gopher hole like <b>gopher://gopher.floodgap.com/</b> or <b>http://frogfind.com/</b>.</li>
          </ul>
          <hr>
          <small>Internet Explorer 5.0 / TimeMachine '99 Proxy</small>
        </body>
        </html>
        """
    }

    static func escapeHTML(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
