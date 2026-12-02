#!/usr/bin/env bash

if [[ "${BASH_SOURCE[0]}" == */* ]]; then
    SCRIPT_DIR="$(cd -- "${BASH_SOURCE[0]%/*}" 2>/dev/null && pwd -P)"
else
    SCRIPT_DIR="$(pwd -P)"
fi
SHELL_ROOT="$(cd -- "$SCRIPT_DIR/../.." 2>/dev/null && pwd -P)"

source "$SCRIPT_DIR/caching.sh" 2>/dev/null || true
source "$SCRIPT_DIR/config.sh" 2>/dev/null || true
source "$SCRIPT_DIR/i18n.sh" 2>/dev/null || true

ACTION="$1"
TARGET="$2"
SUBTARGET="$3"

# Workspace wheel scrolling: read fresh state from the compositor so the bar
# never uses a stale active workspace index. TARGET = prev | next.
if [[ "$ACTION" == "workspace-scroll" ]]; then
    settings="$HOME/.config/serpantinum/settings.json"
    count=$(jq -r '.bar.workspaceCount // 9' "$settings" 2>/dev/null)
    [[ -z "$count" || ! "$count" =~ ^[0-9]+$ ]] && count=9
    count=$(( count > 9 ? 9 : (count < 2 ? 2 : count) ))
    dynamic=$(jq -r '.bar.hideEmptyWorkspaces // false' "$settings" 2>/dev/null)
    wrap=$(jq -r '.bar.workspaceWrap // false' "$settings" 2>/dev/null)

    cur=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.id // 1' 2>/dev/null)
    [[ -z "$cur" || ! "$cur" =~ ^[0-9]+$ ]] && cur=1
    # Special workspaces (e.g. 98/99 from the redactor) are not part of 1-9.
    if (( cur < 1 || cur > count )); then exit 0; fi

    # Hyprland 0.57 uses Lua-style dispatch.
    focus_ws() { hyprctl dispatch "hl.dsp.focus({ workspace = $1 })" >/dev/null 2>&1; }

    maxocc=$(hyprctl workspaces -j 2>/dev/null \
        | jq -r --argjson c "$count" '[.[] | select(.windows > 0 and .id >= 1 and .id <= $c) | .id] | max // 0' 2>/dev/null)
    [[ -z "$maxocc" || ! "$maxocc" =~ ^[0-9]+$ ]] && maxocc=0
    limit=$((maxocc + 1))
    (( limit < 1 )) && limit=1
    (( limit > count )) && limit=$count

    if [[ "$TARGET" == "prev" ]]; then
        n=$((cur - 1))
        (( n < 1 )) && {
            [[ "$wrap" != "true" ]] && exit 0
            n=$limit
        }
    else
        n=$((cur + 1))
        (( n > limit )) && {
            [[ "$wrap" != "true" ]] && exit 0
            n=1
        }
    fi
    focus_ws "$n"
    exit 0
fi

_is_win11_mode() {
    if [[ "$MAIN_QML" == */modes/win11/shell.qml ]]; then
        return 0
    fi
    local mode_file="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode"
    local mode
    mode="$(tr -d '[:space:]' < "$mode_file" 2>/dev/null)"
    [[ "$mode" == "win11" ]]
}

_is_caelestia_mode() {
    if [[ "$MAIN_QML" == */modes/caelestia/shell.qml ]]; then
        return 0
    fi
    local mode_file="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/active-mode"
    local mode
    mode="$(tr -d '[:space:]' < "$mode_file" 2>/dev/null)"
    [[ "$mode" == "caelestia" ]]
}

