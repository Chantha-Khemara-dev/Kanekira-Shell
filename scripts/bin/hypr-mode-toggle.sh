#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
echo "[toggle] $(date '+%H:%M:%S') args=[$*] HOME=${HOME:-} PPID=$PPID" >>/tmp/hypr-mode-toggle-debug.log 2>/dev/null || true
# Unified 3-Mode UI Switcher for Hyprland / Niri
# Mode 1: Serpantinum UI  ($SHELL_ROOT/src/quickshell/Shell.qml)
# Mode 2: Windows 11 UI   ($SHELL_ROOT/modes/win11/shell.qml)
# Mode 3: Caelestia Shell ($SHELL_ROOT/modes/caelestia/shell.qml)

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
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum"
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
TRANSITION_QML="$SHELL_ROOT/modes/transition/shell.qml"
PICKER_QML="$SHELL_ROOT/modes/mode-switcher/shell.qml"
WIN11_CFG="$CONFIG_DIR/win11-config.json"
ACTIVE_MODE_FILE="$CONFIG_DIR/active-mode"
CAELESTIA_WP_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/caelestia/wallpaper/path.txt"
QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
SERPANTINUMD_BIN="$(command -v serpantinumd || echo "$HOME/.local/bin/serpantinumd")"
LOCK_FILE="/tmp/hypr-mode-switch.lock"

mkdir -p "$CONFIG_DIR"

# Non-Caelestia modes must not inherit Caelestia's private Qt prefix: a polluted
# LD_LIBRARY_PATH/QML_IMPORT_PATH (e.g. when invoked from inside Caelestia) can
# make Serpantinum/win11/iNiR load the wrong modules and open black. The
# Caelestia branch below re-exports these explicitly before launching.
unset LD_LIBRARY_PATH QML_IMPORT_PATH CAELESTIA_LIB_DIR QSG_RHI_BACKEND QSG_RENDER_LOOP

# A mode is only offered/entered when its shell actually exists on this
# machine. Caelestia additionally needs the caelestia-niri prefix modules
# (Caelestia.Config import) when using the vendored run/ shell; iNiR/iRiS
# need the separate illogical-impulse install. Without these checks the
# switcher killed the working shell, launched a nonexistent config, and
# left a bare black desktop ("opens black" on other laptops).
target_available() {
    case "$1" in
        normal) [[ -f "$SHELL_ROOT/src/quickshell/Shell.qml" ]] ;;
        win11) [[ -f "$WIN11_QML" ]] ;;
        caelestia)
            [[ -f "$CAELESTIA_QML" ]] || return 1
            if [[ "$CAELESTIA_QML" == "$SHELL_ROOT/modes/caelestia/shell.qml" ]]; then
                [[ -d "$CAELESTIA_PFX/lib/caelestia" ]]
            else
                return 0
            fi
            ;;
        inir|iris) [[ -f "$INIR_QML" ]] ;;
        *) return 1 ;;
    esac
}

is_win11_running() {
    pgrep -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1
}

is_caelestia_running() {
    pgrep -f "[m]odes/caelestia/shell\.qml" >/dev/null 2>&1 ||
        pgrep -f "[c]aelestia-niri/run/shell\.qml" >/dev/null 2>&1 ||
        pgrep -f "[c]aelestia-niri/upstream/shell\.qml" >/dev/null 2>&1
}

is_serpantinum_running() {
    pgrep -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1
}

is_inir_running() {
    pgrep -f "[q]uickshell/inir/shell\.qml" >/dev/null 2>&1 ||
        pgrep -f "[i]nir-shell" >/dev/null 2>&1
}

get_inir_family() {
    python3 -c '
import json, os
p = os.path.expanduser("~/.config/illogical-impulse/config.json")
try:
    d = json.load(open(p, "r", encoding="utf-8"))
    print(d.get("panelFamily", "ii"))
except Exception:
    print("ii")
' 2>/dev/null || echo "ii"
}

