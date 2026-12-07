#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
# Unified UI command router for Mode 1 (Serpantinum), Mode 2 (Windows 11 UI), & Mode 3 (Caelestia Shell)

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
WIN11_DIR="$SHELL_ROOT/modes/win11"
WIN11_QML="$WIN11_DIR/shell.qml"
SETTINGS_QML="$WIN11_DIR/settings.qml"
resolve_caelestia_qml() {
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && -z "${NIRI_SOCKET:-}" ]] && [[ -f "$HOME/.local/share/caelestia-niri/upstream/shell.qml" ]]; then
        printf '%s' "$HOME/.local/share/caelestia-niri/upstream/shell.qml"
    elif [[ -f "$SHELL_ROOT/modes/caelestia/shell.qml" ]]; then
        printf '%s' "$SHELL_ROOT/modes/caelestia/shell.qml"
    else
        printf '%s' "$HOME/.local/share/caelestia-niri/run/shell.qml"
    fi
}
CAELESTIA_QML="$(resolve_caelestia_qml)"
CAELESTIA_PFX="$HOME/.local/opt/caelestia-niri"
END4_QML="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/end4-pC/shell.qml"
END4_SETTINGS_QML="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/end4-pC/settings.qml"
INIR_QML="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/inir/shell.qml"
QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
action="${1:-}"
shift || true

is_win11() {
    pgrep -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1
}

is_caelestia() {
    pgrep -f "[m]odes/caelestia/shell\.qml" >/dev/null 2>&1 ||
        pgrep -f "[c]aelestia-niri/run/shell\.qml" >/dev/null 2>&1 ||
        pgrep -f "[c]aelestia-niri/upstream/shell\.qml" >/dev/null 2>&1
}

is_end4() {
    pgrep -f "[q]uickshell/end4-pC/shell\.qml" >/dev/null 2>&1 ||
        pgrep -f "[q]uickshell/inir" >/dev/null 2>&1 ||
        pgrep -f "[i]nir-shell" >/dev/null 2>&1
}

qs_win11() {
    "$QS_BIN" -p "$WIN11_QML" ipc call "$@" >/dev/null 2>&1 || true
}

qs_caelestia() {
    QML_IMPORT_PATH="$CAELESTIA_PFX/qml:$CAELESTIA_PFX/lib/qt6/qml:$CAELESTIA_PFX/lib64/qt6/qml" \
    LD_LIBRARY_PATH="$CAELESTIA_PFX/lib:$CAELESTIA_PFX/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}" \
    CAELESTIA_LIB_DIR="$CAELESTIA_PFX/lib/caelestia" \
    "$QS_BIN" -p "$CAELESTIA_QML" ipc call "$@" >/dev/null 2>&1 || true
}

qs_end4() {
    if pgrep -f "[q]uickshell/inir" >/dev/null 2>&1 || pgrep -f "[i]nir-shell" >/dev/null 2>&1; then
        "$QS_BIN" -p "$INIR_QML" ipc call "$@" >/dev/null 2>&1 || true
    else
        "$QS_BIN" -p "$END4_QML" ipc call "$@" >/dev/null 2>&1 || true
    fi
}

