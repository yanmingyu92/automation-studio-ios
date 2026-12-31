# iOS tooling and verification

## Project MCP servers

Project configuration lives in `.kimi-code/mcp.json` and is loaded by new Kimi Code sessions after workspace trust is approved.

### Xcode

The `xcode` server uses Apple's official Xcode 27 bridge:

```sh
xcrun mcpbridge
```

Keep Xcode running, select the intended Xcode with `xcode-select`, and allow external agents in Xcode settings when prompted. The bridge exposes the tools supported by the installed Xcode; discover actual tool names rather than inventing them. Use it for project inspection, builds, previews, simulator/device interaction, and tests where supported.

Apple reference: [Giving external agents access to Xcode](https://developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode).

The Apple-exported `device-interaction` Skill defines the session lifecycle and interaction workflow. Start a workspace session early, install and run after changes, observe screenshots and hierarchy while interacting, and close the session when finished. Prefer UI hierarchy hit points over screenshot-estimated coordinates.

If a workspace-backed session stalls during workspace enumeration but permissions and the MCP service are healthy, build for a specific temporary simulator, install and launch that build, then use Apple's documented `DeviceInteractionStartSession` for the already-installed app. This fallback still uses Xcode MCP for screenshots, hierarchy, and interactions; report that the workspace-backed session was not verified. Close every session when finished.

### GitHub

The `github` server uses GitHub's official remote MCP endpoint and OAuth. Authenticate interactively in Kimi Code with `/mcp-config login github`, then inspect `/mcp`. Never put a GitHub token in the repository.

Use GitHub MCP for repository context only when needed. The authenticated `gh` CLI is an acceptable fallback. Do not create issues, merge or push changes, alter repository settings, or perform other external writes without explicit user authorization.

GitHub references: [Official MCP setup](https://docs.github.com/en/copilot/how-tos/copilot-in-your-ide/customize-copilot/extend-copilot-with-tools-and-context/set-up-the-github-mcp-server) and [github/github-mcp-server](https://github.com/github/github-mcp-server).

### Optional MobileBuildMCP

[getsentry/MobileBuildMCP](https://github.com/getsentry/MobileBuildMCP), formerly XcodeBuildMCP, is an optional third-party CLI/MCP supplement for structured build and simulator workflows. It is not enabled by default because Apple's official bridge is already available. Review its current documentation and telemetry opt-out before adoption; do not run overlapping build services without a concrete need.

## Standard local checks

Set the app name to `FieldReport`, `BarbellLedger`, `DocKeeper`, or `Lanternfold`:

`resolve_xcodegen` uses `XCODEGEN_PATH`, then this checkout's `.tools/XcodeGen` (copy the main checkout's `.tools/XcodeGen` into a worktree to reuse it), then the checksum-verified download. A candidate counts only when `--version` exits 0 and prints exactly `Version: 2.46.0`; an explicit `XCODEGEN_PATH` that fails is an error, a `.tools/XcodeGen` copy that fails or is not executable falls through to the download, and a cached download that fails stops with an error that says how to clear the cache. See "Generator setup" in `docs/release-automation.md`.

```sh
APP=FieldReport
# Run from the repository root. `local_env.sh` is a Bash file, so run it in Bash even from zsh;
# generation runs only when the pinned XcodeGen 2.46.0 resolved.
bash -c 'source Release/local_env.sh && resolve_xcodegen && cd "Apps/$1" && "$XCODEGEN_PATH" generate' _ "$APP"
```

Build the actual scheme for a simulator without signing:

```sh
xcodebuild \
  -project "Apps/$APP/$APP.xcodeproj" \
  -scheme "$APP" \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "DerivedData/AgentBuild/$APP" \
  CODE_SIGNING_ALLOWED=NO \
  build
```

This command proves compilation, not runtime behavior. Use Xcode MCP or an explicit simulator/device workflow to launch and exercise the real primary flow. Run existing tests when the app already has them; do not create new test targets or files where none exist.

Run repository release validation:

```sh
python3 Release/validate_release.py --require-xcode
```

Use `Release/archive.sh` only for authorized local archive/export work. Review its signing and provisioning requirements first.

For repeatable releases, follow `docs/release-automation.md`. Keep versions in `Apps/<App>/Config/Version.xcconfig` and manage them with `Release/version.py`; never run `agvtool` against generated projects. Static checks do not prove external readiness: record real evidence in `Release/readiness.json` and require `python3 Release/activation_status.py --app <App>` to pass before upload.

Use `bundle exec fastlane ios archive app:<App>` for an authorized signed local archive, `ios beta` for TestFlight upload without tester distribution, and `ios submit_review` with an explicit processed build number for App Store review. GitHub release workflows require `main` and the protected `appstore-release` Environment. Public release after approval is opt-in. Never fabricate evidence, metadata, or screenshots.

## Apple-exported Skills

Skills exported from the installed Xcode live under `.agents/skills` in the owner's checkout. They are Apple's text and are git-ignored rather than redistributed, so a fresh clone or worktree does not contain them; on the owner's Mac they are also linked into the user-level skill directories so every worktree can load them. They contain authoritative Apple references for SwiftUI, App Intents, device interaction, performance, security, documents, resizability, and tests. After an Xcode update, export to a temporary directory under `DerivedData`, inspect differences, and deliberately update project copies rather than blindly replacing local adaptations.

Example export:

```sh
xcrun agent skills export "$PWD/DerivedData/AgentSkillsReview"
```

## Completion evidence

Before declaring a feature complete:

1. Inspect the final diff and ensure only intended files changed.
2. Regenerate the affected project and build the actual scheme.
3. Exercise the real user flow, including relevant failure and recovery states.
4. For AI, test both available and unavailable-model behavior; use supported physical hardware when simulator capability is uncertain.
5. Run existing tests and release checks that cover the change.
6. Check `git status` and remove temporary artifacts created by the verification run.
7. State any remaining device, purchase, permission, model, or external-service verification gap plainly.

Generated build artifacts belong under ignored `DerivedData`. Do not place logs, research reports, or generated output in app source directories.
