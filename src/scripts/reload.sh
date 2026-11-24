#!/usr/bin/env bash

ACTIVE_MODE="$(cat /home/kanekira/.config/serpantinum/active-mode 2>/dev/null | tr -d '[:space:]')"
if [ "$ACTIVE_MODE" = "win11" ]; then
    quickshell -p /home/kanekira/.config/quickshell/serpantinum/modes/win11/shell.qml ipc call waffle reload 2>/dev/null || quickshell -p /home/kanekira/.config/quickshell/serpantinum/modes/win11/shell.qml ipc call main forceReload 2>/dev/null || true
else
    quickshell -p "$MAIN_QML" ipc call main forceReload
fi

