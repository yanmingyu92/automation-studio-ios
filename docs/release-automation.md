# iOS release automation

This repository uses independent app versions, evidence-backed release gates, Fastlane, and GitHub Actions. Compilation alone never makes an app eligible for App Store upload.

## Components

- `Apps/<App>/Config/Version.xcconfig`: the only source of `MARKETING_VERSION` and the local `CURRENT_PROJECT_VERSION` floor.
- `Release/version.py`: validates and updates versions without editing generated Xcode projects.
- `Release/validate_release.py`: local static checks; `--app` limits the report to one app.
- `Release/readiness.json`: manually recorded external and real-device evidence. Every entry starts unverified.
- `Release/activation_status.py`: fails with exit code 2 until every required check has evidence.
- `fastlane/Fastfile`: validation, local signed archive, TestFlight upload, and App Store review submission.
- `.github/workflows/ios-ci.yml`: secret-free static and simulator Release builds.
- `.github/workflows/ios-release.yml`: manually authorized TestFlight and review-submission jobs.
- `Release/install_xcodegen.sh`: downloads XcodeGen 2.46.0 and verifies its release SHA-256 before use.

### Generator setup

Every app's `project.yml` sets `options.settingPresets: none`, so a generated project contains only the settings declared in `project.yml` and the xcconfig files. The output therefore does not depend on whether the XcodeGen binary can find its bundled `SettingPresets` directory, and the verified download from `Release/install_xcodegen.sh`, a workspace copy at `.tools/XcodeGen`, or an explicit `XCODEGEN_PATH` all regenerate the committed `project.pbxproj` byte for byte. `resolve_xcodegen` in `Release/local_env.sh` uses `XCODEGEN_PATH`, then `.tools/XcodeGen`, then the verified download. A candidate is accepted only when `xcodegen --version` exits 0 and prints exactly `Version: 2.46.0`; matching output with a non-zero exit is a rejection, and every rejection names the path, the exit status, and what the command printed to stdout and stderr. A relative `XCODEGEN_PATH` is read from the directory where `local_env.sh` was sourced, and the chosen binary is exported as an absolute, physically resolved path. A set `XCODEGEN_PATH` that is not an executable file or fails the version check is an error, not a reason to fall back. A `.tools/XcodeGen` copy that fails the check is rejected and resolution falls through to the verified download. `Release/install_xcodegen.sh` applies the same check to its cached copy in `DerivedData/Tools/XcodeGen-2.46.0`; a cached copy that fails is reported and replaced by a fresh download, which is checksum-verified and version-checked in a temporary directory before it is swapped into place, so a failed download leaves the old copy untouched; each move first requires its target to be absent, so nothing is ever moved inside a leftover directory. If moving the verified copy into place fails, the previous copy is put back only into a cleared destination; if the destination cannot be cleared or the restore fails, the temporary directory is kept and the script prints the previous copy's path. Every such failure exits non-zero. All cache changes happen under a lock directory, `DerivedData/Tools/.XcodeGen-2.46.0.lock`, so concurrent installs in one checkout run one at a time. After taking the lock an install checks the cache again and reuses a valid copy that another install just finished. The lock records the holder's PID and process start time. Only its holder removes it on exit, including after Ctrl-C or `kill`. A lock whose recorded process is no longer running, including one whose PID was reused by another process, is treated as stale and removed automatically under a short-lived guard directory. So is a lock with no owner record that is more than a minute old. A live holder is waited for up to `XCODEGEN_LOCK_TIMEOUT` seconds (default 600); after that the install fails without touching the cache, and `ci_local.sh` exits 69. A fresh download that fails is an error. The script only ever replaces that tool-managed directory, never `XCODEGEN_PATH` or `.tools/XcodeGen`. `Release/ci_local.sh` then exits 69 before its first step and, with `--post-status`, records a `local-ci` failure. Keep `settingPresets: none` in new apps; add a needed build setting to `project.yml` explicitly instead of relying on presets.

Ruby 3.4 and the dependencies in `Gemfile.lock` are the supported Fastlane toolchain. CI uses the Xcode 26.6 installation in the `macos-26` runner image. Local verification can use a newer compatible Xcode, but any SDK-specific difference must be reported.

## Version workflow

Each app has an independent three-part marketing version and positive integer build number. Do not put either setting back into `project.yml` or a generated `.xcodeproj`.

```bash
python3 Release/version.py all check
python3 Release/version.py FieldReport show --json
python3 Release/version.py FieldReport bump patch --dry-run
python3 Release/version.py FieldReport bump patch
python3 Release/version.py FieldReport bump minor
python3 Release/version.py FieldReport bump major
python3 Release/version.py FieldReport bump build
```

A marketing-version bump also increments the local build number. Build numbers must never move backwards. Commit the `Version.xcconfig` change and regenerate the project before starting a release.

Fastlane calculates the CI build number as:

```text
max(local build, latest TestFlight build across this app's version history) + 1
```