set_inir_family() {
    local fam="$1"
    python3 -c '
import json, os, sys
fam = sys.argv[1]
p = os.path.expanduser("~/.config/illogical-impulse/config.json")
try:
    d = json.load(open(p, "r", encoding="utf-8")) if os.path.isfile(p) else {}
    d["panelFamily"] = fam
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
except Exception:
    pass
' "$fam" 2>/dev/null || true
}

# Toggle 3-card interactive mode picker when called with no args or 'picker'
if [[ "${1:-}" == "" || "${1:-}" == "picker" || "${1:-}" == "--picker" ]]; then
    if pgrep -f "[s]erpantinum/modes/mode-switcher/shell\.qml" >/dev/null 2>&1; then
        pkill -TERM -f "[s]erpantinum/modes/mode-switcher/shell\.qml" >/dev/null 2>&1 || true
        exit 0
    fi
    CUR_MODE="$(tr -d '[:space:]' < "$ACTIVE_MODE_FILE" 2>/dev/null || echo "serpantinum")"
    if is_caelestia_running; then
        CUR_MODE="caelestia"
    elif is_inir_running; then
        if [[ "$(get_inir_family)" == "iris" ]]; then
            CUR_MODE="iris"
        else
            CUR_MODE="inir"
        fi
    elif is_win11_running; then
        CUR_MODE="win11"
    elif is_serpantinum_running; then
        CUR_MODE="serpantinum"
    fi
    export VK_LOADER_DRIVERS_DISABLE="*nvidia*,*nouveau*"
    export VDPAU_DRIVER="none"
    export CUDA_VISIBLE_DEVICES=""
    export QSG_RHI_BACKEND="${QSG_RHI_BACKEND:-opengl}"
    export QSG_RENDER_LOOP="basic"
    _avail="serpantinum"
    target_available win11 && _avail="${_avail},win11"
    target_available caelestia && _avail="${_avail},caelestia"
    if target_available inir; then _avail="${_avail},inir,iris"; fi
    HYPR_CURRENT_MODE="$CUR_MODE" HYPR_AVAILABLE_MODES="$_avail" setsid -f "$QS_BIN" -p "$PICKER_QML" </dev/null >/tmp/hypr-mode-switcher.log 2>&1
    exit 0
fi

# Close any open mode picker before starting a mode switch
pkill -TERM -f "[s]erpantinum/modes/mode-switcher/shell\.qml" >/dev/null 2>&1 || true

# Prevent rapid double-presses while switching (close fd 9 on all children!)
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    exit 0
fi

has_layer() {
    local ns="$1"
    if [[ -n "${NIRI_SOCKET:-}" ]]; then
        niri msg layers 2>/dev/null | grep -Fq "Namespace: \"${ns}\""
    else
        hyprctl layers 2>/dev/null | grep -Fq "namespace: ${ns},"
    fi
}

# Wait until the transition overlay is mapped & opaque before tearing down the old shell
wait_for_transition_mapped() {
    local i
    for i in $(seq 1 35); do
        has_layer "hypr-mode-transition" && break
        sleep 0.05
    done
    sleep 0.20
}

# Wait cleanly for an old shell process pattern to exit
wait_proc_exit() {
    local pat="$1" i
    for i in $(seq 1 30); do
        pgrep -f "$pat" >/dev/null 2>&1 || return 0
        sleep 0.05
    done
    pkill -KILL -f "$pat" >/dev/null 2>&1 || true
    sleep 0.05
}

is_video_wallpaper() {
    local wp="$1"
    [[ "${wp,,}" =~ \.(mp4|webm|mkv|mov|m4v|gif)$ ]]
}

wait_for_shell_ready() {
    local wp_ns="$1" bar_ns="$2" wp_path="$3" i
    for i in $(seq 1 60); do
        if has_layer "$wp_ns"; then
            if [[ -z "$bar_ns" ]] || has_layer "$bar_ns"; then
                break
            fi
            if (( i >= 28 )); then
                break
            fi
        fi
        sleep 0.1
    done
    if is_video_wallpaper "$wp_path"; then
        sleep 0.40
    else
        sleep 0.25
    fi
}

