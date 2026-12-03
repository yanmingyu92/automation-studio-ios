import SwiftUI
import WebKit

/// Hosts the bundled offline game. Only files inside the bundled `Web` folder may load.
struct GameWebView: UIViewRepresentable {
    static let voiceHandler = "atlasVoice"

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(context.coordinator, name: Self.voiceHandler)
        context.coordinator.installUserScripts(in: configuration.userContentController)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        context.coordinator.attach(to: webView)
        context.coordinator.loadGame(in: webView)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    static func dismantleUIView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: voiceHandler)
        coordinator.narration.stop()
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let narration = NarrationVoice()
        private var contentRoot: URL?
        private weak var webView: WKWebView?

        func attach(to webView: WKWebView) {
            self.webView = webView
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(contentSizeCategoryDidChange),
                name: UIContentSizeCategory.didChangeNotification,
                object: nil
            )
        }

        /// Scripts that run before each bundled page: the system language and the
        /// Dynamic Type scale. Re-installed when the text size changes so later
        /// navigations (for example the guided tour page) also get the new scale.
        func installUserScripts(in controller: WKUserContentController) {
            controller.removeAllUserScripts()
            let language = Bundle.main.preferredLocalizations.first
                ?? Locale.preferredLanguages.first
                ?? "en"
            if let languageData = try? JSONEncoder().encode(language) {
                let encodedLanguage = String(decoding: languageData, as: UTF8.self)
                controller.addUserScript(WKUserScript(
                    source: "globalThis.TIDE_SYSTEM_LANGUAGE = \(encodedLanguage);",
                    injectionTime: .atDocumentStart,
                    forMainFrameOnly: true
                ))
            }
            controller.addUserScript(WKUserScript(
                source: TextScale.current().script,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }

        @objc private func contentSizeCategoryDidChange() {
            guard let webView else { return }
            installUserScripts(in: webView.configuration.userContentController)
            webView.evaluateJavaScript(TextScale.current().script)
        }

        func loadGame(in webView: WKWebView) {
            guard let page = Bundle.main.url(
                forResource: "index", withExtension: "html", subdirectory: "Web"
            ) else {
                let errorPage = """
                    <!DOCTYPE html>
                    <html lang="en">
                    <meta name="viewport" content="width=device-width, initial-scale=1">
                    <style>
                        body { color: #f1e4c5; background: #0c1925; padding: 2rem;
                               font: 1rem system-ui; }
                    </style>
                    <h1>Siltmoth’s Lantern Atlas</h1>
                    <p>The game files are missing from this build.</p>
                    </html>
                    """
                webView.loadHTMLString(errorPage, baseURL: nil)
                return
            }

            let root = page.deletingLastPathComponent()
            contentRoot = root.standardizedFileURL
            webView.loadFileURL(page, allowingReadAccessTo: root)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            narration.stop()
            loadGame(in: webView)
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == GameWebView.voiceHandler,
                  message.frameInfo.isMainFrame,
                  let url = message.frameInfo.request.url,
                  isBundledFile(url),
                  let payload = message.body as? [String: Any] else { return }

            if payload["stop"] as? Bool == true {
                narration.stop()
                return
            }
            guard let text = payload["text"] as? String,
                  let language = payload["lang"] as? String else { return }
            narration.speak(text, language: language)
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor action: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            guard let url = action.request.url else { return .cancel }
            return isBundledFile(url) || url.absoluteString == "about:blank" ? .allow : .cancel
        }

        private func isBundledFile(_ url: URL) -> Bool {
            url.isFileURL && contentRoot.map {
                url.standardizedFileURL.pathComponents.starts(with: $0.pathComponents)
            } == true
        }
    }
}
