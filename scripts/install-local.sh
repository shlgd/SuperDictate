#!/bin/bash

set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_PATH="/Applications/SuperDictate.app"
AGENT_LABEL="com.local.superdictate.agent"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/superdictate-local-install.XXXXXX")"
STAGED_APP="$WORK_DIR/SuperDictate.app"
INCOMING="/Applications/.SuperDictate.incoming.$$"

cleanup() {
    rm -rf "$WORK_DIR" "$INCOMING"
}
trap cleanup EXIT

identity="${SUPERDICTATE_SIGN_IDENTITY:-}"
release_identity=0
# Use an existing local signing store only when it matches the installed app.
local_store="${SUPERDICTATE_LOCAL_SIGNING_STORE:-}"
if [[ -n "$local_store" ]]; then
    identity="$(cat "$local_store/identity.sha1")"
    [[ "$identity" =~ ^[a-fA-F0-9]{40}$ ]]
    codesign --verify --deep --strict "-R=certificate leaf = H\"$identity\"" "$APP_PATH"
fi
if [[ -z "$identity" && -d "$APP_PATH" ]] && \
    codesign --verify --strict "-R=certificate leaf = H\"$(cat "$ROOT_DIR/release-signing.sha1")\"" "$APP_PATH" 2>/dev/null; then
    release_identity=1
fi
if [[ -z "$identity" && -d "$APP_PATH" ]]; then
    identity="$(codesign -dv --verbose=4 "$APP_PATH" 2>&1 \
        | sed -n 's/^Authority=\(Apple Development:.*\)$/\1/p' \
        | head -n 1)"
fi
if [[ -z "$identity" && "$release_identity" == "0" ]]; then
    identity="$(security find-identity -v -p codesigning 2>/dev/null \
        | sed -n 's/.*"\(Apple Development:.*\)"/\1/p' \
        | head -n 1)"
fi
if [[ -z "$identity" && "$release_identity" == "0" ]]; then
    printf 'SuperDictate: no Apple Development signing identity was found.\n' >&2
    printf 'Set SUPERDICTATE_SIGN_IDENTITY explicitly; ad-hoc local installs are disabled because they reset macOS permissions.\n' >&2
    exit 1
fi

if [[ -n "$local_store" ]]; then
    SIGN_IDENTITY=- "$ROOT_DIR/scripts/build-app.sh" "$STAGED_APP"
    SUPERDICTATE_SIGNING_STORE="$local_store" bash "$ROOT_DIR/scripts/release-signing.sh" sign "$STAGED_APP" "$ROOT_DIR/entitlements.plist"
elif [[ "$release_identity" == "1" ]]; then
    SUPERDICTATE_RELEASE_BUILD=1 "$ROOT_DIR/scripts/build-app.sh" "$STAGED_APP"
else
    SIGN_IDENTITY="$identity" "$ROOT_DIR/scripts/build-app.sh" "$STAGED_APP"
fi

codesign --verify --deep --strict "$STAGED_APP"
identifier="$(codesign -d --verbose=4 "$STAGED_APP" 2>&1 \
    | sed -n 's/^Identifier=//p')"
[[ "$identifier" == "com.local.superdictate" ]] || {
    printf 'SuperDictate: unexpected bundle identifier: %s\n' "$identifier" >&2
    exit 1
}
if [[ -d "$APP_PATH" ]]; then
    installed_requirement="$(codesign -d -r- "$APP_PATH" 2>&1 | tail -n 1)"
    staged_requirement="$(codesign -d -r- "$STAGED_APP" 2>&1 | tail -n 1)"
    [[ "$installed_requirement" == "$staged_requirement" ]] || {
        printf 'SuperDictate: refusing to change the installed signing identity because that would reset macOS permissions.\n' >&2
        exit 1
    }
fi

ditto "$STAGED_APP" "$INCOMING"
codesign --verify --deep --strict "$INCOMING"

# Prepare the swap before stopping the agent. Two successive mv calls would
# briefly remove the installed bundle and leave it missing on interruption.
if [[ -e "$APP_PATH" ]]; then
    xcrun clang -x c -o "$WORK_DIR/swap" - <<'C'
#include <stdio.h>
int main(int argc, char **argv) {
    if (argc != 3) return 2;
    if (renamex_np(argv[1], argv[2], RENAME_SWAP) == 0) return 0;
    perror("SuperDictate bundle swap");
    return 1;
}
C
fi

uid="$(id -u)"
status_file="$HOME/Library/Application Support/SuperDictate/AgentStatus.json"
agent_is_dictating() {
    local pid
    [[ -f "$status_file" ]] || return 1
    pid="$(plutil -extract pid raw -o - "$status_file" 2>/dev/null)" || return 1
    [[ "$pid" =~ ^[1-9][0-9]*$ ]] && kill -0 "$pid" 2>/dev/null || return 1
    [[ "$(plutil -extract isRecording raw -o - "$status_file" 2>/dev/null)" == true ||
       "$(plutil -extract isTranscribing raw -o - "$status_file" 2>/dev/null)" == true ]]
}
if agent_is_dictating; then
    printf 'SuperDictate: waiting for the active dictation to finish.\n'
    while agent_is_dictating; do sleep 1; done
fi
launchctl bootout "gui/$uid/$AGENT_LABEL" >/dev/null 2>&1 || true
pkill -f '/Applications/SuperDictate.app/Contents/MacOS/SuperDictate' >/dev/null 2>&1 || true
if [[ -x "$WORK_DIR/swap" ]]; then
    if ! "$WORK_DIR/swap" "$INCOMING" "$APP_PATH"; then
        launchctl bootstrap "gui/$uid" "$HOME/Library/LaunchAgents/$AGENT_LABEL.plist" >/dev/null 2>&1 || true
        launchctl kickstart -k "gui/$uid/$AGENT_LABEL" || true
        exit 1
    fi
else
    mv "$INCOMING" "$APP_PATH"
fi

"$APP_PATH/Contents/MacOS/SuperDictate" --configure-agent

launchctl bootstrap "gui/$uid" "$HOME/Library/LaunchAgents/$AGENT_LABEL.plist" >/dev/null 2>&1 || true
launchctl kickstart -k "gui/$uid/$AGENT_LABEL"

printf 'SuperDictate: installed one signed app at %s and restarted the background agent.\n' "$APP_PATH"