get_active_wallpaper() {
    CAELESTIA_WP_FILE="$CAELESTIA_WP_FILE" WIN11_CFG="$WIN11_CFG" CURRENT_MODE="${CURRENT_MODE:-}" python3 -c '
import json, os, glob

def read_caelestia():
    p = os.environ.get("CAELESTIA_WP_FILE", "")
    if p and os.path.isfile(p):
        wp = open(p, "r", encoding="utf-8", errors="ignore").read().strip()
        if wp and os.path.isfile(wp) and "/modes/caelestia/assets/wallpaper." not in wp:
            return wp
    return ""

def read_serp():
    cache = os.path.expanduser("~/.cache/serpantinum/wallpaper")
    for fpath in sorted(glob.glob(os.path.join(cache, "current_*"))):
        if fpath.endswith(("_name", ".png", ".jpg", ".json")) or "search_session" in fpath:
            continue
        val = open(fpath, "r", encoding="utf-8", errors="ignore").read().strip()
        if val and os.path.isfile(val):
            return val
    return ""

def read_win11():
    p = os.environ.get("WIN11_CFG", "")
    if p and os.path.isfile(p):
        try:
            d = json.load(open(p, "r", encoding="utf-8"))
            wp = str(d.get("background", {}).get("wallpaperPath") or "").replace("file://", "").strip()
            if wp and os.path.isfile(wp):
                return wp
        except Exception:
            pass
    return ""

cur = os.environ.get("CURRENT_MODE", "")
order = [read_caelestia, read_serp, read_win11] if cur == "caelestia" else ([read_win11, read_serp, read_caelestia] if cur == "win11" else [read_serp, read_win11, read_caelestia])
for fn in order:
    w = fn()
    if w:
        print(w)
        raise SystemExit(0)
' 2>/dev/null 9>&- || true
}

sync_caelestia_wp_to_serp() {
    local wp="$1"
    [[ -n "$wp" && -f "$wp" ]] || return 0
    local cache="$HOME/.cache/serpantinum/wallpaper"
    local name
    name="$(basename "$wp")"
    mkdir -p "$cache"
    local found=0 f
    for f in "$cache"/current_*; do
        [[ -e "$f" ]] || continue
        case "$f" in
            *_name|*.png|*.jpg|*.json|*search_session*) continue ;;
        esac
        printf '%s' "$wp" > "$f"
        printf '%s' "$name" > "${f}_name"
        found=1
    done
    if [[ "$found" -eq 0 ]]; then
        printf '%s' "$wp" > "$cache/current_eDP-1"
        printf '%s' "$name" > "$cache/current_eDP-1_name"
    fi
}

CURRENT_MODE="$(tr -d '[:space:]' < "$ACTIVE_MODE_FILE" 2>/dev/null || true)"
if is_caelestia_running; then
    CURRENT_MODE="caelestia"
elif is_inir_running; then
    if [[ "$(get_inir_family)" == "iris" ]]; then
        CURRENT_MODE="iris"
    else
        CURRENT_MODE="inir"
    fi
elif is_win11_running; then
    CURRENT_MODE="win11"
elif is_serpantinum_running; then
    CURRENT_MODE="serpantinum"
fi

REQUESTED="${1:-}"
case "${REQUESTED,,}" in
    serpantinum|normal|mode1)
        TARGET_MODE="normal"
        ;;
    win11|windows|mode2)
        TARGET_MODE="win11"
        ;;
    caelestia|mode3)
        TARGET_MODE="caelestia"
        ;;
    inir|ii|mode4|mode5)
        TARGET_MODE="inir"
        ;;
    iris|mode6)
        TARGET_MODE="iris"
        ;;
    ""|cycle|toggle)
        case "$CURRENT_MODE" in
            win11) TARGET_MODE="caelestia" ;;
            caelestia) TARGET_MODE="inir" ;;
            inir) TARGET_MODE="iris" ;;
            iris) TARGET_MODE="normal" ;;
            *) TARGET_MODE="win11" ;;
        esac
        ;;
    *)
        echo "Usage: $0 [serpantinum|win11|caelestia|inir|iris|cycle]" >&2
        exit 2
        ;;
esac