The CI-only build-number change is not pushed back to `main`. After a successful TestFlight upload, the workflow can push an annotated tag named `<App>/<marketing>-<build>`, pointing to the exact source commit. The artifact's `release-metadata.json` records the same source commit and build number. The local build floor may therefore lag App Store Connect; this is intentional and the next remote query prevents reuse.

## Readiness evidence

Run the report at any time:

```bash
python3 Release/activation_status.py
python3 Release/activation_status.py --app FieldReport
```

A ready app needs all of the following:

1. Static release validation passes.
2. A real App Store Connect app, bundle ID, Apple app ID, agreements, tax, and banking configuration exist.
3. `Release/apps.json` contains the real store, support, and privacy URLs.
4. Support and privacy pages have been opened and checked over public HTTPS.
5. Every real in-app purchase product is configured and reviewed, and Sandbox purchase/restoration is verified.
6. Store metadata, privacy answers, age rating, release notes, and real screenshots are reviewed.
7. Every app-specific physical-device and external-service requirement has evidence.

After actually completing a check, update its entry in `Release/readiness.json`:

```json
"storekit_sandbox": {
  "verified": true,
  "verified_at": "2026-11-17T15:00:00Z",
  "evidence": "Sandbox account and all three products purchased, cancelled, restored, and checked on iPhone device run dated 2026-11-17"
}
```

Use an ISO 8601 timestamp with a timezone and a concrete observation or artifact reference. Do not mark checks verified from a simulator build, a static code inspection, or an assumption. The script validates evidence shape, not its truth; reviewers remain responsible for the underlying evidence.

## One-time Apple and GitHub setup

These steps require the account holder's explicit authorization. They are not performed by CI.

1. Create the four App Store Connect app records and all in-app purchase products.
2. Verify agreements, tax, banking, privacy declarations, and export-compliance answers.
3. Create an App Store Connect API key with sufficient permission to upload builds and submit reviewed metadata. Store the raw `.p8` content only in the GitHub secret; never write it into this repository.
4. Initialize Fastlane Match manually in a separate encrypted private signing store for all four bundle identifiers. Do not run `match nuke`.
5. Configure a GitHub Environment named `appstore-release` with required reviewers.

Environment variables:

| Name | Kind |
| --- | --- |
| `DEVELOPMENT_TEAM` | GitHub Environment variable |
| `MATCH_GIT_URL` | GitHub Environment variable |
| `APP_STORE_CONNECT_API_KEY_ID` | Secret |
| `APP_STORE_CONNECT_API_ISSUER_ID` | Secret |
| `APP_STORE_CONNECT_API_KEY` | Secret containing raw multiline `.p8` content |
| `MATCH_PASSWORD` | Secret |
| `MATCH_GIT_BASIC_AUTHORIZATION` | Secret used by Match to read its private Git store |

CI always calls Match in `readonly: true`. Certificate creation, revocation, device registration, and provisioning repair require a separate authorized local operation. Do not enable `-allowProvisioningUpdates` in these workflows.

Install and check the local Ruby toolchain:

```bash
bundle install
bundle exec fastlane ios versions
bundle exec fastlane ios validate app:FieldReport
```

## Local release channel

This is the active channel. The owner authorized the release role to upload, submit, and release from the owner's Mac without a per-release approval, within the gates below. The GitHub `iOS Release` workflow and its Match setup remain documented here but are not configured.

`Release/local_release.sh` is the only entry point. It wraps the same Fastlane lanes, so readiness, static validation, the clean-tree rule, and the explicit build number all still apply.

```bash
Release/local_release.sh readiness Lanternfold     # exit 0 only when ready
Release/local_release.sh archive Lanternfold       # signed IPA, no upload
Release/local_release.sh metadata Lanternfold      # reviewed listing text and screenshots
Release/local_release.sh beta Lanternfold          # TestFlight upload, then tag
Release/local_release.sh status Lanternfold        # processing and review state
Release/local_release.sh prepare Lanternfold 7     # prepare build 7 for joint app and IAP review
Release/local_release.sh submit MothAndTide 5      # review submission for an app without IAP
```

- **Checkout.** `archive`, `metadata`, `beta`, `prepare`, and `submit` refuse to run unless the tree is clean and `HEAD` is the current `origin/main`. Use a dedicated worktree; never discard someone's changes to satisfy this.
- **Credentials.** The App Store Connect key is the single `AuthKey_<id>.p8` in `~/.appstoreconnect/private_keys`. The issuer ID and team ID are login-Keychain items `automation-studio-asc-issuer-id` and `automation-studio-development-team`, added once by the account holder with `security add-generic-password -a "$USER" -s <item> -w`. None of these enter the repository, an issue, or a log.
- **Signing.** `RELEASE_SIGNING=automatic` uses Xcode cloud-managed signing with the account signed in on this Mac and `-allowProvisioningUpdates`. Match is not used. The channel never registers devices and never creates or revokes certificates by hand.
- **Build numbers.** `beta` computes the next build from TestFlight, uses it for that build only, restores `Version.xcconfig`, and pushes the tag `<App>/<marketing>-<build>`. `DerivedData/Exports/<App>/release-metadata.json` records the commit and build.
- **Public release.** `prepare` and `submit` set release after approval unless `RELEASE_AFTER_APPROVAL=false` is set. Check the selected release mode in the joint draft before submitting in App Store Connect. Apple approval is external; `status` reports it and never assumes it.
- **Toolchain.** Homebrew Ruby and a bundle under `~/.bundle/automation-studio-ios`; `Release/local_env.sh` sets both and opts out of Fastlane usage reporting.

