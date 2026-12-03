import UIKit

/// Maps the iOS Dynamic Type setting to CSS variables used by the bundled game.
/// `--type` scales reading text and controls; `--type-display` scales the large
/// display titles more gently so they stay inside their artwork frames.
struct TextScale {
    /// Ratio of the body text size to its size at the default (Large) setting.
    let text: Double
    let display: Double

    /// Text keeps growing through the accessibility sizes up to 2.2× (AX5 body
    /// text would be about 3.1×, which leaves fewer than ten characters per line
    /// on a phone in this layout).
    static let maximumText = 2.2
    static let maximumDisplay = 1.3
    /// From this scale (the accessibility sizes) the page switches to a reflowing layout.
    static let largeLayoutThreshold = 1.3

    init(category: UIContentSizeCategory) {
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        let body = UIFontMetrics(forTextStyle: .body).scaledValue(for: 17, compatibleWith: traits) / 17
        text = min(body, Self.maximumText)
        display = min(body, Self.maximumDisplay)
    }

    @MainActor
    static func current() -> TextScale {
        TextScale(category: UIApplication.shared.preferredContentSizeCategory)
    }

    var script: String {
        let textValue = String(format: "%.3f", text)
        let displayValue = String(format: "%.3f", display)
        let layout = text >= Self.largeLayoutThreshold ? "large" : "standard"
        return """
            (() => {
              const apply = () => {
                const root = document.documentElement;
                if (!root) return false;
                root.style.setProperty('--type', '\(textValue)');
                root.style.setProperty('--type-display', '\(displayValue)');
                root.dataset.textScale = '\(textValue)';
                root.dataset.textSize = '\(layout)';
                return true;
              };
              if (!apply()) document.addEventListener('readystatechange', apply, { once: true });
            })();
            """
    }
}
