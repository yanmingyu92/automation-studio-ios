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

# A cached copy is reused only when it passes the check. Reading needs no lock: every
# change below replaces the directory by rename, so a reader sees an old or a new copy,
# and one that disappears mid-check simply fails the check and takes the locked path.
if [[ -x "$EXECUTABLE" ]] && version_ok "$EXECUTABLE" "Cached" 2>/dev/null; then
    echo "$EXECUTABLE"
    exit 0
fi

# Every change to the cache happens under a lock, so concurrent installs in one checkout
# cannot create, park or restore the destination underneath each other. The lock is a
# directory (mkdir is atomic everywhere, no extra tools) holding an owner record of PID
# and process start time. It is released on exit only by the process that holds it.
# Stale locks: a lock whose recorded process is no longer running (same PID and start
# time, so a reused PID does not count as alive) is removed automatically, under a second
# short-lived mkdir guard so two waiters cannot both break it and remove a fresh lock.
# A lock with no owner record yet, or a break guard, older than one minute is treated as
# stale too. A live holder is waited for up to XCODEGEN_LOCK_TIMEOUT seconds (default
# 600), then this install fails without touching the cache.
LOCK="$TOOLS/.XcodeGen-$VERSION.lock"
BREAK_GUARD="$LOCK.break"
LOCK_TIMEOUT=${XCODEGEN_LOCK_TIMEOUT:-600}
SELF="$$|$(ps -o lstart= -p $$)"
HOLDS_LOCK=false
TEMPORARY=""
KEEP_TEMPORARY=false

cleanup() {
    if [[ -n "$TEMPORARY" && "$KEEP_TEMPORARY" != true ]]; then
        rm -rf "$TEMPORARY"
    fi
    if [[ "$HOLDS_LOCK" == true && "$(cat "$LOCK/owner" 2>/dev/null)" == "$SELF" ]]; then
        rm -rf "$LOCK"
    fi
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

older_than_a_minute() {
    [[ -n "$(find "$1" -maxdepth 0 -mmin +1 2>/dev/null)" ]]
}

owner_alive() {
    local pid=${1%%|*}
    [[ "$pid" =~ ^[0-9]+$ ]] && [[ "$(ps -o lstart= -p "$pid" 2>/dev/null)" == "${1#*|}" ]]
}

lock_is_stale() {
    if [[ -n "$1" ]]; then
        ! owner_alive "$1"
    else
        older_than_a_minute "$LOCK"
    fi
}

break_stale_lock() {
    if [[ -d "$BREAK_GUARD" ]] && older_than_a_minute "$BREAK_GUARD"; then
        rmdir "$BREAK_GUARD" 2>/dev/null || true
    fi
    mkdir "$BREAK_GUARD" 2>/dev/null || return 1
    local owner
    owner=$(cat "$LOCK/owner" 2>/dev/null || true)
    if [[ -d "$LOCK" && "$owner" == "$1" ]] && lock_is_stale "$owner"; then
        echo "Removing the stale XcodeGen install lock at $LOCK (owner '${owner:-none}' is not running)." >&2
        rm -rf "$LOCK"
    fi
    rmdir "$BREAK_GUARD" 2>/dev/null || true
}

acquire_lock() {
    local deadline=$((SECONDS + LOCK_TIMEOUT)) owner waiting=false
    while true; do
        if mkdir "$LOCK" 2>/dev/null; then
            HOLDS_LOCK=true
            printf '%s\n' "$SELF" > "$LOCK/owner"
            return 0
        fi
        owner=$(cat "$LOCK/owner" 2>/dev/null || true)
        if [[ -d "$LOCK" ]] && lock_is_stale "$owner" && break_stale_lock "$owner"; then
            continue
        fi
        if (( SECONDS >= deadline )); then
            echo "Another XcodeGen install (owner '${owner:-unknown}') still holds $LOCK after ${LOCK_TIMEOUT}s; the cache was not changed. Wait for it, or remove the lock if no install is running." >&2
            exit 1
        fi
        if [[ "$waiting" != true ]]; then
            echo "Waiting for another XcodeGen install to release $LOCK." >&2
            waiting=true
        fi
        sleep 1
    done
}

mkdir -p "$TOOLS"
acquire_lock

# Another install may have finished while this one waited.
if [[ -e "$DESTINATION" || -L "$DESTINATION" ]]; then
    if [[ -x "$EXECUTABLE" ]] && version_ok "$EXECUTABLE" "Cached"; then
        echo "$EXECUTABLE"
        exit 0
    fi
    echo "Rejected the cached copy at $DESTINATION; downloading a fresh verified copy." >&2
fi

TEMPORARY=$(mktemp -d "$TOOLS/.xcodegen.XXXXXX")
ARCHIVE="$TEMPORARY/xcodegen.zip"
curl --fail --location --silent --show-error \
    "https://github.com/yonaskolb/XcodeGen/releases/download/$VERSION/xcodegen.zip" \
    --output "$ARCHIVE"
echo "$SHA256  $ARCHIVE" | shasum -a 256 -c - >&2
unzip -q "$ARCHIVE" -d "$TEMPORARY"
version_ok "$TEMPORARY/xcodegen/bin/xcodegen" "Downloaded"

# Swap the verified copy into place, still under the lock. `mv` into an existing directory moves the source
# inside it instead of replacing it, so every move below first requires its target to be
# absent. The rejected copy is parked in the temporary directory and removed with it only
# after the new copy is in place. If anything fails once it is parked, it goes back only
# into a cleared destination; otherwise the temporary directory is kept and its path is
# printed, so the previous copy is never lost or nested.
absent() {
    [[ ! -e "$1" && ! -L "$1" ]]
}

keep_previous() {
    KEEP_TEMPORARY=true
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
