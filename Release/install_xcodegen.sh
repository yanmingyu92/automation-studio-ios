#!/bin/bash
# Prints the path of the pinned, checksum-verified XcodeGen under DerivedData/Tools,
# downloading it only when no cached copy exists. A cached copy that fails the version
# check stops with an error; this script never deletes, replaces or re-downloads it.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
VERSION="2.46.0"
SHA256="4d9e34b62172d645eed6457cac13fc222569974098ef4ee9c3368bedf0196806"
TOOLS="$ROOT/DerivedData/Tools"
DESTINATION="$TOOLS/XcodeGen-$VERSION"
EXECUTABLE="$DESTINATION/bin/xcodegen"
# The hint always names the cache entry itself, never a resolved target: `rm -rf` on a
# path whose last component is a symlink removes only the link, and it does not follow
# links inside a directory, so the command cannot reach a directory the cache points to.
# The path is shell-quoted as one argument, so it is safe to copy even when the checkout
# path contains spaces, quotes or $.
CLEAR_HINT="To clear the cache, run: rm -rf -- $(printf '%q' "$DESTINATION")"
if [[ -L "$DESTINATION" ]]; then
    CLEAR_HINT+="
$DESTINATION is a symlink to $(readlink -- "$DESTINATION"); this removes only the link, not the directory it points to."
fi
CLEAR_HINT+="
Then rerun the command that failed; it downloads and verifies a fresh copy."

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

if [[ -e "$DESTINATION" || -L "$DESTINATION" ]]; then
    if [[ ! -f "$EXECUTABLE" || ! -x "$EXECUTABLE" ]]; then
        echo "Cached XcodeGen at $DESTINATION has no executable bin/xcodegen; it was left untouched. $CLEAR_HINT" >&2
        exit 1
    fi
    if ! version_ok "$EXECUTABLE" "Cached"; then
        echo "The cached copy was left untouched. $CLEAR_HINT" >&2
        exit 1
    fi
    echo "$EXECUTABLE"
    exit 0
fi

# No cached copy: download, verify the checksum and the version in a temporary directory,
# and only then move the verified copy into place. A download that fails any check is
# removed with the temporary directory, so it never becomes the cache.
mkdir -p "$TOOLS"
TEMPORARY=$(mktemp -d "$TOOLS/.xcodegen.XXXXXX")
trap 'rm -rf "$TEMPORARY"' EXIT
ARCHIVE="$TEMPORARY/xcodegen.zip"
download_failed() {
    echo "$1 Nothing was cached and the temporary download was discarded. Rerun the command that failed to retry the download; if it keeps failing, check the network connection or proxy." >&2
    exit 1
}
curl --fail --location --silent --show-error \
    "https://github.com/yonaskolb/XcodeGen/releases/download/$VERSION/xcodegen.zip" \
    --output "$ARCHIVE" || download_failed "Downloading XcodeGen $VERSION failed."
echo "$SHA256  $ARCHIVE" | shasum -a 256 -c - >&2 ||
    download_failed "The downloaded archive does not match the pinned SHA-256 $SHA256."
unzip -q "$ARCHIVE" -d "$TEMPORARY" || download_failed "The downloaded archive could not be extracted."
version_ok "$TEMPORARY/xcodegen/bin/xcodegen" "Downloaded" ||
    download_failed "The downloaded XcodeGen failed the version check."
# `mv` into an existing directory would nest the copy inside it; another process may have
# created the cache while this one downloaded.
if [[ -e "$DESTINATION" || -L "$DESTINATION" ]]; then
    echo "$DESTINATION appeared while this download was running, so the download was discarded. Rerun the command that failed to check that copy." >&2
    exit 1
fi
mv "$TEMPORARY/xcodegen" "$DESTINATION"
echo "Installed XcodeGen $VERSION at $EXECUTABLE." >&2
echo "$EXECUTABLE"
