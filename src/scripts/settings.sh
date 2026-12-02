#!/usr/bin/env bash

if [[ "${BASH_SOURCE[0]}" == */* ]]; then
    SCRIPT_DIR="$(cd -- "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)"
else
    SCRIPT_DIR="$(pwd -P)"
fi

source "$SCRIPT_DIR/caching.sh" 2>/dev/null || true

_SHELL_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
_ACTIVE_MODE="$(tr -d '[:space:]' < "${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode" 2>/dev/null)"
if [ "$_ACTIVE_MODE" = "caelestia" ] || [[ "${MAIN_QML:-}" == */modes/caelestia/shell.qml ]]; then
    exec quickshell -p "$_SHELL_ROOT/modes/caelestia/shell.qml" ipc call nexus open
fi

ACTION="toggle"
case "$1" in
    open|toggle|close) ACTION="$1"; shift ;;
esac
TAB="$1"
SUBTAB="$2"

if [[ -n "$MAIN_QML" ]]; then
    quickshell -p "$MAIN_QML" ipc call main handleCommand "$ACTION" "settings" "${TAB}${SUBTAB:+:$SUBTAB}" >/dev/null 2>&1
else
    quickshell ipc call main handleCommand "$ACTION" "settings" "${TAB}${SUBTAB:+:$SUBTAB}" >/dev/null 2>&1
fi
