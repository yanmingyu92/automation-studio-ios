#!/bin/bash
# Local release channel: the only entry point the release role uses to reach Apple.
# Every command keeps the existing gates (validate_release.py, activation_status.py,
# explicit build numbers) because it only wraps the Fastlane lanes.
set -euo pipefail

source "$(dirname "$0")/local_env.sh"
cd "$RELEASE_ROOT"

usage() {
    cat >&2 <<'EOF'
Usage: Release/local_release.sh <command> <App> [build_number]

Read-only:
  readiness <App>          Print the activation report (exit 0 ready, 2 not ready)
  status <App>             Build processing and App Store review state
Local only:
  archive <App>            Signed archive and IPA, no upload
External (release role only, from a clean checkout of origin/main):
  metadata <App>           Push reviewed store metadata and screenshots, no submission
  beta <App>               Upload to TestFlight without tester distribution, then tag
  submit <App> <build>     Submit that processed build for App Store review
  prepare <App> <build>    Prepare that processed build for joint review in App Store Connect

Release scheduling after Apple approval follows RELEASE_AFTER_APPROVAL (default true).
EOF
    exit 64
}

[[ $# -ge 2 ]] || usage
command=$1
app=$2
build_number=${3:-}

python3 - "$app" <<'PY' || { echo "Unknown app: $app" >&2; exit 65; }
import json, sys
names = [entry["name"] for entry in json.load(open("Release/apps.json"))["apps"]]
sys.exit(0 if sys.argv[1] in names else 1)
PY

require_clean_main() {
    if [[ -n "$(git status --porcelain)" ]]; then
        echo "Release requires a clean working tree. Use a dedicated checkout; never discard someone's changes." >&2
        exit 70
    fi
    git fetch --quiet origin main
    if [[ "$(git rev-parse HEAD)" != "$(git rev-parse origin/main)" ]]; then
        echo "Release runs only from the current origin/main commit." >&2
        exit 70
    fi
}

lane() {
    bundle exec fastlane ios "$@"
}

case "$command" in
    readiness)
        exec python3 Release/activation_status.py --app "$app"
        ;;
    status)
        load_release_credentials
        lane review_status "app:$app"
        ;;
    archive)
        require_clean_main
        resolve_xcodegen
        load_release_credentials
        lane archive "app:$app"
        ;;
    metadata)
        require_clean_main
        resolve_xcodegen
        load_release_credentials
        lane metadata "app:$app"
        ;;
    beta)
        require_clean_main
        resolve_xcodegen
        load_release_credentials
        # The lane writes the remote-aware build number into Version.xcconfig for this
        # build only. It is recorded by the tag and release-metadata.json, not committed.
        restore() {
            git checkout --quiet -- "Apps/$app/Config/Version.xcconfig" "Apps/$app/$app.xcodeproj" || true
        }
        trap restore EXIT
        lane beta "app:$app"
        record="DerivedData/Exports/$app/release-metadata.json"
        tag=$(python3 - "$record" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
print(f"{data['app']}/{data['marketing_version']}-{data['build_number']}")
PY
)
        git tag --annotate "$tag" --message "TestFlight upload $tag" "$(git rev-parse HEAD)"
        git push --quiet origin "refs/tags/$tag"
        echo "Uploaded and tagged $tag. Wait for processing, then: Release/local_release.sh status $app"
        ;;
    submit|prepare)
        [[ "$build_number" =~ ^[1-9][0-9]*$ ]] || { echo "$command needs the exact processed build number." >&2; exit 64; }
        require_clean_main
        resolve_xcodegen
        load_release_credentials
        lane "${command}_review" "app:$app" "build_number:$build_number" \
            "release_after_approval:${RELEASE_AFTER_APPROVAL:-true}"
        ;;
    *)
        usage
        ;;
esac