case "$action" in
    launcher)
        if is_caelestia; then
            qs_caelestia drawers toggle launcher
        elif is_end4; then
            qs_end4 search toggle
        elif is_win11; then
            qs_win11 search toggle
        else
            serpantinum msg toggle launcher
        fi
        ;;
    system)
        if is_caelestia; then
            qs_caelestia drawers toggle utilities
        elif is_end4; then
            qs_end4 taskview toggle
        elif is_win11; then
            qs_win11 taskview toggle
        else
            serpantinum msg toggle system
        fi
        ;;
    clipboard)
        if is_caelestia; then
            qs_caelestia drawers toggle launcher
        elif is_end4; then
            qs_end4 clipboard toggle
        elif is_win11; then
            qs_win11 clipboard toggle
        else
            serpantinum msg toggle clipboard
        fi
        ;;
    notifications)
        if is_caelestia; then
            qs_caelestia drawers toggle sidebar
        elif is_end4; then
            qs_end4 sidebarRight toggle
        elif is_win11; then
            qs_win11 wnotificationCenter toggle
        else
            serpantinum msg toggle notifications
        fi
        ;;
    quickactions)
        if is_caelestia; then
            qs_caelestia drawers toggle dashboard
        elif is_end4; then
            qs_end4 controlPanel toggle
        elif is_win11; then
            qs_win11 wactionCenter toggle
        else
            serpantinum msg toggle quickactions
        fi
        ;;
    settings)
        if is_caelestia; then
            qs_caelestia nexus open
        elif is_end4; then
            qs_end4 settings open
        elif is_win11; then
            if pgrep -f "[s]erpantinum/modes/win11/settings\.qml" >/dev/null 2>&1; then
                pkill -f "[s]erpantinum/modes/win11/settings\.qml" >/dev/null 2>&1 || true
            else
                export QT_SCALE_FACTOR=1
                export QT_SCALE_FACTOR_ROUNDING_POLICY=RoundPreferFloor
                nohup "$QS_BIN" -n -p "$SETTINGS_QML" >/tmp/hypr-win11-settings.log 2>&1 &
                disown
            fi
        else
            serpantinum settings
        fi
        ;;
    wallpaper)
        if is_caelestia; then
            qs_caelestia drawers toggle launcher
        elif is_end4; then
            qs_end4 settingsNav open appearance
        elif is_win11; then
            qs_win11 wallpaperSelector toggle
        else
            serpantinum msg toggle wallpaper
        fi
        ;;
    screenshot)
        if is_caelestia && [[ -z "${1:-}" ]]; then
            qs_caelestia picker openFreeze
        elif is_end4; then
            case "${1:-}" in
                --full)
                    mkdir -p "$HOME/Pictures/Screenshots"
                    OUT="$HOME/Pictures/Screenshots/screenshot-$(date +%Y%m%d-%H%M%S).png"
                    grim "$OUT" && wl-copy < "$OUT" && \
                        notify-send -a "Screenshot" -i "$OUT" "Fullscreen Captured" "Saved & copied to clipboard" 2>/dev/null || true
                    ;;
                --ocr)
                    qs_end4 region ocr
                    ;;
                --record)
                    qs_end4 region record
                    ;;
                *)
                    qs_end4 region screenshot
                    ;;
            esac
        elif is_win11; then
            case "${1:-}" in
                --full)
                    mkdir -p "$HOME/Pictures/Screenshots"
                    OUT="$HOME/Pictures/Screenshots/screenshot-$(date +%Y%m%d-%H%M%S).png"
                    grim "$OUT" && wl-copy < "$OUT" && \
                        notify-send -a "Screenshot" -i "$OUT" "Fullscreen Captured" "Saved & copied to clipboard" 2>/dev/null || true
                    ;;
                --ocr)
                    qs_win11 region ocr
                    ;;
                --record)
                    qs_win11 region record
                    ;;
                --edit|--scan-qr)
                    qs_win11 region menu
                    ;;
                *)
                    qs_win11 region screenshot
                    ;;
            esac
        else
            serpantinum screenshot "$@"
        fi
        ;;
    volume)
        if is_win11 || is_caelestia || is_end4; then
            case "${1:-}" in
                raise) wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+ ;;
                lower) wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- ;;
                mute-toggle) wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle ;;
                mic-toggle) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;;
            esac
        else
            serpantinum volume "$@"
        fi
        ;;
    brightness)
        if is_caelestia; then
            case "${1:-}" in
                raise) qs_caelestia brightness set +10% ;;
                lower) qs_caelestia brightness set 10%- ;;
            esac
        elif is_win11 || is_end4; then
            case "${1:-}" in
                raise) brightnessctl set 5%+ ;;
                lower) brightnessctl set 5%- ;;
            esac
        else
            serpantinum brightness "$@"
        fi
        ;;
    lock)
        if is_caelestia; then
            qs_caelestia lock lock
        elif is_end4; then
            qs_end4 session toggle
        elif is_win11; then
            qs_win11 lock activate
        else
            serpantinum lock
        fi
        ;;
    reload)
        _mode="$(tr -d '[:space:]' < "${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode" 2>/dev/null || true)"
        if is_caelestia || [[ "$_mode" == "caelestia" ]]; then
            pkill -TERM -f "[m]odes/caelestia/shell\.qml" >/dev/null 2>&1 || true
            pkill -TERM -f "[c]aelestia-niri/run/shell\.qml" >/dev/null 2>&1 || true
            pkill -TERM -f "[c]aelestia-niri/upstream/shell\.qml" >/dev/null 2>&1 || true
            sleep 0.3
            setsid -f "$HOME/.local/bin/hypr-shell-start.sh" </dev/null >/dev/null 2>&1
        elif is_end4 || [[ "$_mode" == "end4" ]] || [[ "$_mode" == "inir" ]] || [[ "$_mode" == "iris" ]]; then
            pkill -TERM -f "[q]uickshell/end4-pC/shell\.qml" >/dev/null 2>&1 || true
            pkill -TERM -f "[q]uickshell/inir" >/dev/null 2>&1 || true
            pkill -TERM -f "[i]nir-shell" >/dev/null 2>&1 || true
            sleep 0.3
            setsid -f "$HOME/.local/bin/hypr-shell-start.sh" </dev/null >/dev/null 2>&1
        elif is_win11 || [[ "$_mode" == "win11" ]]; then
            pkill -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1 || true
            sleep 0.3
            export QT_SCALE_FACTOR=1
            export QT_SCALE_FACTOR_ROUNDING_POLICY=RoundPreferFloor
            unset VDPAU_DRIVER
            export QT_FFMPEG_DECODING_HW_DEVICE_TYPES=none
            setsid -f "$QS_BIN" -p "$WIN11_QML" </dev/null >/tmp/hypr-win11.log 2>&1
        elif pgrep -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1; then
            serpantinum reload
        else
            serpantinumd restart
        fi
        ;;
    restart)
        pkill -f "[m]odes/caelestia/shell\.qml" >/dev/null 2>&1 || true
        pkill -f "[c]aelestia-niri/run/shell\.qml" >/dev/null 2>&1 || true
        pkill -f "[c]aelestia-niri/upstream/shell\.qml" >/dev/null 2>&1 || true
        pkill -f "[q]uickshell/end4-pC/shell\.qml" >/dev/null 2>&1 || true
        pkill -f "[q]uickshell/inir" >/dev/null 2>&1 || true
        pkill -f "[i]nir-shell" >/dev/null 2>&1 || true
        pkill -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1 || true
        pkill -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1 || true
        serpantinumd stop >/dev/null 2>&1 || true
        sleep 0.3
        setsid -f "$HOME/.local/bin/hypr-shell-start.sh" </dev/null >/dev/null 2>&1
        ;;
    altSwitcher)
        if is_caelestia; then
            qs_caelestia switcher next
        elif is_end4; then
            qs_end4 taskview toggle
        elif is_win11; then
            qs_win11 waffleAltSwitcher next
        else
            serpantinum ipc call altSwitcher next
        fi
        ;;
    session)
        if is_caelestia; then
            qs_caelestia drawers toggle session
        elif is_end4; then
            qs_end4 session toggle
        elif is_win11; then
            qs_win11 session toggle
        else
            serpantinum ipc call session toggle
        fi
        ;;
esac