count_running_shells() {
    local c=0
    is_serpantinum_running && c=$((c + 1))
    is_win11_running && c=$((c + 1))
    is_caelestia_running && c=$((c + 1))
    is_inir_running && c=$((c + 1))
    printf '%d' "$c"
}

if [[ "$(count_running_shells)" -eq 1 ]]; then
    if [[ "$TARGET_MODE" == "normal" && "$CURRENT_MODE" == "serpantinum" ]] && is_serpantinum_running; then
        exit 0
    elif [[ "$TARGET_MODE" == "win11" && "$CURRENT_MODE" == "win11" ]] && is_win11_running; then
        exit 0
    elif [[ "$TARGET_MODE" == "caelestia" && "$CURRENT_MODE" == "caelestia" ]] && is_caelestia_running; then
        exit 0
    elif [[ "$TARGET_MODE" == "inir" && "$CURRENT_MODE" == "inir" ]] && is_inir_running; then
        exit 0
    elif [[ "$TARGET_MODE" == "iris" && "$CURRENT_MODE" == "iris" ]] && is_inir_running; then
        exit 0
    fi
fi

# Preflight: never tear down the working shell for a target that cannot
# launch on this machine (missing Caelestia prefix / iNiR install / QML).
if ! target_available "$TARGET_MODE"; then
    echo "[toggle] $(date '+%H:%M:%S') ABORT unavailable target=$TARGET_MODE (keeping $CURRENT_MODE)" >>/tmp/hypr-mode-toggle-debug.log 2>/dev/null || true
    exit 0
fi

# Keep the single-wallpaper realtime sync alive and settle every store
# (incl. SDDM) on the newest wallpaper before swapping shells.
# 9>&- is essential: the watcher must not inherit the switch lock fd.
if ! pgrep -f "[s]ync-wallpaper.py --watch" >/dev/null 2>&1; then
    setsid -f python3 "$SHELL_ROOT/scripts/bin/sync-wallpaper.py" --watch </dev/null >>/tmp/sync-wallpaper.log 2>&1 9>&-
fi
python3 "$SHELL_ROOT/scripts/bin/sync-wallpaper.py" --resolve-apply >/dev/null 2>&1 9>&- || true

# 1. Snapshot and show transition curtain
BG_SNAP="/tmp/hypr-transition-bg.png"
grim -s 0.35 "$BG_SNAP" >/dev/null 2>&1 9>&- || BG_SNAP=""

pkill -f "[s]erpantinum/modes/transition/shell\.qml" >/dev/null 2>&1 || true
HYPR_TARGET_MODE="$TARGET_MODE" HYPR_TRANSITION_BG="$BG_SNAP" setsid -f "$QS_BIN" -p "$TRANSITION_QML" </dev/null >/tmp/hypr-transition.log 2>&1 9>&-
sleep 0.05
TRANSITION_PID="$(pgrep -nf "[s]erpantinum/modes/transition/shell\.qml" || true)"

wait_for_transition_mapped

SYNCED_WP=""

stop_serpantinum() {
    if is_serpantinum_running || pgrep -f "[s]erpantinumd" >/dev/null 2>&1; then
        pkill -TERM -f "[s]erpantinumd" >/dev/null 2>&1 || true
        wait_proc_exit "[s]erpantinumd"
        if command -v serpantinum >/dev/null 2>&1; then
            serpantinum kill >/dev/null 2>&1 9>&- || true
        fi
        pkill -TERM -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1 || true
        wait_proc_exit "[s]erpantinum/src/quickshell/Shell\.qml"
    fi
}

stop_win11() {
    if is_win11_running || pgrep -f "[s]erpantinum/modes/win11/" >/dev/null 2>&1; then
        pkill -TERM -f "[s]erpantinum/modes/win11/" >/dev/null 2>&1 || true
        wait_proc_exit "[s]erpantinum/modes/win11/"
    fi
}