_send_caelestia_ipc() {
    local action="$1"
    local target="$2"
    local cae_qml="$SHELL_ROOT/modes/caelestia/shell.qml"
    local cae_pfx="$HOME/.local/opt/caelestia-niri"
    export QML_IMPORT_PATH="$cae_pfx/qml:$cae_pfx/lib/qt6/qml:$cae_pfx/lib64/qt6/qml"
    export LD_LIBRARY_PATH="$cae_pfx/lib:$cae_pfx/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    export CAELESTIA_LIB_DIR="$cae_pfx/lib/caelestia"

    local t="${target,,}"
    local drawer=""
    case "$t" in
        launcher|start|app-launcher|search|wallpaper|wallpapers) drawer="launcher" ;;
        dashboard) drawer="dashboard" ;;
        sidebar|control-center|controlcenter|quicksettings|quick-settings|notifications|notification|notification-center) drawer="sidebar" ;;
        system|utilities) drawer="utilities" ;;
        session|exit) drawer="session" ;;
        settings) quickshell -p "$cae_qml" ipc call nexus open 2>&1; return $? ;;
        clipboard) quickshell -p "$cae_qml" ipc call drawers toggle launcher 2>&1; return $? ;;
        overlay) return 0 ;;
    esac

    if [[ -n "$drawer" ]]; then
        local is_open
        is_open="$(quickshell -p "$cae_qml" ipc call drawers isOpen "$drawer" 2>/dev/null | tr -d '[:space:]')"
        if [[ "$action" == "open" && "$is_open" == "1" ]]; then
            return 0
        elif [[ "$action" == "close" && "$is_open" == "0" ]]; then
            return 0
        fi
        quickshell -p "$cae_qml" ipc call drawers toggle "$drawer" 2>&1
        return $?
    fi

    if [[ "$action" == "close" ]]; then
        for d in launcher dashboard sidebar utilities session; do
            if [[ "$(quickshell -p "$cae_qml" ipc call drawers isOpen "$d" 2>/dev/null | tr -d '[:space:]')" == "1" ]]; then
                quickshell -p "$cae_qml" ipc call drawers toggle "$d" >/dev/null 2>&1 || true
            fi
        done
        return 0
    fi
    return 0
}

_resolve_win11_target() {
    local raw_target="$1"
    local action="$2"
    local win11_qml="$3"
    local mapped=""

    case "${raw_target,,}" in
        launcher|start|app-launcher|search)
            mapped="search"
            ;;
        wallpaper|wallpapers)
            mapped="wallpaperSelector"
            ;;
        notifications|notification|notification-center)
            mapped="notifications"
            ;;
        clipboard)
            mapped="clipboard"
            ;;
        overlay)
            mapped="overlay"
            ;;
        sidebar|control-center|controlcenter|quicksettings|quick-settings)
            mapped="sidebar"
            ;;
        *)
            mapped="$raw_target"
            ;;
    esac

    local registry_file=""
    for candidate in \
        "$SHELL_ROOT/modes/win11/scripts/lib/ipc-registry.sh" \
        "$SCRIPT_DIR/ipc-registry.sh" \
        "$SHELL_ROOT/scripts/ipc-registry.sh"; do
        if [[ -f "$candidate" ]]; then
            registry_file="$candidate"
            break
        fi
    done

    if [[ -n "$registry_file" ]]; then
        local reg_keys
        reg_keys="$(grep -oE '\["[^":]+:[^"]+"\]' "$registry_file" 2>/dev/null | tr -d '[]"')"
        if ! grep -Fxq "${mapped}:${action}" <<< "$reg_keys"; then
            local ci_match
            ci_match="$(awk -F: -v t="${mapped,,}" -v a="$action" 'tolower($1) == t && $2 == a { print $1; exit }' <<< "$reg_keys")"
            if [[ -n "$ci_match" ]]; then
                mapped="$ci_match"
            else
                local desc_match
                desc_match="$(awk -F'"' -v t="${raw_target,,}" -v a="$action" '
                    $2 ~ (":" a "$") && tolower($4) ~ t {
                        split($2, k, ":");
                        print k[1];
                        exit
                    }' "$registry_file" 2>/dev/null)"
                [[ -n "$desc_match" ]] && mapped="$desc_match"
            fi
        fi
    fi

    local show_out
    if show_out="$(quickshell -p "$win11_qml" ipc show 2>/dev/null)"; then
        local live_targets
        live_targets="$(awk '/^target / { print $2 }' <<< "$show_out")"
        if [[ -n "$live_targets" ]]; then
            if grep -Fxq "$mapped" <<< "$live_targets"; then
                printf '%s' "$mapped"
                return 0
            fi
            local live_ci
            live_ci="$(awk -v t="${mapped,,}" 'tolower($0) == t { print $0; exit }' <<< "$live_targets")"
            if [[ -n "$live_ci" ]]; then
                printf '%s' "$live_ci"
                return 0
            fi
            echo "qs_manager: IPC target '$raw_target' (mapped: '$mapped') not found in win11 shell (available: $(tr '\n' ' ' <<< "$live_targets"))" >&2
            return 1
        fi
    fi

    printf '%s' "$mapped"
    return 0
}

