#!/bin/bash
# Shared environment for the local release channel. Source this file; do not execute it.
# Nothing here is a secret: identifiers come from the login Keychain or the caller's
# environment, and the App Store Connect key stays in its file outside the repository.

RELEASE_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
# A relative XCODEGEN_PATH means relative to where this file was sourced, even after a
# caller changes directory.
LOCAL_ENV_CALLER_DIR=$PWD

if [[ -d /opt/homebrew/opt/ruby/bin ]]; then
    PATH="/opt/homebrew/opt/ruby/bin:$PATH"
fi
export PATH
export BUNDLE_PATH="${BUNDLE_PATH:-$HOME/.bundle/automation-studio-ios}"
export FASTLANE_OPT_OUT_USAGE=1
export FASTLANE_SKIP_UPDATE_CHECK=1
export FASTLANE_HIDE_CHANGELOG=1

keychain_value() {
    security find-generic-password -a "$USER" -s "$1" -w 2>/dev/null || true
}

# Resolve the pinned XcodeGen: XCODEGEN_PATH, else the workspace copy, else the verified
# download. Every app sets `settingPresets: none`, so all three produce identical projects;
# only the version must match. A candidate is accepted only when `--version` exits 0 and
# prints exactly the pinned version. An explicit XCODEGEN_PATH that is not an executable
# file or fails that check is an error, never a reason to fall back; a workspace copy that
# is not executable or fails it is reported and resolution falls through to the verified
# download. A cached download that fails stops with an error (see install_xcodegen.sh). The exported
# path is absolute and physically resolved, so callers can change directory and still run
# the binary that was checked.
XCODEGEN_VERSION="2.46.0"

# Succeeds only when the XcodeGen at $1 exits 0 and its stdout is exactly the pinned
# version; otherwise names the path, exit status, stdout and stderr on stderr.
xcodegen_version_ok() {
    local actual_version errors error_file status
    error_file=$(mktemp "${TMPDIR:-/tmp}/xcodegen-version.XXXXXX") || return 1
    actual_version=$("$1" --version 2>"$error_file")
    status=$?
    errors=$(cat -- "$error_file")
    rm -f -- "$error_file"
    if [[ $status -ne 0 || "$actual_version" != "Version: $XCODEGEN_VERSION" ]]; then
        echo "XcodeGen at $1 exited $status with stdout '$actual_version' and stderr '$errors'; expected exit 0 and stdout 'Version: $XCODEGEN_VERSION'." >&2
        return 1
    fi
}

# Prints the absolute, physically resolved form of the path in $1.
physical_path() {
    local directory
    directory=$(cd -P -- "$(dirname -- "$1")" && pwd -P) || return
    printf '%s\n' "$directory/$(basename -- "$1")"
}

resolve_xcodegen() {
    local candidate
    if [[ -n "${XCODEGEN_PATH:-}" ]]; then
        candidate=$XCODEGEN_PATH
        if [[ "$candidate" != /* ]]; then
            candidate="$LOCAL_ENV_CALLER_DIR/$candidate"
        fi
        if [[ ! -f "$candidate" || ! -x "$candidate" ]]; then
            echo "XCODEGEN_PATH=$candidate is not an executable file; fix or unset it." >&2
            return 1
        fi
        candidate=$(physical_path "$candidate") || return 1
        if ! xcodegen_version_ok "$candidate"; then
            echo "XCODEGEN_PATH is explicit, so there is no fallback; fix or unset it." >&2
            return 1
        fi
    else
        candidate=""
        local workspace="$RELEASE_ROOT/.tools/XcodeGen/bin/xcodegen"
        if [[ -f "$workspace" && -x "$workspace" ]]; then
            candidate=$(physical_path "$workspace") || return 1
            if ! xcodegen_version_ok "$candidate"; then
                echo "Rejected the workspace copy; falling back to the verified download." >&2
                candidate=""
            fi
        elif [[ -e "$RELEASE_ROOT/.tools/XcodeGen" || -L "$RELEASE_ROOT/.tools/XcodeGen" ]]; then
            echo "Workspace copy at $RELEASE_ROOT/.tools/XcodeGen has no executable bin/xcodegen; falling back to the verified download." >&2
        fi
        if [[ -z "$candidate" ]]; then
            candidate=$("$RELEASE_ROOT/Release/install_xcodegen.sh") || return 1
            candidate=$(physical_path "$candidate") || return 1
            if ! xcodegen_version_ok "$candidate"; then
                # The installer just accepted this copy, so it fails only intermittently or
                # changed in between. The hint names the unresolved cache entry, never the
                # resolved executable's directories: if the entry or its bin/ is a symlink,
                # those can lie outside the cache. `rm -rf` on the entry removes a link
                # without following it, and the path is shell-quoted as one argument.
                local cache="$RELEASE_ROOT/DerivedData/Tools/XcodeGen-$XCODEGEN_VERSION"
                echo "The cached XcodeGen passed the installer's check but failed this one, so it is unreliable or was changed; it was left untouched. To clear the cache, run: rm -rf -- $(printf '%q' "$cache")" >&2
                if [[ -L "$cache" ]]; then
                    echo "$cache is a symlink to $(readlink -- "$cache"); this removes only the link, not the directory it points to." >&2
                fi
                echo "Then rerun the command that failed; it downloads and verifies a fresh copy." >&2
                return 1
            fi
        fi
    fi
    XCODEGEN_PATH=$candidate
    export XCODEGEN_PATH
}

# Load App Store Connect credentials for lanes that talk to Apple.
load_release_credentials() {
    export RELEASE_SIGNING=automatic
    if [[ -z "${APP_STORE_CONNECT_API_KEY_PATH:-}" ]]; then
        local keys=("$HOME"/.appstoreconnect/private_keys/AuthKey_*.p8)
        if [[ ${#keys[@]} -ne 1 || ! -f "${keys[0]}" ]]; then
            echo "Expected exactly one AuthKey_*.p8 in ~/.appstoreconnect/private_keys, or set APP_STORE_CONNECT_API_KEY_PATH." >&2
            return 78
        fi
        export APP_STORE_CONNECT_API_KEY_PATH="${keys[0]}"
    fi
    if [[ -z "${APP_STORE_CONNECT_API_KEY_ID:-}" ]]; then
        local name
        name=$(basename "$APP_STORE_CONNECT_API_KEY_PATH" .p8)
        export APP_STORE_CONNECT_API_KEY_ID="${name#AuthKey_}"
    fi
    if [[ -z "${APP_STORE_CONNECT_API_ISSUER_ID:-}" ]]; then
        APP_STORE_CONNECT_API_ISSUER_ID=$(keychain_value automation-studio-asc-issuer-id)
        export APP_STORE_CONNECT_API_ISSUER_ID
    fi
    if [[ -z "${DEVELOPMENT_TEAM:-}" ]]; then
        DEVELOPMENT_TEAM=$(keychain_value automation-studio-development-team)
        export DEVELOPMENT_TEAM
    fi
    local missing=()
    [[ -n "$APP_STORE_CONNECT_API_ISSUER_ID" ]] || missing+=("automation-studio-asc-issuer-id")
    [[ -n "$DEVELOPMENT_TEAM" ]] || missing+=("automation-studio-development-team")
    if [[ ${#missing[@]} -gt 0 ]]; then
        echo "Missing Keychain items: ${missing[*]}" >&2
        echo "The account holder adds each one once with:" >&2
        echo "  security add-generic-password -a \"\$USER\" -s <item-name> -w" >&2
        return 78
    fi
}