stop_caelestia() {
    if is_caelestia_running; then
        pkill -TERM -f "[m]odes/caelestia/shell\.qml" >/dev/null 2>&1 || true
        pkill -TERM -f "[c]aelestia-niri/run/shell\.qml" >/dev/null 2>&1 || true
        pkill -TERM -f "[c]aelestia-niri/upstream/shell\.qml" >/dev/null 2>&1 || true
        wait_proc_exit "[m]odes/caelestia/shell\.qml"
        wait_proc_exit "[c]aelestia-niri/run/shell\.qml"
        wait_proc_exit "[c]aelestia-niri/upstream/shell\.qml"
    fi
    pkill -TERM -f "[c]aelestia-winshot-" >/dev/null 2>&1 || true
}

stop_inir() {
    # The unit supervises iNiR with Restart=on-failure: killing only the
    # process makes systemd start iNiR again 5s later, on top of the mode the
    # person picked. Stop the unit first, then clear direct instances.
    systemctl --user stop inir.service >/dev/null 2>&1 || true
    if is_inir_running; then
        pkill -TERM -f "[q]uickshell/inir" >/dev/null 2>&1 || true
        pkill -TERM -f "[i]nir-shell" >/dev/null 2>&1 || true
        wait_proc_exit "[q]uickshell/inir"
        wait_proc_exit "[i]nir-shell"
    fi
}

# 2. Swap shells behind the transition overlay
if [[ "$TARGET_MODE" == "normal" ]]; then
    # Sync Win11 wallpaper if coming from Win11
    if is_win11_running; then
        SYNCED_WP="$(WIN11_CFG="$WIN11_CFG" python3 -c '
import json, os, glob
p = os.environ["WIN11_CFG"]
cache = os.path.expanduser("~/.cache/serpantinum/wallpaper")
try:
    d = json.load(open(p, "r", encoding="utf-8"))
    wb = d.get("waffles", {}).get("background", {})
    bg = d.get("background", {})
    wp = (bg.get("wallpaperPath") if wb.get("useMainWallpaper", True) else wb.get("wallpaperPath")) or bg.get("wallpaperPath") or wb.get("wallpaperPath") or ""
    wp = str(wp).replace("file://", "").strip()
    if wp and os.path.isfile(wp):
        os.makedirs(cache, exist_ok=True)
        name = os.path.basename(wp)
        targets = [f for f in glob.glob(os.path.join(cache, "current_*")) if not f.endswith(("_name", ".png", ".jpg", ".json")) and "search_session" not in f]
        if not targets:
            targets = [os.path.join(cache, "current_eDP-1")]
        for t in targets:
            open(t, "w").write(wp)
            open(t + "_name", "w").write(name)
        print(wp)
except Exception:
    pass
' 2>/dev/null 9>&- || true)"
    fi

    if is_caelestia_running && [[ -f "$CAELESTIA_WP_FILE" ]]; then
        SYNCED_WP="$(tr -d '\r\n' < "$CAELESTIA_WP_FILE" 2>/dev/null || true)"
        [[ -f "$SYNCED_WP" ]] && sync_caelestia_wp_to_serp "$SYNCED_WP"
    fi

    stop_win11
    stop_caelestia
    stop_inir

    echo "serpantinum" > "$ACTIVE_MODE_FILE"
    export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
    export QT_STYLE_OVERRIDE="${QT_STYLE_OVERRIDE:-Darkly}"
    setsid -f "$SERPANTINUMD_BIN" </dev/null >/tmp/serpantinum.log 2>&1 9>&-

    wait_for_shell_ready "wallpaper-bg" "quickshell" "$SYNCED_WP"

elif [[ "$TARGET_MODE" == "win11" ]]; then
    if is_caelestia_running && [[ -f "$CAELESTIA_WP_FILE" ]]; then
        _cae_wp="$(tr -d '\r\n' < "$CAELESTIA_WP_FILE" 2>/dev/null || true)"
        [[ -f "$_cae_wp" ]] && sync_caelestia_wp_to_serp "$_cae_wp"
    fi
    stop_serpantinum
    stop_caelestia
    stop_inir

    SYNCED_WP="$(WIN11_CFG="$WIN11_CFG" python3 -c '
