#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION="2.46.0"
SHA256="4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806"
TOOLS="$ROOT/DerivedData/Tools"
DESTINATION="$TOOLS/XcodeGen-$VERSION"
EXECUTABLE="$DESTINATION/bin/xcodegen"

# A cached copy is reused only when `--version` exits 0 and prints the pinned version.
if [[ -x "$EXECUTABLE" ]]; then
    status=0
    actual_version=$("$EXECUTABLE" --version 2>/dev/null) || status=$?
    if [[ $status -eq 0 && "$actual_version" == "Version: $VERSION" ]]; then
        echo "$EXECUTABLE"
        exit 0
    fi
    echo "Unexpected XcodeGen at $EXECUTABLE: exited $status and reported '$actual_version'; delete $DESTINATION to download it again." >&2
    exit 1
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
mv "$TEMPORARY/xcodegen" "$DESTINATION"
status=0
actual_version=$("$EXECUTABLE" --version 2>/dev/null) || status=$?
if [[ $status -ne 0 || "$actual_version" != "Version: $VERSION" ]]; then
    echo "Downloaded XcodeGen at $EXECUTABLE exited $status and reported '$actual_version'; expected 'Version: $VERSION'." >&2
    exit 1
fi
echo "$actual_version" >&2
echo "$EXECUTABLE"
