# iOS UI and interaction design

Use Apple's Human Interface Guidelines as the product-design authority and the Apple-exported SwiftUI Skills as the implementation authority. High-star UI repositories are references, not substitutes for native platform behavior.

## Design priorities

1. Make the primary task and navigation obvious. Reduce competing actions and avoid unnecessary custom navigation.
2. Prefer native SwiftUI controls, SF Symbols, semantic colors, system materials, safe areas, and familiar gestures. Customize only where it improves the product's identity or usability.
3. Establish a small set of reusable spacing, typography, color, and component patterns consistent with the target app's existing code. Do not build a separate design-system framework without a demonstrated need.
4. Design all states together: first run, loading, empty, partial content, errors, offline, permissions, cancellation, success, and recovery.
5. Keep destructive actions explicit and reversible where possible. Confirm destructive intent and support undo when appropriate.
6. Use animation to communicate hierarchy and state, not as decoration that delays the task. Honor Reduce Motion.

## Liquid Glass and newer SDKs

Liquid Glass is the Apple design system introduced with the 2025 platform releases. Use system materials and standard components before constructing custom glass effects. Maintain a coherent iOS 17 appearance through availability-gated enhancements; never raise the deployment target solely for a visual treatment.

References:

- [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/)
- [Get to know the new design system](https://developer.apple.com/videos/play/wwdc2025/356/)
- [Meet Liquid Glass](https://developer.apple.com/videos/play/wwdc2025/219/)
- [SF Symbols](https://developer.apple.com/sf-symbols/)

## Accessibility and adaptation

Every user-facing implementation must consider:

- Dynamic Type, including accessibility sizes, without clipped or overlapping essential content.
- VoiceOver labels, values, traits, hints, grouping, and navigation order. Hide decorative elements.
- Sufficient contrast, meaningful state beyond color alone, and Increase Contrast where relevant.
- Adequate hit targets and spacing; do not rely on precision gestures as the only route.
- Reduce Motion, Reduce Transparency, and differentiating without color where relevant.
- Keyboard, Switch Control, and Voice Control behavior for complex custom controls.
- Dark and light appearance, small and large screens, orientation and iPad layouts where supported.
- Localization, long strings, locale-aware formatting, and leading/trailing rather than left/right layout.

Use `app-resizability` for resizable-window and safe-area work. Test accessibility using actual rendered UI and assistive workflows; source inspection alone cannot prove accessibility quality.

## Visual verification

Use the official Xcode MCP and `device-interaction` after UI changes. Capture the UI hierarchy and screenshots, interact using accessibility or hierarchy evidence, and inspect the resulting state. Check clipping, overlap, truncation, contrast, unreadable text, wrong hit targets, and transitions. Verify representative Dynamic Type sizes and dark appearance, not only the default simulator screenshot.

Useful implementation references:

- [Apple SwiftUI tutorials](https://developer.apple.com/tutorials/swiftui)
- [SwiftUI documentation](https://developer.apple.com/documentation/swiftui)
- [Accessibility documentation](https://developer.apple.com/documentation/accessibility)
- [amosgyamfi/open-swiftui-animations](https://github.com/amosgyamfi/open-swiftui-animations) for original animation techniques; adapt rather than copying branded interfaces.
- [exyte/PopupView](https://github.com/exyte/PopupView) for evaluated SwiftUI popup needs; prefer native sheets/alerts when sufficient.