import json, os, glob
p = os.environ["WIN11_CFG"]
cache = os.path.expanduser("~/.cache/serpantinum/wallpaper")
try:
    if os.path.isfile(p):
        with open(p, "r", encoding="utf-8") as f:
            d = json.load(f)
    else:
        d = {}
    d["panelFamily"] = "waffle"
    d["familyCycle"] = ["waffle"]
    waffle_panels = ["wBar", "wBackground", "wBackdrop", "wStartMenu", "wActionCenter", "wNotificationCenter", "wNotificationPopup", "wOnScreenDisplay", "wWidgets", "wTaskView", "wLock", "wPolkit", "wSessionScreen", "iiOnScreenKeyboard", "iiOverlay", "iiRegionSelector", "iiWallpaperSelector"]
    d["enabledPanels"] = waffle_panels
    d.setdefault("waffles", {}).setdefault("background", {}).setdefault("backdrop", {}).setdefault("enable", True)
    wp = ""
    for fpath in sorted(glob.glob(os.path.join(cache, "current_*"))):
        if fpath.endswith(("_name", ".png", ".jpg", ".json")) or "search_session" in fpath:
            continue
        val = open(fpath, "r", encoding="utf-8", errors="ignore").read().strip()
        if val and os.path.isfile(val):
            wp = val
            break
    if wp:
        d.setdefault("background", {})["wallpaperPath"] = wp
        wb = d.setdefault("waffles", {}).setdefault("background", {})
        wb["useMainWallpaper"] = True
        wb["wallpaperPath"] = wp
        print(wp)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    with open(p, "w", encoding="utf-8") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
except Exception:
    pass
' 2>/dev/null 9>&- || true)"

    echo "win11" > "$ACTIVE_MODE_FILE"
    export QT_SCALE_FACTOR=1
    export QT_SCALE_FACTOR_ROUNDING_POLICY=RoundPreferFloor
    export MALLOC_ARENA_MAX=2
    export QT_IMAGEIO_MAXALLOC=128
    setsid -f "$QS_BIN" -p "$WIN11_QML" </dev/null >/tmp/hypr-win11.log 2>&1 9>&-

    wait_for_shell_ready "quickshell:wBackground" "quickshell:bar" "$SYNCED_WP"

elif [[ "$TARGET_MODE" == "caelestia" ]]; then
    # Mode 3 (Real Caelestia Shell)
    SYNCED_WP="$(get_active_wallpaper)"
    stop_serpantinum
    stop_win11
    stop_inir

    if [[ -n "$SYNCED_WP" && -f "$SYNCED_WP" ]]; then
        mkdir -p "$(dirname "$CAELESTIA_WP_FILE")"
        printf '%s\n' "$SYNCED_WP" > "$CAELESTIA_WP_FILE"
        ln -sfn "$SYNCED_WP" "$(dirname "$CAELESTIA_WP_FILE")/current"
    fi

    echo "caelestia" > "$ACTIVE_MODE_FILE"
    # Keep Qt RHI + FFmpeg hardware decode on Intel iGPU (prevent NVIDIA CUDA thread / memory bloat)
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
    setsid -f "$QS_BIN" -p "$CAELESTIA_QML" </dev/null >/tmp/hypr-caelestia.log 2>&1 9>&-

    wait_for_shell_ready "caelestia-background" "caelestia-drawers" "$SYNCED_WP"

    if [[ -n "$SYNCED_WP" && -f "$SYNCED_WP" ]]; then
        "$QS_BIN" -p "$CAELESTIA_QML" ipc call wallpaper set "$SYNCED_WP" >/dev/null 2>&1 9>&- || true
    fi
