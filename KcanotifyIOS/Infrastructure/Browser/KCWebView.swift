import SwiftUI
import WebKit
import OSLog

@MainActor
@Observable
public final class BrowserController {
    public var currentURL: URL?
    public var canGoBack: Bool = false
    public var canGoForward: Bool = false
    public var isLoading: Bool = false
    public var estimatedProgress: Double = 0.0
    public var isMuted: Bool = false {
        didSet { applyMuteState() }
    }

    fileprivate weak var webView: WKWebView?

    public init() {}

    public func load(url: URL) {
        webView?.load(URLRequest(url: url))
    }

    public func reload() {
        webView?.reload()
    }

    public func goBack() {
        webView?.goBack()
    }

    public func goForward() {
        webView?.goForward()
    }

    public func fitGameScreen() {
        let js = "(function(){ const f = document.getElementById('game_frame'); if (f) { f.scrollIntoView({ behavior: 'smooth', block: 'center' }); } })();"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }

    private func applyMuteState() {
        let mutedFlag = isMuted ? "true" : "false"
        let js = "(function(){ document.querySelectorAll('audio, video').forEach(el => { el.muted = \(mutedFlag); }); if (window.Howler && typeof window.Howler.mute === 'function') { window.Howler.mute(\(mutedFlag)); } })();"
        webView?.evaluateJavaScript(js, completionHandler: nil)
    }
}

public struct KCWebView: UIViewRepresentable {
    public static let defaultKanColleURL = URL(string: "https://play.games.dmm.com/game/kancolle")!

    private let initialURL: URL
    private let trafficBridge: TrafficBridge
    private let controller: BrowserController
    private let logger = Logger(subsystem: "com.kcanotify.ios", category: "KCWebView")

    public init(
        initialURL: URL = KCWebView.defaultKanColleURL,
        trafficBridge: TrafficBridge,
        controller: BrowserController
    ) {
        self.initialURL = initialURL
        self.trafficBridge = trafficBridge
        self.controller = controller
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(controller: controller)
    }

    public func makeUIView(context: Context) -> WKWebView {
        let userContentController = WKUserContentController()

        if let hookSource = loadHookScript() {
            let userScript = WKUserScript(
                source: hookSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: false
            )
            userContentController.addUserScript(userScript)
        } else {
            logger.error("Failed to load KCSAPIHook.js from bundle!")
        }

        userContentController.add(trafficBridge, name: TrafficBridge.handlerName)

        let configuration = WKWebViewConfiguration()
        configuration.userContentController = userContentController
        configuration.websiteDataStore = .default()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.defaultWebpagePreferences.preferredContentMode = .desktop

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.isOpaque = false
        webView.backgroundColor = .black

        webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.5 Safari/605.1.15"

        context.coordinator.bind(webView: webView)
        controller.webView = webView

        webView.load(URLRequest(url: initialURL))
        return webView
    }

    public func updateUIView(_ uiView: WKWebView, context: Context) {}

    public static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.configuration.userContentController.removeScriptMessageHandler(forName: TrafficBridge.handlerName)
        coordinator.unbind()
    }

    private func loadHookScript() -> String? {
        guard let url = Bundle.main.url(forResource: "KCSAPIHook", withExtension: "js") else {
            return nil
        }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    @MainActor
    public final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        private let controller: BrowserController
        private var observations: [NSKeyValueObservation] = []

        init(controller: BrowserController) {
            self.controller = controller
        }

        func bind(webView: WKWebView) {
            observations = [
                webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
                    Task { @MainActor in self?.controller.currentURL = wv.url }
                },
                webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
                    Task { @MainActor in self?.controller.canGoBack = wv.canGoBack }
                },
                webView.observe(\.canGoForward, options: [.new]) { [weak self] wv, _ in
                    Task { @MainActor in self?.controller.canGoForward = wv.canGoForward }
                },
                webView.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
                    Task { @MainActor in self?.controller.isLoading = wv.isLoading }
                },
                webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                    Task { @MainActor in self?.controller.estimatedProgress = wv.estimatedProgress }
                }
            ]
        }

        func unbind() {
            observations.removeAll()
        }

        public func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
                webView.load(URLRequest(url: url))
            }
            return nil
        }
    }
}