send_qs_ipc() {
    local action="$1"
    local target="$2"
    local subtarget="$3"
    local out=""
    local rc=0

    if _is_caelestia_mode; then
        out="$(_send_caelestia_ipc "$action" "$target")"
        rc=$?
    elif _is_win11_mode; then
        local win11_qml="${MAIN_QML:-$SHELL_ROOT/modes/win11/shell.qml}"

        if [[ "$action" == "close" && -z "$target" ]]; then
            quickshell -p "$win11_qml" ipc call search close >/dev/null 2>&1 || true
            return 0
        fi

        if [[ "$action" != "open" && "$action" != "close" && "$action" != "toggle" && -n "$target" ]]; then
            local tmp="$action"
            action="$target"
            target="$tmp"
        fi

        local qs_target
        qs_target="$(_resolve_win11_target "$target" "$action" "$win11_qml")" || return 1

        if [[ -n "$subtarget" ]]; then
            out="$(quickshell -p "$win11_qml" ipc call "$qs_target" "$action" "$subtarget" 2>&1)"
        else
            out="$(quickshell -p "$win11_qml" ipc call "$qs_target" "$action" 2>&1)"
        fi
        rc=$?
    elif [[ -n "$MAIN_QML" ]]; then
        out="$(quickshell -p "$MAIN_QML" ipc call main handleCommand "$@" 2>&1)"
        rc=$?
    else
        out="$(quickshell ipc call main handleCommand "$@" 2>&1)"
        rc=$?
    fi

    if (( rc != 0 )) || [[ "$out" == *"not found"* || "$out" == *"No running instances"* ]]; then
        echo "qs_manager: IPC call failed for target '${target:-main}' action '${action}': ${out:-exit code $rc}" >&2
        return $(( rc != 0 ? rc : 1 ))
    fi
    return 0
}

log_widget_launch() {
    local target="$1"
    [[ -z "$target" ]] && return

    local app_name="$target"
    if command -v t &>/dev/null; then
        case "$target" in
            wallpaper) app_name="$(t "widgets.wallpaper.name")" ;;
            network) app_name="$(t "widgets.network.name")" ;;
            volume) app_name="$(t "widgets.volume.name")" ;;
            settings) app_name="$(t "widgets.guide.name")" ;;
            calendar) app_name="$(t "widgets.calendar.name")" ;;
            music) app_name="$(t "widgets.music.name")" ;;
            notifications) app_name="$(t "widgets.notifications.name")" ;;
            system) app_name="$(t "widgets.system.name")" ;;
        esac
    fi

    if command -v serpantinum-core &>/dev/null; then
        serpantinum-core launcher log "$target" >/dev/null 2>&1 &
        if [[ -n "$app_name" && "$app_name" != "$target" && "$app_name" != "widgets."* ]]; then
            serpantinum-core launcher log "$app_name" >/dev/null 2>&1 &
        fi
    fi
}

if [[ "$ACTION" == "workspace" ]]; then
    if [[ "$2" =~ ^[0-9]+$ ]]; then
        ACTION="$2"
        TARGET="$3"
        SUBTARGET="$4"
    elif [[ "$3" =~ ^[0-9]+$ ]]; then
        ACTION="$3"
        TARGET="$2"
        SUBTARGET="$4"
    elif [[ "$4" =~ ^[0-9]+$ ]]; then
        ACTION="$4"
        TARGET="$2"
        SUBTARGET="$3"
    else
        ACTION="$2"
        TARGET="$3"
        SUBTARGET="$4"
    fi
fi

