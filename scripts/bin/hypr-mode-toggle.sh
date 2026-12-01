#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"
# Unified 2-Mode UI Toggle for Hyprland / Niri
# Mode 1: Serpantinum UI ($SHELL_ROOT/src/quickshell/Shell.qml)
# Mode 2: Windows 11 UI  ($SHELL_ROOT/modes/win11/shell.qml)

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
TRANSITION_QML="$SHELL_ROOT/modes/transition/shell.qml"
WIN11_CFG="$CONFIG_DIR/win11-config.json"
ACTIVE_MODE_FILE="$CONFIG_DIR/active-mode"
QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
SERPANTINUMD_BIN="$(command -v serpantinumd || echo "$HOME/.local/bin/serpantinumd")"
LOCK_FILE="/tmp/hypr-mode-switch.lock"

mkdir -p "$CONFIG_DIR"

# Prevent rapid double-presses while switching (close fd 9 on all children!)
exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    exit 0
fi

is_win11_running() {
    pgrep -f "[s]erpantinum/modes/win11/shell\.qml" >/dev/null 2>&1
}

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
    # Let the 140ms _overlayOpacity fade-in finish so the curtain is 100% opaque
    sleep 0.20
}

# Wait cleanly for an old shell process pattern to exit (avoids overlap & GPU contention)
wait_proc_exit() {
    local pat="$1" i
    for i in $(seq 1 30); do
        pgrep -f "$pat" >/dev/null 2>&1 || return 0
        sleep 0.05
    done
    pkill -KILL -f "$pat" >/dev/null 2>&1 || true
    sleep 0.05
}

# Check if the current wallpaper is a video (needs a brief extra settle for first decoded frame)
is_video_wallpaper() {
    local wp="$1"
    [[ "${wp,,}" =~ \.(mp4|webm|mkv|mov|m4v|gif)$ ]]
}

# Wait until the new shell has mapped both its wallpaper and bar layers on Niri/Hyprland,
# then give it a moment to paint its first frame so the curtain never reveals a black desktop.
wait_for_shell_ready() {
    local wp_ns="$1" bar_ns="$2" wp_path="$3" i
    for i in $(seq 1 60); do
        if has_layer "$wp_ns"; then
            if [[ -z "$bar_ns" ]] || has_layer "$bar_ns"; then
                break
            fi
            # If bar is disabled (e.g. waybar engine), don't stall forever once wallpaper is up
            if (( i >= 28 )); then
                break
            fi
        fi
        sleep 0.1
    done
    if is_video_wallpaper "$wp_path"; then
        sleep 0.80
    else
        sleep 0.40
    fi
}

if is_win11_running; then
    TARGET_MODE="normal"
else
    TARGET_MODE="win11"
fi

# 1. Capture a fast low-res snapshot for the blurred frosted curtain, then show Fluent Acrylic overlay
BG_SNAP="/tmp/hypr-transition-bg.png"
grim -s 0.35 "$BG_SNAP" >/dev/null 2>&1 9>&- || BG_SNAP=""

pkill -f "[s]erpantinum/modes/transition/shell\.qml" >/dev/null 2>&1 || true
HYPR_TARGET_MODE="$TARGET_MODE" HYPR_TRANSITION_BG="$BG_SNAP" nohup "$QS_BIN" -p "$TRANSITION_QML" >/tmp/hypr-transition.log 2>&1 9>&- &
TRANSITION_PID=$!
disown

# Wait until the curtain is actually mapped and opaque on Niri/Hyprland
wait_for_transition_mapped

SYNCED_WP=""

# 2. Swap shells behind the transition overlay
if [[ "$TARGET_MODE" == "normal" ]]; then
    # Mode 2 (Windows 11) -> Mode 1 (Serpantinum)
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

    pkill -TERM -f "[s]erpantinum/modes/win11/" >/dev/null 2>&1 || true
    wait_proc_exit "[s]erpantinum/modes/win11/"

    echo "serpantinum" > "$ACTIVE_MODE_FILE"
    export QT_QPA_PLATFORMTHEME="${QT_QPA_PLATFORMTHEME:-qt6ct}"
    export QT_STYLE_OVERRIDE="${QT_STYLE_OVERRIDE:-Darkly}"
    nohup "$SERPANTINUMD_BIN" >/tmp/serpantinum.log 2>&1 9>&- &
    disown

    wait_for_shell_ready "wallpaper-bg" "quickshell" "$SYNCED_WP"
else
    # Mode 1 (Serpantinum) -> Mode 2 (Windows 11 UI)
    if command -v serpantinum >/dev/null 2>&1; then
        serpantinum kill >/dev/null 2>&1 9>&- || true
    fi
    pkill -TERM -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1 || true
    pkill -TERM -f "[s]erpantinumd" >/dev/null 2>&1 || true
    wait_proc_exit "[s]erpantinum/src/quickshell/Shell\.qml"

    # Always enforce Windows 11 UI (waffle) only AND sync Serpantinum current wallpaper into win11-config.json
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
    nohup "$QS_BIN" -p "$WIN11_QML" >/tmp/hypr-win11.log 2>&1 9>&- &
    disown

    wait_for_shell_ready "quickshell:wBackground" "quickshell:bar" "$SYNCED_WP"
fi

# 3. Trigger smooth fade-out of the transition overlay and wait for it to finish cleanly
"$QS_BIN" -p "$TRANSITION_QML" ipc call transition finish >/dev/null 2>&1 9>&- || kill "$TRANSITION_PID" 2>/dev/null || true
for _ in $(seq 1 16); do
    kill -0 "$TRANSITION_PID" 2>/dev/null || break
    sleep 0.05
done
rm -f "$BG_SNAP" 2>/dev/null || true
flock -u 9
exec 9>&-