### Merge gate without hosted CI

Hosted runners do not start for this account, so the `iOS CI` workflow cannot gate merges. `Release/ci_local.sh` runs the same steps locally: version checks, static validation, project regeneration with a staleness check, and an unsigned simulator Release build per app. With `--post-status` it records the `local-ci` commit status, including a failure when the pinned XcodeGen cannot be resolved; in that case it stops before any other step and exits 69.

`main` is protected: changes arrive by pull request, and the head commit needs passing `local-ci`, `review`, and `qa` statuses, recorded with `Release/set_status.sh` by the role that did the work. Each status describes one commit and does not carry over to a later push. Every role acts under the owner's GitHub identity, so this separation is a team rule that GitHub cannot enforce; see `.agents/knowledge/bot-team.md`.

## Normal release process

### 1. Integrate and check

Merge the reviewed source and version changes to `main`. The `iOS CI` workflow regenerates each project, rejects stale generated projects, runs static checks, and builds every app for a simulator without signing.

A signed local archive without upload is available after credentials and signing assets are configured:

```bash
bundle exec fastlane ios archive app:FieldReport
```

The release lanes require a clean working tree. Existing unrelated uncommitted changes must not be discarded to satisfy this requirement.

### 2. Upload to TestFlight

Run the `iOS Release` workflow from `main` with:

- `app`: one app or `all`.
- `stage`: `beta`.
- `create_tag`: normally `true`.
- `release_after_approval`: irrelevant for beta.

Equivalent local command for one ready app:

```bash
bundle exec fastlane ios beta app:FieldReport
```

The job checks readiness before using credentials, builds a signed archive and IPA, uploads to TestFlight, and deliberately skips tester distribution and notification. It retains artifacts for 14 days. With `app=all`, app jobs have fail-fast disabled and independent per-app concurrency locks: an unready app fails without blocking another ready app, and no app can run two releases concurrently.

Review the processed build in App Store Connect and perform any remaining real Sandbox/device checks before review submission.

### 3. Submit for App Store review

Store reviewed Fastlane Deliver metadata under `Release/metadata/<App>/` and real screenshots under `Release/screenshots/<App>/`. The lane refuses missing directories and never generates substitutes.

For a first In-App Purchase declared in `Release/apps.json` with `first_iap_review_product_id`, run `Release/local_release.sh prepare <App> <build>` after the build processes. The lane checks readiness, the exact product state and the exact valid build, uploads the reviewed listing and screenshots, runs the metadata precheck, and selects the build in App Store Connect. In App Store Connect, verify the selected build and release mode, then use **Add for Review** to put the app version and its first In-App Purchase in the same draft. Submit that draft through App Store Connect. Apple's [first In-App Purchase submission instructions](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase) describe this flow.

The API-key metadata precheck covers listing metadata. In-App Purchase configuration and Sandbox verification remain required by repository readiness.

For an app without a pending first In-App Purchase declared for joint review, use `Release/local_release.sh submit <App> <build>` or the workflow below.

Run `iOS Release` with one selected app (`all` is rejected for this stage) and:

- `stage`: `submit_review`.
- `build_number`: the exact processed build for this app to submit; this is mandatory.
- `release_after_approval`: `false` for manual public release, or `true` only when automatic public release after Apple approval is explicitly intended.

Equivalent command:

```bash
bundle exec fastlane ios submit_review \
  app:MothAndTide \
  build_number:42 \
  release_after_approval:false
```

This uses the existing App Store Connect build and does not upload another binary. Apple approval is still external and is never reported as complete merely because submission succeeded.

## Failure recovery

- **Readiness fails:** no credentials, archive upload, tag, or review submission should occur. Complete the listed evidence; do not bypass the gate.
- **Archive or upload fails:** no tag is pushed. Diagnose the Fastlane/Xcode output and rerun after correction. A new remote-aware build number prevents duplicates.
- **Upload succeeds but tagging fails:** inspect App Store Connect before retrying. Do not assume the build was absent. Preserve its metadata and create the intended tag only after confirming the uploaded build.
- **TestFlight processing is incomplete:** wait for the exact build to process; do not submit an implicit latest build.
- **Metadata or review submission fails:** no new binary is created. Correct the reviewed metadata or App Store Connect configuration and rerun with the same explicit build number.
- **Main moved after checkout:** the tag still identifies the exact source used for the build. Do not rebase or rewrite it to make history look cleaner.

## Update policy

Pin and review updates to Fastlane, Ruby, XcodeGen, runner images, Xcode, and GitHub Actions. Re-run static checks and all four simulator Release builds after updates. Do not auto-update dependencies during a release. No workflow or release command creates in-app products, changes prices, distributes to testers, contacts users, spends money, or answers App Review.
