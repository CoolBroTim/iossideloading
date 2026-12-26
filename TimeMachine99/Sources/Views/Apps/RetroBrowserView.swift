import SwiftUI
import WebKit

@MainActor
final class RetroBrowserController: NSObject, ObservableObject {
    @Published var addressText: String = "http://www.yahoo.com/"
    @Published var pageTitle: String = "Yahoo!"
    @Published var snapshotBadge: String = "1999"
    @Published var isLoading: Bool = false
    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var statusLine: String = "Ready"
    @Published var showBookmarks: Bool = false
    @Published var isDialingUp: Bool = false
    @Published var dialUpStage: String = "Dialing 555-0199..."

    weak var webView: WKWebView?
    private var currentTargetYear: Int = 1999
    private var retroCSSEnabled: Bool = false
    private var didLoadInitialPage: Bool = false

    func configureInitialLoadIfNeeded(store: TimeMachineStore) {
        currentTargetYear = store.targetYear
        retroCSSEnabled = store.retroCSSFilterEnabled
        guard !didLoadInitialPage else { return }
        didLoadInitialPage = true

        if store.dialUpSoundEnabled && !store.hasDialedUpThisSession {
            store.hasDialedUpThisSession = true
            startDialUpThenNavigate(to: addressText, year: store.targetYear)
        } else {
            navigate(to: addressText, year: store.targetYear)
        }
    }

    func updateRetroCSS(_ enabled: Bool) {
        retroCSSEnabled = enabled
        applyRetroCSSIfNeeded()
    }

    func startDialUpThenNavigate(to input: String, year: Int) {
        isDialingUp = true
        dialUpStage = "Dialing 555-0199 (56k V.90)..."
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.dialUpStage = "Verifying username and password..."
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            self?.dialUpStage = "Connected at 50,666 bps!"
        }
        DialUpModemSynth.shared.playDialUpHandshake { [weak self] in
            guard let self = self else { return }
            self.isDialingUp = false
            self.navigate(to: input, year: year)
        }
    }

    func skipDialUp(year: Int) {
        DialUpModemSynth.shared.stopAll()
        isDialingUp = false
        navigate(to: addressText, year: year)
    }

    func navigate(to rawInput: String, year: Int) {
        currentTargetYear = year
        let normalized = WaybackEngine.normalizeInput(rawInput)
        addressText = normalized
        showBookmarks = false
        isLoading = true

        let lower = normalized.lowercased()
        if lower.hasPrefix("gopher://") {
            statusLine = "Connecting to Gopherspace..."
            snapshotBadge = "GOPHER"
            Task {
                do {
                    let html = try await RetroProtocolClient.shared.fetchGopherHTML(urlString: normalized)
                    self.pageTitle = normalized
                    self.statusLine = "Done (Gopher)"
                    self.isLoading = false
                    self.webView?.loadHTMLString(html, baseURL: URL(string: normalized))
                } catch {
                    self.loadErrorPage(url: normalized, reason: error.localizedDescription, year: year)
                }
            }
            return
        }

        if lower.hasPrefix("gemini://") {
            statusLine = "Connecting to Geminispace (TLS)..."
            snapshotBadge = "GEMINI"
            Task {
                do {
                    let html = try await RetroProtocolClient.shared.fetchGeminiHTML(urlString: normalized)
                    self.pageTitle = normalized
                    self.statusLine = "Done (Gemini)"
                    self.isLoading = false
                    self.webView?.loadHTMLString(html, baseURL: URL(string: normalized))
                } catch {
                    self.loadErrorPage(url: normalized, reason: error.localizedDescription, year: year)
                }
            }
            return
        }

        statusLine = "Looking up \(year) snapshot on Internet Archive..."
        Task {
            let resolution = await WaybackEngine.resolve(urlString: normalized, targetYear: year)
            self.addressText = resolution.displayURL
            self.snapshotBadge = resolution.snapshotLabel
            self.statusLine = "Loading \(resolution.displayURL) (\(resolution.snapshotLabel))..."
            var req = URLRequest(url: resolution.playbackURL)
            req.timeoutInterval = 20
            self.webView?.load(req)
        }
    }

    func reload(year: Int) {
        navigate(to: addressText, year: year)
    }

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    private func loadErrorPage(url: String, reason: String, year: Int) {
        isLoading = false
        statusLine = "Error: \(reason)"
        let html = WaybackEngine.retroErrorHTML(url: url, reason: reason, year: year)
        webView?.loadHTMLString(html, baseURL: nil)
    }

    private func applyRetroCSSIfNeeded() {
        let js: String
        if retroCSSEnabled {
            js = """
            (function() {
              var id = 'tm99-retro-css';
              var existing = document.getElementById(id);
              if (!existing) {
                var style = document.createElement('style');
                style.id = id;
                style.innerHTML = 'body { font-family: "Times New Roman", Times, serif !important; image-rendering: pixelated; } #wm-ipp-base, #wm-ipp { display: none !important; }';
                (document.head || document.documentElement).appendChild(style);
              }
            })();
            """
        } else {
            js = """
            (function() {
              var existing = document.getElementById('tm99-retro-css');
              if (existing) existing.remove();
              var wm = document.getElementById('wm-ipp-base');
              if (wm) wm.style.display = 'none';
            })();
            """
        }
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }
}

