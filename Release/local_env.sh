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
# only the version must match. An explicit XCODEGEN_PATH that is not an executable file is
# an error, never a reason to fall back. The exported path is absolute and physically
# resolved, so callers can change directory and still run the binary that was checked.
XCODEGEN_VERSION="2.46.0"
resolve_xcodegen() {
    if [[ -n "${XCODEGEN_PATH:-}" ]]; then
        if [[ "$XCODEGEN_PATH" != /* ]]; then
            XCODEGEN_PATH="$LOCAL_ENV_CALLER_DIR/$XCODEGEN_PATH"
        fi
        if [[ ! -f "$XCODEGEN_PATH" || ! -x "$XCODEGEN_PATH" ]]; then
            echo "XCODEGEN_PATH=$XCODEGEN_PATH is not an executable file; fix or unset it." >&2
            return 1
        fi
    elif [[ -x "$RELEASE_ROOT/.tools/XcodeGen/bin/xcodegen" ]]; then
        XCODEGEN_PATH="$RELEASE_ROOT/.tools/XcodeGen/bin/xcodegen"
    else
        XCODEGEN_PATH=$("$RELEASE_ROOT/Release/install_xcodegen.sh") || return
    fi
    local directory
    directory=$(cd -P -- "$(dirname -- "$XCODEGEN_PATH")" && pwd -P) || return
    XCODEGEN_PATH="$directory/$(basename -- "$XCODEGEN_PATH")"
    local actual_version
    actual_version=$("$XCODEGEN_PATH" --version 2>/dev/null)
    if [[ "$actual_version" != "Version: $XCODEGEN_VERSION" ]]; then
        echo "XcodeGen at $XCODEGEN_PATH reports '$actual_version'; expected $XCODEGEN_VERSION." >&2
        return 1
    fi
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
