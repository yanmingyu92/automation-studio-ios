---
name: ios-feature-delivery
description: Deliver complete native iOS features in this workspace from code discovery through UX states, persistence, privacy, XcodeGen, build, and real-flow verification
type: prompt
whenToUse: When implementing, changing, or reviewing a user-facing feature in FieldReport, BarbellLedger, DocKeeper, or Lanternfold
---

Read the root `AGENTS.md`, `.agents/knowledge/architecture.md`, and `.agents/knowledge/verification.md`. Identify the owning app and inspect its existing models, services, views, and project specification before editing.

1. Restate the user outcome and the real primary flow. Preserve the app's existing architecture and naming rather than introducing a generic template.
2. Use `swiftui-specialist` for SwiftUI work and the relevant Apple-exported Skill for App Intents, documents, resizability, performance, or security. For AI behavior, also use `apple-on-device-ai`.
3. Design the data flow and authoritative source of truth first. Keep SwiftData persistence, file formats, exports, and migrations intentional. Never replace working behavior with a demo, canned response, fake purchase, or simulated service.
4. Complete every relevant state: first run, loading, content, empty, permission denied, offline, cancellation, failure, retry, and recovery. Preserve core functionality without an account, backend, purchase, or AI model.
5. Apply `ios-ui-craft` to visible UI. Support Dynamic Type, VoiceOver, localization, safe areas, dark appearance, and reduced motion where relevant.
6. Keep secrets in user input or Keychain. Review dependency provenance, license, deployment compatibility, privacy behavior, and whether a system framework already solves the problem.
7. Do not add test targets or test files to an app that has none. Run existing tests when present, regenerate the project using the repository's XcodeGen binary, and build the actual scheme.
8. Exercise the real user flow through the official Xcode MCP and `device-interaction` when available. A successful build is not sufficient evidence for a UI feature.
9. Review the final diff and working tree. Remove temporary artifacts created during verification and leave unrelated user changes untouched.

Finish with concrete changes, verification evidence, and any unverified device, purchase, permission, or model-dependent behavior.
