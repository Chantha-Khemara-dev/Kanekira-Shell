#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"

QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
SERP_QML="$HOME/.config/quickshell/serpantinum/src/quickshell/Shell.qml"

# Suppress Niri "Screenshot captured" toast spam in Serpantinum during preview capture
if pgrep -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1; then
    "$QS_BIN" -p "$SERP_QML" ipc call orbitNotif suppress 5000 >/dev/null 2>&1 || true
fi

# Orbit overview now lives inside the serpantinum process
# (Shell.qml IPC "orbitStandalone" -> modes/win11/orbit-embedded.qml);
# no separate quickshell process is spawned anymore.
"$QS_BIN" -p "$SERP_QML" ipc call orbitStandalone toggle >/dev/null 2>&1 || true
