#!/bin/bash
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION="2.46.0"
SHA256="4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806"
TOOLS="$ROOT/DerivedData/Tools"
DESTINATION="$TOOLS/XcodeGen-$VERSION"
EXECUTABLE="$DESTINATION/bin/xcodegen"

if [[ -x "$EXECUTABLE" ]]; then
    actual_version=$("$EXECUTABLE" --version)
    if [[ "$actual_version" == "Version: $VERSION" ]]; then
        echo "$EXECUTABLE"
        exit 0
    fi
    echo "Unexpected XcodeGen at $EXECUTABLE: $actual_version" >&2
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
"$EXECUTABLE" --version >&2
echo "$EXECUTABLE"
