---
name: ios-release-gate
description: Validate native iOS release readiness across generated projects, real flows, privacy, accessibility, StoreKit, archives, exports, and support metadata
type: prompt
whenToUse: When preparing a release, reviewing release readiness, validating an archive or export, or checking App Store and purchase behavior
---

Read the root `AGENTS.md`, `.agents/knowledge/verification.md`, `docs/release-automation.md`, `Release/apps.json`, `Release/readiness.json`, and the relevant release scripts. Limit work to the requested apps unless an all-app gate is requested.

1. Preserve unrelated working-tree changes and record the initial state. Regenerate each target project with the repository's XcodeGen binary; do not hand-edit generated project files.
2. Run `python3 Release/validate_release.py --require-xcode` and investigate every failure relevant to the requested release. Do not hide unrelated existing failures; report them separately.
3. Build the actual Release scheme and exercise the real primary flow. Run existing tests only; do not create new test targets in apps that have none.
4. Verify required permission purpose strings, privacy manifests, data export, account-free core behavior, offline and error states, Dynamic Type, VoiceOver, and original/licensed assets.
5. For StoreKit, use real App Store Connect product identifiers only when they exist. Keep purchase actions unavailable otherwise. Check transaction verification, pending and cancelled states, restoration, entitlement changes, and paywall recovery without fake purchases.
6. For AI features, verify model-unavailable fallback, privacy copy, download consent and recovery, structured-output validation, and no unexpected cloud dependency.
7. Check `Release/version.py` and require `Release/activation_status.py --app <App>` with concrete evidence before external release. Use the Fastlane/GitHub pipeline in `docs/release-automation.md`; TestFlight upload skips tester distribution, and review submission requires an explicit processed build number.
8. Use `Release/archive.sh` or `bundle exec fastlane ios archive` only for authorized local archive/export work with the required signing inputs. Do not upload, submit, publish, register products, alter signing assets, or contact users without explicit authorization.
9. Review support and privacy pages against actual behavior. Remove temporary logs and outputs created solely for verification, and list retained artifacts explicitly.

Finish with a per-app pass/fail result, blocking issues, non-blocking issues, real-flow evidence, artifact paths, and confirmation that no external publication occurred.
