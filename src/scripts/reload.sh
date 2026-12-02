#!/usr/bin/env bash

SCRIPT_DIR="$(cd -- "$(dirname "$(realpath "${BASH_SOURCE[0]}")")" && pwd -P)"
SHELL_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
ACTIVE_MODE="$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode" 2>/dev/null | tr -d '[:space:]')"
if [ "$ACTIVE_MODE" = "win11" ]; then
    WIN11_QML="$SHELL_ROOT/modes/win11/shell.qml"
    quickshell -p "$WIN11_QML" ipc call waffle reload 2>/dev/null || quickshell -p "$WIN11_QML" ipc call main forceReload 2>/dev/null || true
elif [ "$ACTIVE_MODE" = "caelestia" ]; then
    exec "$HOME/.local/bin/hypr-ui-cmd.sh" restart
else
    quickshell -p "$MAIN_QML" ipc call main forceReload
fi