if [[ "$ACTION" =~ ^[0-9]+$ ]]; then
    if (( ACTION < 1 )); then
        exit 0
    fi

    DE="${XDG_CURRENT_DESKTOP:-${DESKTOP_SESSION:-}}"
    DE="${DE,,}"

    if [[ "$DE" == *"niri"* ]] || [[ -n "${NIRI_SOCKET:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            niri msg action move-window-to-workspace "$ACTION" >/dev/null 2>&1 &
        else
            niri msg action focus-workspace "$ACTION" >/dev/null 2>&1 &
        fi
    elif [[ "$DE" == *"mango"* ]] || [[ -n "${MANGO_INSTANCE_SIGNATURE:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            { mmsg dispatch "tag,$ACTION" && mmsg dispatch "view,$ACTION"; } >/dev/null 2>&1 &
        else
            mmsg dispatch "view,$ACTION" >/dev/null 2>&1 &
        fi
    elif [[ "$DE" == *"sway"* ]] || [[ -n "${SWAYSOCK:-}" ]]; then
        if [[ "$TARGET" == "move" ]]; then
            swaymsg move container to workspace number "$ACTION" >/dev/null 2>&1 &
        else
            swaymsg workspace number "$ACTION" >/dev/null 2>&1 &
        fi
    else
        # Dynamic workspaces (toggle in Settings → Bar → Workspaces):
        # shortcut N focuses the Nth occupied workspace, or the next free one.
        dyn=$(jq -r '.bar.hideEmptyWorkspaces // false' "$HOME/.config/serpantinum/settings.json" 2>/dev/null)
        if [[ "$dyn" == "true" ]] && command -v jq >/dev/null 2>&1; then
            occupied=$(hyprctl workspaces -j 2>/dev/null | jq -r 'sort_by(.id)[] | select(.windows > 0 and .id >= 1 and .id <= 9) | .id' 2>/dev/null)
            n=1
            mapped=""
            for id in $occupied; do
                if (( n == ACTION )); then mapped="$id"; break; fi
                n=$((n + 1))
            done
            if [[ -z "$mapped" ]]; then
                for i in $(seq 1 9); do
                    if ! echo "$occupied" | grep -qw "$i"; then mapped="$i"; break; fi
                done
                [[ -z "$mapped" ]] && mapped="$ACTION"
            fi
            ACTION="$mapped"
        fi
        if [[ "$TARGET" == "move" ]]; then
            hyprctl dispatch movetoworkspace "$ACTION" >/dev/null 2>&1 || hyprctl dispatch 'hl.dsp.window.move({ workspace = "'"$ACTION"'" })' >/dev/null 2>&1 &
        else
            hyprctl dispatch workspace "$ACTION" >/dev/null 2>&1 || hyprctl dispatch 'hl.dsp.focus({ workspace = "'"$ACTION"'" })' >/dev/null 2>&1 &
        fi
    fi

    send_qs_ipc "close" "" "" &

    exit 0
fi

SRC_DIR="${WALLPAPER_DIR:-${srcdir:-$HOME/Pictures/Wallpapers}}"
THUMB_DIR="$QS_CACHE_WALLPAPER/thumbs"
PREP_LOCK="$QS_RUN_DIR/wallpaper_prep.lock"

export MAGICK_THREAD_LIMIT=1

QS_NETWORK_CACHE="$QS_CACHE_NETWORK"
NETWORK_MODE_FILE="$QS_NETWORK_CACHE/mode"


MANIFEST="$THUMB_DIR/.manifest"

build_manifest() {
    find "$THUMB_DIR" -maxdepth 1 -type f ! -name '.source_dir' ! -name '.manifest' \
        -printf "%f\n" | sort > "$MANIFEST"
}

handle_wallpaper_prep() {
    [[ -d "$THUMB_DIR" ]] || mkdir -p "$THUMB_DIR"

    (
        if [[ -f "$PREP_LOCK" ]]; then
            if kill -0 "$(cat "$PREP_LOCK")" 2>/dev/null; then
                exit 0
            fi
        fi
        echo $BASHPID > "$PREP_LOCK"

        export THUMB_DIR SRC_DIR MANIFEST MAGICK_THREAD_LIMIT=1

        THUMB_SOURCE_FILE="$THUMB_DIR/.source_dir"
        if [[ -f "$THUMB_SOURCE_FILE" ]]; then
            read -r CACHED_SRC < "$THUMB_SOURCE_FILE"
            if [[ "$CACHED_SRC" != "$SRC_DIR" ]]; then
                find "$THUMB_DIR" -maxdepth 1 -type f \
                    ! -name '.source_dir' ! -name '.manifest' -delete
                echo "$SRC_DIR" > "$THUMB_SOURCE_FILE"
                > "$MANIFEST"
            fi
        else
            echo "$SRC_DIR" > "$THUMB_SOURCE_FILE"
            > "$MANIFEST"
        fi

        [[ ! -f "$MANIFEST" ]] && build_manifest

        SRC_LIST=$(mktemp)
        find "$SRC_DIR" -maxdepth 1 -type f \
            \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \
               -o -iname "*.gif" -o -iname "*.mp4" -o -iname "*.mkv" \
               -o -iname "*.mov" -o -iname "*.webm" \) \
            -printf "%f\n" | sort > "$SRC_LIST"

        comm -23 <(sed 's/^000_//' "$MANIFEST" | sort) "$SRC_LIST" | while read -r orphan; do
            rm -f "$THUMB_DIR/$orphan" "$THUMB_DIR/000_$orphan"
            sed -i "/^${orphan}$/d;/^000_${orphan}$/d" "$MANIFEST"
        done

        while IFS= read -r filename; do
            img="$SRC_DIR/$filename"
            [[ -f "$img" ]] || continue

            extension="${filename##*.}"

            if [[ "${extension,,}" == "webp" ]]; then
                new_img="${img%.*}.jpg"
                magick "$img" "$new_img" && rm -f "$img"
                img="$new_img"
                filename="$(basename "$img")"
                extension="jpg"
            fi

            if [[ "${extension,,}" =~ ^(mp4|mkv|mov|webm)$ ]]; then
                thumb="$THUMB_DIR/000_$filename"
                [[ -f "$THUMB_DIR/$filename" ]] && rm -f "$THUMB_DIR/$filename"
                if [[ ! -f "$thumb" ]]; then
                    ffmpeg -y -ss 00:00:05 -i "$img" -vframes 1 \
                        -threads 1 -f image2 -q:v 2 "$thumb" >/dev/null 2>&1 || rm -f "$thumb"
                    [[ -f "$thumb" ]] && echo "000_$filename" >> "$MANIFEST"
                fi
            else
                thumb="$THUMB_DIR/$filename"
                if [[ ! -f "$thumb" ]]; then
                    magick "$img" -resize x420 -quality 70 "$thumb" >/dev/null 2>&1 || rm -f "$thumb"
                    [[ -f "$thumb" ]] && echo "$filename" >> "$MANIFEST"
                fi
            fi
        done < <(comm -23 "$SRC_LIST" <(sed 's/^000_//' "$MANIFEST" | sort))

        rm -f "$SRC_LIST" "$PREP_LOCK"
    ) </dev/null >/dev/null 2>&1 &
}

if [[ "$ACTION" == "close" ]]; then
    send_qs_ipc "close" "" ""
    exit $?
fi

if [[ ( "$ACTION" == "open" || "$ACTION" == "toggle" ) && "$TARGET" == "autohide" ]]; then
    echo "qs_manager: 'msg $ACTION autohide' is deprecated, use 'msg bar autohide' instead" >&2
    ACTION="bar"
fi

case "$ACTION $TARGET" in
    "notifications clear"|"network airplane"|"bar autohide")
        send_qs_ipc "$ACTION" "$TARGET" ""
        exit $?
        ;;
esac

if [[ "$ACTION" == "guide" || "$ACTION" == "settings" ]]; then
    [[ "$ACTION" == "guide" ]] && echo "qs_manager: 'guide' is deprecated, use 'settings' instead" >&2
    SUBTARGET="$TARGET"
    TARGET="settings"
    ACTION="open"
fi

if [[ ( "$ACTION" == "open" || "$ACTION" == "toggle" ) && ( "$TARGET" == "settings" || "$TARGET" == "guide" ) ]]; then
    [[ "$TARGET" == "guide" ]] && echo "qs_manager: 'guide' is deprecated, use 'settings' instead" >&2
    log_widget_launch "settings" &
    exec bash "$SCRIPT_DIR/settings.sh" "$ACTION" "$SUBTARGET"
fi

if [[ "$ACTION" == "open" || "$ACTION" == "toggle" ]]; then
    log_widget_launch "$TARGET" &
    case "$TARGET" in
        network)
            [[ -d "$QS_NETWORK_CACHE" ]] || mkdir -p "$QS_NETWORK_CACHE"
            [[ -n "$SUBTARGET" ]] && echo "$SUBTARGET" > "$NETWORK_MODE_FILE"
            ;;
        wallpaper)
            handle_wallpaper_prep
            SUBTARGET=""
            ;;
    esac
    send_qs_ipc "$ACTION" "$TARGET" "$SUBTARGET"
    exit $?
fi