extension RetroBrowserController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }

        let scheme = url.scheme?.lowercased() ?? ""
        if scheme == "gopher" || scheme == "gemini" {
            decisionHandler(.cancel)
            navigate(to: url.absoluteString, year: currentTargetYear)
            return
        }

        // Keep Wayback URLs toolbar-free (`if_`) when following links
        if navigationAction.navigationType == .linkActivated {
            let str = url.absoluteString
            if str.contains("web.archive.org/web/") {
                if let stripped = WaybackEngine.ensureToolbarFreeWaybackURL(url) {
                    decisionHandler(.cancel)
                    webView.load(URLRequest(url: stripped))
                    return
                }
            } else if (scheme == "http" || scheme == "https") && !WaybackEngine.isDirectLiveURL(str) {
                // Re-route external clicks from Gopher/Gemini/raw pages into the Wayback year!
                decisionHandler(.cancel)
                navigate(to: str, year: currentTargetYear)
                return
            }
        }

        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        isLoading = true
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoading = false
        canGoBack = webView.canGoBack
        canGoForward = webView.canGoForward
        if let title = webView.title, !title.isEmpty {
            pageTitle = title
        }
        if let loadedURL = webView.url?.absoluteString {
            if let extracted = WaybackEngine.extractOriginalURL(from: loadedURL) {
                addressText = extracted.originalURL
                if !extracted.timestamp.isEmpty {
                    snapshotBadge = WaybackEngine.formatTimestamp(extracted.timestamp)
                }
            } else if loadedURL.hasPrefix("http") {
                addressText = loadedURL
            }
        }
        statusLine = "Done"
        applyRetroCSSIfNeeded()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        let nsErr = error as NSError
        if nsErr.code == NSURLErrorCancelled { return }
        loadErrorPage(url: addressText, reason: error.localizedDescription, year: currentTargetYear)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let nsErr = error as NSError
        if nsErr.code == NSURLErrorCancelled { return }
        loadErrorPage(url: addressText, reason: error.localizedDescription, year: currentTargetYear)
    }
}

struct RetroWebViewRepresentable: UIViewRepresentable {
    @ObservedObject var controller: RetroBrowserController

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = controller
        wv.allowsBackForwardNavigationGestures = true
        wv.backgroundColor = .white
        controller.webView = wv
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        controller.webView = uiView
    }
}

struct RetroBrowserView: View {
    @EnvironmentObject var store: TimeMachineStore
    @StateObject private var controller = RetroBrowserController()

    var body: some View {
        VStack(spacing: 0) {
            browserToolbar
            addressBar
            ZStack {
                RetroWebViewRepresentable(controller: controller)
                if controller.showBookmarks {
                    bookmarksDrawer
                }
                if controller.isDialingUp {
                    dialUpModal
                }
            }
            statusBar
        }
        .onAppear {
            controller.configureInitialLoadIfNeeded(store: store)
        }
        .onChange(of: store.targetYear) { newYear in
            controller.reload(year: newYear)
        }
        .onChange(of: store.retroCSSFilterEnabled) { enabled in
            controller.updateRetroCSS(enabled)
        }
    }

