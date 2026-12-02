#!/usr/bin/env bash

source "$(dirname "$(realpath "${BASH_SOURCE[0]}")")/caching.sh"
qs_ensure_cache "lock"

_SHELL_ROOT="$(dirname "$(dirname "$(dirname "$(realpath "${BASH_SOURCE[0]}")")")")"
_ACTIVE_MODE="$(tr -d '[:space:]' < "${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode" 2>/dev/null)"

if [ "$_ACTIVE_MODE" = "caelestia" ] || [[ "${MAIN_QML:-}" == */modes/caelestia/shell.qml ]]; then
    exec quickshell -p "$_SHELL_ROOT/modes/caelestia/shell.qml" ipc call lock lock
fi

case "$1" in
    --static) action="activateStatic" ;;
    --reauth) action="restartAuth" ;;
    *) action="activate" ;;
esac

quickshell -p $MAIN_QML ipc call lock "$action"