elif [[ "$TARGET_MODE" == "inir" || "$TARGET_MODE" == "iris" ]]; then
    # Mode 4 (iNiR ii) & Mode 5 (iRiS)
    TARGET_FAMILY="ii"
    [[ "$TARGET_MODE" == "iris" ]] && TARGET_FAMILY="iris"
    echo "$TARGET_MODE" > "$ACTIVE_MODE_FILE"

    stop_serpantinum
    stop_win11
    stop_caelestia
    pkill -TERM -f "[s]erpantinum/modes/win11/orbit-standalone\.qml" >/dev/null 2>&1 || true

    if is_inir_running; then
        set_inir_family "$TARGET_FAMILY"
        "$QS_BIN" -p "$INIR_QML" ipc call panelFamily set "$TARGET_FAMILY" >/dev/null 2>&1 9>&- || true
        # Hold the curtain until the new family actually stands up, otherwise
        # the desktop briefly shows a bare/black backdrop while it swaps.
        _fam_i=0
        while (( _fam_i < 45 )); do
            if [[ "$TARGET_FAMILY" == "iris" ]]; then
                has_layer "quickshell:iris-chassis" && break
            else
                has_layer "quickshell:bar" && break
            fi
            sleep 0.1
            _fam_i=$((_fam_i + 1))
        done
        sleep 0.35
    else
        set_inir_family "$TARGET_FAMILY"

        export MALLOC_ARENA_MAX="2"
        export QT_IMAGEIO_MAXALLOC="128"
        # Strip picker/parent RHI overrides so iNiR's own pragmas (threaded
        # render loop, default backend) apply instead of opengl/basic.
        setsid -f env -u QSG_RHI_BACKEND -u QSG_RENDER_LOOP "$QS_BIN" -p "$INIR_QML" </dev/null >/tmp/hypr-inir.log 2>&1 9>&-

        for _ in $(seq 1 35); do
            if has_layer "quickshell:iiBackdrop" || has_layer "quickshell:iiBackground" || has_layer "quickshell:wBackdrop" || niri msg layers 2>/dev/null | grep -q "quickshell:iris-"; then
                sleep 0.35
                break
            fi
            sleep 0.1
        done
    fi
fi

# Verify the target actually stayed up. If it died during launch (broken
# imports, missing modules, crash), restore Serpantinum instead of leaving
# the bare black desktop behind the curtain.
_target_up=1
case "$TARGET_MODE" in
    normal) is_serpantinum_running || _target_up=0 ;;
    win11) is_win11_running || _target_up=0 ;;
    caelestia) is_caelestia_running || _target_up=0 ;;
    inir|iris) is_inir_running || _target_up=0 ;;
esac
if [[ "$_target_up" -eq 0 && "$TARGET_MODE" != "normal" ]]; then
    echo "[toggle] $(date '+%H:%M:%S') REVERT target=$TARGET_MODE died at launch, restoring serpantinum" >>/tmp/hypr-mode-toggle-debug.log 2>/dev/null || true
    echo "serpantinum" > "$ACTIVE_MODE_FILE"
    export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
    export QT_STYLE_OVERRIDE="${QT_STYLE_OVERRIDE:-Darkly}"
    setsid -f "$SERPANTINUMD_BIN" </dev/null >/tmp/serpantinum.log 2>&1 9>&-
    wait_for_shell_ready "wallpaper-bg" "quickshell" ""
fi

# A D-Bus or stale activation can still bring iNiR up during the swap. iRiS
# must never sit on top of the shell the person picked, so clear it for every
# non-iNiR target before the curtain lifts.
case "$TARGET_MODE" in
    inir|iris) ;;
    *) stop_inir ;;
esac

# 3. Fade out the transition curtain
"$QS_BIN" -p "$TRANSITION_QML" ipc call transition finish >/dev/null 2>&1 9>&- || true
# The curtain must never outlive the switch (a stuck near-black overlay is the
# "mode opens black" bug): if finish did not dismiss it promptly, kill it.
for _ in $(seq 1 20); do
    pgrep -f "[s]erpantinum/modes/transition/shell\.qml" >/dev/null 2>&1 || break
    sleep 0.05
done
if pgrep -f "[s]erpantinum/modes/transition/shell\.qml" >/dev/null 2>&1; then
    pkill -TERM -f "[s]erpantinum/modes/transition/shell\.qml" >/dev/null 2>&1 || true
    sleep 0.3
    pkill -KILL -f "[s]erpantinum/modes/transition/shell\.qml" >/dev/null 2>&1 || true
fi
rm -f "$BG_SNAP" 2>/dev/null || true
flock -u 9
exec 9>&-
