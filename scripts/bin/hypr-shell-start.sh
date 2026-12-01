#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
# Unified startup launcher for Kanekira-Shell 2-Mode UI
# Reads $XDG_CONFIG_HOME/serpantinum/active-mode ("serpantinum" or "win11")

resolve_shell_root() {
    if [[ -n "${SERPANTINUM_ROOT:-}" && -d "$SERPANTINUM_ROOT/src/quickshell" ]]; then
        printf '%s' "$SERPANTINUM_ROOT"
        return 0
    fi
    local bin_path
    if bin_path="$(command -v serpantinum 2>/dev/null)" && [[ -n "$bin_path" ]]; then
        local resolved
        resolved="$(dirname "$(dirname "$(realpath "$bin_path")")")"
        if [[ -d "$resolved/src/quickshell" ]]; then
            printf '%s' "$resolved"
            return 0
        fi
    fi
    for candidate in "$HOME/.local/share/serpantinum" "$HOME/.config/quickshell/serpantinum"; do
        if [[ -d "$candidate/src/quickshell" ]]; then
            printf '%s' "$candidate"
            return 0
        fi
    done
    printf '%s' "$HOME/.config/quickshell/serpantinum"
}

SHELL_ROOT="$(resolve_shell_root)"
ACTIVE_MODE_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode"
WIN11_QML="$SHELL_ROOT/modes/win11/shell.qml"
QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
SERPANTINUMD_BIN="$(command -v serpantinumd || echo "$HOME/.local/bin/serpantinumd")"

MODE="serpantinum"
if [[ -f "$ACTIVE_MODE_FILE" ]]; then
    MODE="$(tr -d '[:space:]' < "$ACTIVE_MODE_FILE")"
fi

if [[ "$MODE" == "win11" ]]; then
    pgrep -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1 && exit 0
    export QT_SCALE_FACTOR=1
    export QT_SCALE_FACTOR_ROUNDING_POLICY=RoundPreferFloor
    exec "$QS_BIN" -p "$WIN11_QML" >/tmp/hypr-win11.log 2>&1
else
    pgrep -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1 && exit 0
    export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
    export QT_STYLE_OVERRIDE="${QT_STYLE_OVERRIDE:-Darkly}"
    (sleep 8 && pkill -x awww-daemon) >/dev/null 2>&1 &
    exec "$SERPANTINUMD_BIN" >/tmp/serpantinum.log 2>&1
fi
