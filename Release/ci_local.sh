#!/bin/bash
# Local equivalent of the iOS CI workflow, for when hosted runners are unavailable.
# Runs the same static checks and unsigned simulator Release builds, and can record
# the result as the `local-ci` commit status that branch protection requires.
set -uo pipefail

source "$(dirname "$0")/local_env.sh"
cd "$RELEASE_ROOT"

post_status=false
apps=()
for argument in "$@"; do
    case "$argument" in
        --post-status) post_status=true ;;
        -h|--help)
            echo "Usage: Release/ci_local.sh [--post-status] [App ...]" >&2
            exit 64
            ;;
        *) apps+=("$argument") ;;
    esac
done
if [[ ${#apps[@]} -eq 0 ]]; then
    apps=(FieldReport BarbellLedger DocKeeper Lanternfold MothAndTide)
fi

failures=()
step() {
    local label=$1
    shift
    echo "==> $label"
    if ! "$@"; then
        failures+=("$label")
    fi
}

if [[ "$post_status" == true && -n "$(git status --porcelain)" ]]; then
    echo "--post-status needs a clean tree: the status must describe the commit exactly." >&2
    exit 70
fi

if ! resolve_xcodegen; then
    echo "LOCAL CI FAILED: XcodeGen setup" >&2
    if [[ "$post_status" == true ]]; then
        Release/set_status.sh local-ci failure "Failed: XcodeGen setup (pinned $XCODEGEN_VERSION not resolved)"
    fi
    exit 69
fi
step "versions" python3 Release/version.py all check
step "static validation" python3 Release/validate_release.py --require-xcode
step "fastlane configuration" bundle exec fastlane ios versions

for app in "${apps[@]}"; do
    # Paths travel as arguments, never inside the command string, so quotes, spaces and $
    # in the app or XcodeGen path cannot change the command.
    step "$app: generate" bash -c 'cd "Apps/$1" && "$2" generate >/dev/null' _ "$app" "$XCODEGEN_PATH"
    step "$app: generated project is current" \
        git diff --exit-code --quiet -- "Apps/$app/$app.xcodeproj/project.pbxproj"
    step "$app: simulator Release build" xcodebuild \
        -quiet \
        -project "Apps/$app/$app.xcodeproj" \
        -scheme "$app" \
        -configuration Release \
        -destination "generic/platform=iOS Simulator" \
        -derivedDataPath "DerivedData/CI/$app" \
        CODE_SIGNING_ALLOWED=NO \
        build
done

if [[ ${#failures[@]} -eq 0 ]]; then
    state=success
    description="Static checks and ${#apps[@]} simulator builds passed"
    echo "LOCAL CI PASSED"
else
    state=failure
    description="Failed: $(IFS=', '; echo "${failures[*]}")"
    echo "LOCAL CI FAILED: ${failures[*]}" >&2
fi

if [[ "$post_status" == true ]]; then
    Release/set_status.sh local-ci "$state" "$description"
fi
[[ "$state" == success ]]
