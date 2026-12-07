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

# Succeeds only when the XcodeGen at $1 exits 0 and prints the pinned version; otherwise
# names the path, exit status and output on stderr after the prefix in $2.
version_ok() {
    local status=0 actual_version
    actual_version=$("$1" --version 2>/dev/null) || status=$?
    if [[ $status -ne 0 || "$actual_version" != "Version: $VERSION" ]]; then
        echo "$2 XcodeGen at $1 exited $status and reported '$actual_version'; expected exit 0 and 'Version: $VERSION'." >&2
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

# Swap the verified copy into place; the rejected one is removed with the temporary directory.
if [[ -e "$DESTINATION" ]]; then
    mv "$DESTINATION" "$TEMPORARY/rejected"
fi
mv "$TEMPORARY/xcodegen" "$DESTINATION"
"$EXECUTABLE" --version >&2
echo "$EXECUTABLE"
