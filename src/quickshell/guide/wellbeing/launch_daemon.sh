#!/usr/bin/env bash
source "$(dirname "${BASH_SOURCE[0]}")/../../../scripts/caching.sh"

# serpantinum-core (2.5.1) still reads/writes the legacy quickscreen paths,
# while the QML wellbeing tab uses the Serpantinum state/run dirs.
# Bridge them so both sides see the same live state and database.
STATE_FOCUS="${QS_STATE_FOCUSTIME:-$HOME/.local/state/serpantinum/focustime}"
RUN_FOCUS="${QS_RUN_FOCUSTIME:-${XDG_RUNTIME_DIR:-/tmp}/serpantinum/focustime}"
LEGACY_STATE="$HOME/.local/state/quickshell/focustime"
LEGACY_RUN="/tmp/quickshell/focustime"

mkdir -p "$STATE_FOCUS" "$RUN_FOCUS" "$LEGACY_STATE" "$LEGACY_RUN"

if [ -f "$STATE_FOCUS/focustime.db" ] && [ ! -L "$STATE_FOCUS/focustime.db" ]; then
    mv -f "$STATE_FOCUS/focustime.db" "$STATE_FOCUS/focustime.db.bak" 2>/dev/null || true
fi
ln -sfn "$LEGACY_STATE/focustime.db" "$STATE_FOCUS/focustime.db"
ln -sfn "$LEGACY_RUN/focustime_state.json" "$RUN_FOCUS/focustime_state.json"

exec serpantinum-core screentime track
