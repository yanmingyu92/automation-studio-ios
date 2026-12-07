#!/bin/bash
# Prints the path of the pinned, checksum-verified XcodeGen under DerivedData/Tools,
# downloading it when the tool-managed copy there is missing or fails the version check.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION="2.46.0"
SHA256="4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806"
TOOLS="$ROOT/DerivedData/Tools"
DESTINATION="$TOOLS/XcodeGen-$VERSION"
EXECUTABLE="$DESTINATION/bin/xcodegen"

# Succeeds only when the XcodeGen at $1 exits 0 and its stdout is exactly the pinned
# version; otherwise names the path, exit status, stdout and stderr on stderr after the
# prefix in $2.
version_ok() {
    local status=0 actual_version errors error_file
    error_file=$(mktemp "${TMPDIR:-/tmp}/xcodegen-version.XXXXXX")
    actual_version=$("$1" --version 2>"$error_file") || status=$?
    errors=$(cat -- "$error_file")
    rm -f -- "$error_file"
    if [[ $status -ne 0 || "$actual_version" != "Version: $VERSION" ]]; then
        echo "$2 XcodeGen at $1 exited $status with stdout '$actual_version' and stderr '$errors'; expected exit 0 and stdout 'Version: $VERSION'." >&2
        return 1
    fi
}

# A cached copy is reused only when it passes the check. A failing one is replaced by a
# fresh download below; until that download is verified, the cached copy stays in place.
if [[ -e "$DESTINATION" ]]; then
    if [[ -x "$EXECUTABLE" ]] && version_ok "$EXECUTABLE" "Cached"; then
        echo "$EXECUTABLE"
        exit 0
    fi
    echo "Rejected the cached copy at $DESTINATION; downloading a fresh verified copy." >&2
fi

mkdir -p "$TOOLS"
TEMPORARY=$(mktemp -d "$TOOLS/.xcodegen.XXXXXX")
trap 'rm -rf "$TEMPORARY"' EXIT
ARCHIVE="$TEMPORARY/xcodegen.zip"
curl --fail --location --silent --show-error \
    "https://github.com/yonaskolb/XcodeGen/releases/download/$VERSION/xcodegen.zip" \
    --output "$ARCHIVE"
echo "$SHA256  $ARCHIVE" | shasum -a 256 -c - >&2
unzip -q "$ARCHIVE" -d "$TEMPORARY"
version_ok "$TEMPORARY/xcodegen/bin/xcodegen" "Downloaded"

# Swap the verified copy into place. `mv` into an existing directory moves the source
# inside it instead of replacing it, so every move below first requires its target to be
# absent. The rejected copy is parked in the temporary directory and removed with it only
# after the new copy is in place. If anything fails once it is parked, it goes back only
# into a cleared destination; otherwise the temporary directory is kept and its path is
# printed, so the previous copy is never lost or nested.
absent() {
    [[ ! -e "$1" && ! -L "$1" ]]
}

keep_previous() {
    trap - EXIT
    echo "The previous XcodeGen copy is kept at $PREVIOUS; move it back to $DESTINATION by hand or delete both to download again." >&2
    exit 1
}

PREVIOUS="$TEMPORARY/previous"
if ! absent "$DESTINATION"; then
    if ! mv "$DESTINATION" "$PREVIOUS" || ! absent "$DESTINATION"; then
        if ! absent "$PREVIOUS"; then
            keep_previous
        fi
        echo "Could not move the rejected XcodeGen out of $DESTINATION; it was left in place." >&2
        exit 1
    fi
fi
if absent "$DESTINATION" && mv "$TEMPORARY/xcodegen" "$DESTINATION" && [[ -x "$EXECUTABLE" ]]; then
    "$EXECUTABLE" --version >&2
    echo "$EXECUTABLE"
    exit 0
fi
echo "Could not move the verified XcodeGen into $DESTINATION." >&2
if absent "$PREVIOUS"; then
    exit 1
fi
if ! absent "$DESTINATION"; then
    rm -rf "$DESTINATION" || true
fi
if absent "$DESTINATION" && mv "$PREVIOUS" "$DESTINATION" && absent "$PREVIOUS"; then
    echo "Restored the previous copy at $DESTINATION." >&2
    exit 1
fi
keep_previous
