# Workspace conventions

## Applications

- `Apps/FieldReport`: offline field-inspection voice reports.
- `Apps/BarbellLedger`: private strength-training log with FitNotes CSV migration and an on-device AI Training Brief with computed fallback.
- `Apps/DocKeeper`: local document and warranty manager with optional Paperless-ngx sync.
- `Apps/Lanternfold`: ad-free daily logic puzzle game with on-device puzzle generation and a one-time unlock.

Each application is independent and owns only its directory. Use native Swift 6, SwiftUI, SwiftData where persistence is needed, async/await, StoreKit 2, and an iOS 17 minimum deployment target. Use an XcodeGen `project.yml` and keep the Xcode project generated. Do not add test targets or test files to a project that has none.

## Product requirements

- Core flows must work without an account or backend.
- Do not replace core product behavior with placeholders, simulated transcription, fake purchases, or hardcoded demo results.
- Use original names, icons, layouts, and code. Do not copy GPL/AGPL application code into closed-source products. Preserve MIT and other permissive-license notices.
- Handle permissions, offline states, empty states, errors, cancellation, data export, purchase restoration, Dynamic Type, and VoiceOver labels.
- Keep health, microphone, photo, document, and server data private by default. No third-party analytics or advertising SDKs.
- External model downloads and server connections must be explicit and recoverable. Secrets must come from user input or Keychain, never source control.
- Each app needs StoreKit 2 products appropriate to its pricing experiment, but purchases must remain unavailable until real App Store Connect products exist.

## Growth automation

- `Growth` contains public-data market intelligence and launch-experiment tooling only.
- Use public APIs and feeds with rate limits, caching, provenance, and UTC timestamps. Never fabricate reviews, survey respondents, installs, conversions, or revenue.
- Label inferred themes and synthetic copy as generated outputs, not customer evidence.
- Do not publish, upload, spend advertising money, or contact users automatically. External activation requires explicit credentials and authorization.

## Verification

- Run XcodeGen and available syntax/static checks after changes.
- When full Xcode is available, build every app for an iOS simulator and exercise its real primary flow.
- Do not create README files, research reports, logs, or generated output in source directories. Growth output belongs under ignored `Growth/Output`.

## Release automation

- Follow `docs/release-automation.md` for versions, evidence, signing, TestFlight, review submission, and recovery.
- Keep app versions in `Apps/<App>/Config/Version.xcconfig`; never use `agvtool` or edit generated projects for version bumps.
- `Release/validate_release.py` is only a static gate. External release also requires verified evidence in `Release/readiness.json` and a passing `Release/activation_status.py --app <App>` report.
- PR CI has no release credentials. Release workflows run only from `main`, require the protected `appstore-release` Environment, use Match read-only, and default to TestFlight upload without tester distribution.
- Review submission requires an explicit processed build number. Public release after Apple approval is opt-in. Never fabricate readiness evidence, metadata, or screenshots.

## Agent team and project knowledge

- Work and reason in English; respond to the user in Chinese.
- `.agents/skills` contains project workflows plus authoritative Skills exported from the installed Xcode. Use `swiftui-specialist`, `app-intents-specialist`, and their SDK 27 companions instead of relying on remembered API behavior.
- Use `ios-feature-delivery` for user-facing features, `apple-on-device-ai` for intelligence, `ios-ui-craft` for interface work, and `ios-release-gate` for release readiness.
- `.agents/agents` defines focused roles: `ios-architect`, `swiftui-engineer`, `apple-ai-engineer`, `ios-device-qa`, `ios-reviewer`, and `ios-release-engineer`.
- Delegate substantial independent or multi-part tasks to those roles when useful. Do not spawn agents for trivial work, duplicate an active agent's scope, or allow nested delegation. The main agent remains responsible for integration and final verification.
- `.agents/knowledge` contains the workspace architecture, Apple AI selection guide, UI/UX standards, evaluated repositories, and verification commands. Read the relevant guide before substantial work and refresh volatile API details from official sources.

## MCP

- `.kimi-code/mcp.json` configures Apple's official Xcode bridge and GitHub's official remote server for new Kimi Code sessions.
- Prefer the `xcode` MCP for Xcode builds, previews, and device verification when available. Keep Xcode running and allow external-agent access when prompted.
- Use GitHub MCP or `gh` for repository context. External writes, publication, uploads, and repository changes require explicit user authorization. Never store tokens in the repository.
- If an MCP is unavailable, use the documented local toolchain and report the limitation; do not silently skip required real-flow verification.
