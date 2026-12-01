---
name: ios-ui-craft
description: Create original production iOS interfaces following Apple HIG, SwiftUI, Liquid Glass, accessibility, localization, and device-verification practices
type: prompt
whenToUse: When designing, implementing, or reviewing app navigation, screens, components, interaction, animation, visual hierarchy, or accessibility
---

Read `.agents/knowledge/design.md`, the root `AGENTS.md`, and the target app's existing views and assets. Use `swiftui-specialist` for implementation and `swiftui-whats-new-27` for new SDK APIs.

1. Start with the user's task and information hierarchy, not decorative effects. Preserve familiar native navigation and make the primary action clear.
2. Prefer native SwiftUI controls, SF Symbols, system materials, semantic colors, and platform spacing. Create original layouts and assets; do not copy another app's design or GPL/AGPL source into a closed-source product.
3. Treat Liquid Glass and SDK 27 APIs as progressive enhancements. Maintain a coherent iOS 17 fallback and do not raise the app's deployment target for visual effects.
4. Verify layout at small and large sizes, portrait and landscape where supported, iPad when targeted, dark and light appearance, increased contrast, Reduce Motion, and Dynamic Type including accessibility sizes.
5. Provide meaningful VoiceOver labels, values, hints, traits, and ordering. Decorative content must be hidden. Keep controls keyboard and Switch Control reachable where applicable and maintain adequate touch targets.
6. Localize user-facing strings, use formatters for values and dates, support RTL-safe leading/trailing layout, and avoid truncating essential content. Respect safe areas and keyboard avoidance.
7. Use animation to explain state and spatial changes, not to delay tasks. Honor Reduce Motion and avoid uncontrolled repeating effects.
8. Build and inspect the real UI using `device-interaction`: capture screenshots and hierarchy, interact with controls, and check clipping, overlap, contrast, readability, and state transitions. Do not declare visual quality from source code alone.

Finish with the design rationale, accessibility coverage, device evidence, and any appearance or interaction still unverified.
