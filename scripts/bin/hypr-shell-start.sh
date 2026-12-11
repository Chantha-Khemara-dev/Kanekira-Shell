#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
# Unified startup launcher for Kanekira-Shell 3-Mode UI
# Reads $XDG_CONFIG_HOME/serpantinum/active-mode ("serpantinum", "win11", or "caelestia")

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
INIR_QML="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/inir/shell.qml"
QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
SERPANTINUMD_BIN="$(command -v serpantinumd || echo "$HOME/.local/bin/serpantinumd")"

# Keep non-Caelestia modes off Caelestia's private Qt prefix (wrong-module
# pollution can make a shell open black). The Caelestia branch re-exports them.
unset LD_LIBRARY_PATH QML_IMPORT_PATH CAELESTIA_LIB_DIR QSG_RHI_BACKEND QSG_RENDER_LOOP

MODE="serpantinum"
if [[ -f "$ACTIVE_MODE_FILE" ]]; then
    MODE="$(tr -d '[:space:]' < "$ACTIVE_MODE_FILE")"
fi

# Fall back to Serpantinum when the saved mode cannot launch on this machine
# (missing Caelestia prefix / iNiR install / QML): logging into a nonexistent
# shell config is a permanent black screen with no way back.
_orig_mode="$MODE"
case "$MODE" in
    win11)
        [[ -f "$WIN11_QML" ]] || MODE="serpantinum"
        ;;
    caelestia)
        if [[ ! -f "$CAELESTIA_QML" ]] || { [[ "$CAELESTIA_QML" == "$SHELL_ROOT/modes/caelestia/shell.qml" ]] && [[ ! -d "$CAELESTIA_PFX/lib/caelestia" ]]; }; then
            MODE="serpantinum"
        fi
        ;;
    inir|iris)
        [[ -f "$INIR_QML" ]] || MODE="serpantinum"
        ;;
    serpantinum|"")
        MODE="serpantinum"
        ;;
    *)
        MODE="serpantinum"
        ;;
esac
if [[ "$MODE" != "$_orig_mode" && -f "$ACTIVE_MODE_FILE" ]]; then
    printf '%s\n' "$MODE" > "$ACTIVE_MODE_FILE" 2>/dev/null || true
fi

# iNiR's systemd unit is (in stock iNiR) Type=dbus on the tray watcher name.
# Never let it linger under another shell after login: iRiS would draw over
# the mode the person picked. The mode switcher launches iNiR directly.
if [[ "$MODE" != "inir" && "$MODE" != "iris" ]]; then
    systemctl --user stop inir.service >/dev/null 2>&1 || true
fi

# Realtime single-wallpaper sync across every shell + SDDM (single instance).
if ! pgrep -f "[s]ync-wallpaper.py --watch" >/dev/null 2>&1; then
    setsid -f python3 "$SHELL_ROOT/scripts/bin/sync-wallpaper.py" --watch </dev/null >>/tmp/sync-wallpaper.log 2>&1
fi

if [[ "$MODE" == "win11" ]]; then
    pgrep -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1 && exit 0
    export QT_SCALE_FACTOR=1
    export QT_SCALE_FACTOR_ROUNDING_POLICY=RoundPreferFloor
    exec "$QS_BIN" -p "$WIN11_QML" >/tmp/hypr-win11.log 2>&1
elif [[ "$MODE" == "caelestia" ]]; then
    if pgrep -f "[m]odes/caelestia/shell\.qml" >/dev/null 2>&1 ||
       pgrep -f "[c]aelestia-niri/run/shell\.qml" >/dev/null 2>&1 ||
       pgrep -f "[c]aelestia-niri/upstream/shell\.qml" >/dev/null 2>&1; then
        exit 0
    fi
    if [[ -r /sys/class/drm/renderD128/device/vendor ]]; then
        _v128="$(cat /sys/class/drm/renderD128/device/vendor 2>/dev/null || true)"
        _v129="$(cat /sys/class/drm/renderD129/device/vendor 2>/dev/null || true)"
        if [[ "$_v128" != "0x10de" && "$_v129" == "0x10de" ]] || [[ "$_v128" == "0x10de" && -n "$_v129" && "$_v129" != "0x10de" ]]; then
            export VK_LOADER_DRIVERS_DISABLE="*nvidia*,*nouveau*"
        fi
        if [[ "$_v128" == "0x10de" ]]; then
            export QT_FFMPEG_DECODING_HW_DEVICE_TYPES="none"
        else
            export QT_FFMPEG_DECODING_HW_DEVICE_TYPES="vaapi"
            [[ "$_v128" == "0x8086" ]] && export LIBVA_DRIVER_NAME="${LIBVA_DRIVER_NAME:-iHD}"
        fi
    else
        export QT_FFMPEG_DECODING_HW_DEVICE_TYPES="vaapi"
    fi
    export VDPAU_DRIVER="none"
    export CUDA_VISIBLE_DEVICES=""
    export QT_FFMPEG_DISABLE_ENCODER_PROBE="1"
    export QT_FFMPEG_ENCODING_HW_DEVICE_TYPES="none"
    export QSG_RHI_BACKEND="${QSG_RHI_BACKEND:-opengl}"
    export QSG_RENDER_LOOP="basic"
    export MALLOC_ARENA_MAX="2"
    export QT_IMAGEIO_MAXALLOC="128"
    export QML_IMPORT_PATH="$CAELESTIA_PFX/qml:$CAELESTIA_PFX/lib/qt6/qml:$CAELESTIA_PFX/lib64/qt6/qml"
    export LD_LIBRARY_PATH="$CAELESTIA_PFX/lib:$CAELESTIA_PFX/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export CAELESTIA_LIB_DIR="$CAELESTIA_PFX/lib/caelestia"
    export QS_DISABLE_CRASH_HANDLER=1
    export LC_TIME="${LC_TIME:-en_GB.UTF-8}"
    exec "$QS_BIN" -p "$CAELESTIA_QML" >/tmp/hypr-caelestia.log 2>&1
elif [[ "$MODE" == "inir" || "$MODE" == "iris" ]]; then
    (pgrep -f "[q]uickshell/inir" >/dev/null 2>&1 || pgrep -f "[i]nir-shell" >/dev/null 2>&1) && exit 0
    _fam="ii"
    [[ "$MODE" == "iris" ]] && _fam="iris"
    python3 -c '
import json, os, sys
p = os.path.expanduser("~/.config/illogical-impulse/config.json")
try:
    d = json.load(open(p, "r", encoding="utf-8")) if os.path.isfile(p) else {}
    d["panelFamily"] = sys.argv[1]
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
except Exception:
    pass
' "$_fam" 2>/dev/null || true
    export MALLOC_ARENA_MAX="2"
    export QT_IMAGEIO_MAXALLOC="128"
    # Let iNiR's own RHI pragmas apply (strip any parent opengl/basic override).
    exec env -u QSG_RHI_BACKEND -u QSG_RENDER_LOOP "$QS_BIN" -p "$INIR_QML" >/tmp/hypr-inir.log 2>&1
else
    pgrep -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1 && exit 0
    export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
    export QT_STYLE_OVERRIDE="${QT_STYLE_OVERRIDE:-Darkly}"
    (sleep 8 && pkill -x awww-daemon) >/dev/null 2>&1 &
    exec "$SERPANTINUMD_BIN" >/tmp/serpantinum.log 2>&1
fi