    private var browserToolbar: some View {
        HStack(spacing: 4) {
            Button(action: { controller.goBack() }) {
                Image(systemName: "arrow.left")
            }
            .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            .disabled(!controller.canGoBack)

            Button(action: { controller.goForward() }) {
                Image(systemName: "arrow.right")
            }
            .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            .disabled(!controller.canGoForward)

            Button(action: { controller.reload(year: store.targetYear) }) {
                Image(systemName: controller.isLoading ? "xmark" : "arrow.clockwise")
            }
            .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

            Button(action: { controller.showBookmarks.toggle() }) {
                Label("Bookmarks", systemImage: "book")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

            Button(action: {
                store.addBookmark(title: controller.pageTitle, url: controller.addressText)
            }) {
                Image(systemName: "star")
            }
            .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

            Spacer(minLength: 2)

            // Quick Era Year Stepper
            HStack(spacing: 2) {
                Button("-") {
                    if store.targetYear > 1996 { store.targetYear -= 1 }
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))

                Text("\(String(store.targetYear))")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundColor(.yellow)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .background(Color(red: 0.05, green: 0.10, blue: 0.30))
                    .retroBevel(sunken: true, surface: Color(red: 0.05, green: 0.10, blue: 0.30))

                Button("+") {
                    if store.targetYear < 2009 { store.targetYear += 1 }
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 4)
        .background(store.currentOS == .iPhoneOS1 ? Color(red: 0.42, green: 0.51, blue: 0.64) : store.currentOS.windowSurface)
    }

    private var addressBar: some View {
        HStack(spacing: 5) {
            Text(store.currentOS == .macOS9 ? "Location:" : "Address")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(store.currentOS == .iPhoneOS1 ? .white : .black)

            TextField("http://www.yahoo.com/", text: $controller.addressText)
                .font(.system(size: 12, design: .monospaced))
                .foregroundColor(.black)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled(true)
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit {
                    controller.navigate(to: controller.addressText, year: store.targetYear)
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(Color.white)
                .retroBevel(sunken: true, surface: .white)

            Button("Go") {
                controller.navigate(to: controller.addressText, year: store.targetYear)
            }
            .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
        }
        .padding(.horizontal, 5)
        .padding(.bottom, 4)
        .background(store.currentOS == .iPhoneOS1 ? Color(red: 0.35, green: 0.45, blue: 0.58) : store.currentOS.windowSurface)
    }

    private var statusBar: some View {
        HStack(spacing: 6) {
            if controller.isLoading {
                ProgressView()
                    .scaleEffect(0.6)
                    .frame(width: 12, height: 12)
            } else {
                Image(systemName: "globe")
                    .font(.system(size: 10))
                    .foregroundColor(.black)
            }
            Text(controller.statusLine)
                .font(.system(size: 10, design: .monospaced))
                .foregroundColor(.black)
                .lineLimit(1)
            Spacer()
            Text(controller.snapshotBadge)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundColor(.black)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .retroBevel(sunken: true, surface: store.currentOS.windowSurface)
        }
        .padding(.horizontal, 6)
        .frame(height: 22)
        .background(store.currentOS.windowSurface)
    }

    private var bookmarksDrawer: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Classic Bookmarks & Retro Protocols")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button("Close") {
                    controller.showBookmarks = false
                }
                .buttonStyle(RetroButtonStyle(surface: store.currentOS.windowSurface))
            }
            .padding(6)
            .background(Color(red: 0.0, green: 0.0, blue: 0.502))

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(store.bookmarks) { bm in
                        Button(action: {
                            if let hint = bm.yearHint {
                                store.targetYear = hint
                            }
                            controller.navigate(to: bm.url, year: bm.yearHint ?? store.targetYear)
                        }) {
                            HStack(spacing: 8) {
                                Image(systemName: bm.iconName)
                                    .frame(width: 18)
                                    .foregroundColor(.blue)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(bm.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.black)
                                    Text(bm.url)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.gray)
                                        .lineLimit(1)
                                }
                                Spacer()
                                if let hint = bm.yearHint {
                                    Text("\(String(hint))")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(Color(red: 0.0, green: 0.35, blue: 0.55))
                                } else {
                                    Text(bm.category)
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 2)
                                        .background(Color.yellow.opacity(0.6))
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color.white)
                            .overlay(Rectangle().stroke(Color(white: 0.85), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
            }
            .background(Color(white: 0.92))
        }
        .padding(14)
        .background(Color.black.opacity(0.45))
    }

    private var dialUpModal: some View {
        ZStack {
            Color.black.opacity(0.45)
            VStack(spacing: 10) {
                HStack {
                    Image(systemName: "phone.connection")
                        .foregroundColor(.white)
                    Text("Dial-Up Networking")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(Color(red: 0.0, green: 0.0, blue: 0.502))

                HStack(spacing: 12) {
                    Image(systemName: "network")
                        .font(.system(size: 32))
                        .foregroundColor(Color(red: 0.0, green: 0.45, blue: 0.45))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(controller.dialUpStage)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.black)
                        Text("ISP: RetroNet 56K WorldWide")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(Color(white: 0.3))
                    }
                    Spacer()
                }
                .padding(.horizontal, 12)

                ProgressView()
                    .tint(.blue)

                Button("Skip Dial-Up") {
                    controller.skipDialUp(year: store.targetYear)
                }
                .buttonStyle(RetroButtonStyle())
                .padding(.bottom, 10)
            }
            .frame(width: 280)
            .retroBevel(sunken: false)
        }
    }
}
