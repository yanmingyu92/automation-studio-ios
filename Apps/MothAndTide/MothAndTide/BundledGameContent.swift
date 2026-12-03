import Foundation
import WebKit

/// Loads the offline entry page and limits its WebKit bridge to bundled files.
struct BundledGameContent {
    private let entryPage = Bundle.main.url(
        forResource: "index", withExtension: "html", subdirectory: "Web"
    )

    func contains(_ url: URL) -> Bool {
        guard url.isFileURL, let entryPage else { return false }
        let root = entryPage.deletingLastPathComponent().standardizedFileURL
        return url.standardizedFileURL.pathComponents.starts(with: root.pathComponents)
    }

    @MainActor
    func load(in webView: WKWebView) {
        guard let entryPage else {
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

        webView.loadFileURL(entryPage, allowingReadAccessTo: entryPage.deletingLastPathComponent())
    }
}
