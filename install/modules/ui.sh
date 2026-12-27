#!/usr/bin/env bash

# ─────────────────────────────────────────────────────────────────────────────
#  Kanekira-Shell installer UI
# ─────────────────────────────────────────────────────────────────────────────

RESET=$'\e[0m'
BOLD=$'\e[1m'
DIM=$'\e[2m'
C_BLUE=$'\e[34m'
C_CYAN=$'\e[36m'
C_GREEN=$'\e[32m'
C_YELLOW=$'\e[33m'
C_RED=$'\e[31m'
C_MAGENTA=$'\e[35m'

UI_TRUECOLOR=false
case "${COLORTERM,,}" in *truecolor*|*24bit*) UI_TRUECOLOR=true ;; esac
case "$TERM" in xterm-kitty|foot*|alacritty*|wezterm*|xterm-ghostty) UI_TRUECOLOR=true ;; esac

UI_UTF8=false
[[ "$(locale charmap 2>/dev/null)" == "UTF-8" ]] && UI_UTF8=true

# Linux virtual console (fresh TTY install): no truecolor, limited glyphs.
UI_BASIC=false
[[ "$TERM" == "linux" || "$UI_UTF8" != true ]] && UI_BASIC=true
[[ "$UI_BASIC" == true ]] && UI_TRUECOLOR=false

_rgb() { printf '\e[38;2;%d;%d;%dm' "$1" "$2" "$3"; }

if [[ "$UI_TRUECOLOR" == true ]]; then
    U_ACC=$(_rgb 203 166 247)     # mauve
    U_ACC2=$(_rgb 137 220 235)    # sky
    U_OK=$(_rgb 166 227 161)
    U_WARN=$(_rgb 249 226 175)
    U_ERR=$(_rgb 243 139 168)
    U_MUTED=$(_rgb 127 132 156)
    U_BORDER=$(_rgb 88 91 112)
    U_TEXT=$(_rgb 205 214 244)
else
    U_ACC=$'\e[35m'
    U_ACC2=$'\e[36m'
    U_OK=$'\e[32m'
    U_WARN=$'\e[33m'
    U_ERR=$'\e[31m'
    U_MUTED=$'\e[90m'
    U_BORDER=$'\e[90m'
    U_TEXT=$'\e[97m'
fi

if [[ "$UI_BASIC" == true ]]; then
    G_TL="┌"; G_TR="┐"; G_BL="└"; G_BR="┘"
    G_ON="*"; G_OFF="o"; G_PTR=">"; G_SEC="#"; G_OK="+"; G_WARN="!"; G_DOT="|"; G_RE="~"
    G_HINT="Up/Down move | Enter select | 1-9 jump | q quit"
else
    G_TL="╭"; G_TR="╮"; G_BL="╰"; G_BR="╯"
    G_ON="●"; G_OFF="○"; G_PTR="❯"; G_SEC="◆"; G_OK="✔"; G_WARN="⚠"; G_DOT="·"; G_RE="↻"
    G_HINT="↑↓ move  ·  ⏎ select  ·  1-9 jump  ·  q quit"
fi

UI_W=76
UI_M=""

ENABLE_TELEMETRY=false
INSTALL_FULL_WALLPAPERS=true
SELECTED_COMPOSITORS=()
DETECTED_COMPOSITOR_LABEL=""
MULTIPLE_COMPOSITORS_DETECTED=false
UNSUPPORTED_COMPOSITOR_DETECTED=false
IS_REINSTALL=false

OPT_SDDM=true
REPLACE_DM=false
SDDM_WAYLAND="$PM_SDDM_WAYLAND_DEFAULT"

USER_NAME="${USER:-$(whoami)}"
OS_NAME=$(grep '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2 | tr -d '"')
[[ -z "$OS_NAME" ]] && OS_NAME="$(t "installer.os.default_os")"
CPU_INFO=$(grep -m 1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2 | xargs || true)
[[ -z "$CPU_INFO" ]] && CPU_INFO="$(t "installer.os.unknown_cpu")"

GPU_RAW=$(lspci -nn 2>/dev/null | grep -iE 'vga|3d|display' || true)
GPU_LIST=()
while IFS= read -r _gpu; do
    _gpu=$(printf '%s' "$_gpu" | cut -d: -f3- | sed -E 's/ \(rev [0-9a-f]+\)//g; s/ \[[0-9a-f]{4}:[0-9a-f]{4}\]//g; s/ Corporation//; s/^ +//')
    [[ -n "$_gpu" ]] && GPU_LIST+=("$_gpu")
done <<< "$GPU_RAW"
[[ ${#GPU_LIST[@]} -eq 0 ]] && GPU_LIST=("$(t "installer.os.unknown_gpu")")
GPU_INFO="${GPU_LIST[0]}"

# ── drawing helpers ──────────────────────────────────────────────────────────

ui_update_margin() {
    local cols
    cols=$(tput cols 2>/dev/null || echo 80)
    [[ "$cols" =~ ^[0-9]+$ ]] || cols=80
    local pad=$(( (cols - UI_W) / 2 ))
    (( pad < 0 )) && pad=0
    printf -v UI_M '%*s' "$pad" ""
}

# Visible length of a string (ANSI and OSC-8 links stripped).
vis_len() {
    local s
    s=$(printf '%s' "$1" | sed -E $'s/\x1b\\[[0-9;]*m//g; s/\x1b\\]8;;[^\a]*\a//g')
    printf '%d' "${#s}"
}

trunc() {
    local s="$1" n="$2"
    if (( ${#s} > n )); then
        printf '%s…' "${s:0:$(( n - 1 ))}"
    else
        printf '%s' "$s"
    fi
}

repeat_char() {
    local ch="$1" n="$2" out=""
    (( n <= 0 )) && return
    printf -v out '%*s' "$n" ""
    printf '%s' "${out// /$ch}"
}

# Gradient-coloured text (falls back to a single accent colour).
grad() {
    local s="$1"
    if [[ "$UI_TRUECOLOR" != true ]]; then
        printf '%s%s%s' "$U_ACC" "$s" "$RESET"
        return
    fi
    local r1=$2 g1=$3 b1=$4 r2=$5 g2=$6 b2=$7
    local n=${#s} i r g b out="" ch
    (( n < 2 )) && n=2
    for (( i = 0; i < ${#s}; i++ )); do
        ch="${s:i:1}"
        if [[ "$ch" == " " ]]; then out+=" "; continue; fi
        r=$(( r1 + (r2 - r1) * i / (n - 1) ))
        g=$(( g1 + (g2 - g1) * i / (n - 1) ))
        b=$(( b1 + (b2 - b1) * i / (n - 1) ))
        out+=$'\e[38;2;'"$r;$g;$b"'m'"$ch"
    done
    printf '%s%s' "$out" "$RESET"
}

box_top() {
    local title="$1"
    local inner=$(( UI_W - 2 ))
    if [[ -n "$title" ]]; then
        local tl
        tl=$(vis_len "$title")
        printf '\r\033[K%s%s%s─ %s%s%s %s%s%s\n' "$UI_M" "$U_BORDER" "$G_TL" "$BOLD$U_ACC" "$title" "$RESET" "$U_BORDER" "$(repeat_char ─ $(( inner - tl - 3 )))$G_TR" "$RESET"
    else
        printf '\r\033[K%s%s%s%s%s%s\n' "$UI_M" "$U_BORDER" "$G_TL" "$(repeat_char ─ "$inner")" "$G_TR" "$RESET"
    fi
}

box_line() {
    local content="$1"
    local inner=$(( UI_W - 4 ))
    local l
    l=$(vis_len "$content")
    local pad=$(( inner - l ))
    (( pad < 0 )) && pad=0
    printf '\r\033[K%s%s│%s %s%*s %s│%s\n' "$UI_M" "$U_BORDER" "$RESET" "$content" "$pad" "" "$U_BORDER" "$RESET"
}

box_sep() {
    printf '\r\033[K%s%s├%s┤%s\n' "$UI_M" "$U_BORDER" "$(repeat_char ─ $(( UI_W - 2 )))" "$RESET"
}

box_bottom() {
    printf '\r\033[K%s%s%s%s%s%s\n' "$UI_M" "$U_BORDER" "$G_BL" "$(repeat_char ─ $(( UI_W - 2 )))" "$G_BR" "$RESET"
}

kv() {
    # kv <label> <value> [label-width]
    local w="${3:-9}"
    printf '%s%-*s%s %s%s%s' "$U_MUTED" "$w" "$1" "$RESET" "$U_TEXT" "$2" "$RESET"
}

pill_on()  { printf '%s%s %s%s' "$U_OK" "$G_ON" "$1" "$RESET"; }
pill_off() { printf '%s%s %s%s' "$U_MUTED" "$G_OFF" "$1" "$RESET"; }

strip_label() {
    # "=== Title ===" -> "Title", " (installed)" -> "installed", "User:" -> "User"
    local s="$1"
    s="${s//=/}"; s="${s//(/}"; s="${s//)/}"; s="${s%:}"
    s="$(printf '%s' "$s" | xargs)"
    printf '%s' "$s"
}

section_header() {
    printf '\r\033[K%s  %s%s %s%s\n' "$UI_M" "$BOLD$U_ACC" "$G_SEC" "$1" "$RESET"
    printf '\r\033[K%s  %s%s%s\n' "$UI_M" "$U_BORDER" "$(repeat_char ─ $(( UI_W - 4 )))" "$RESET"
}

ui_error() {
    printf '\n\r\033[K%s  %s%s %s%s\n' "$UI_M" "$BOLD$U_ERR" "$G_WARN" "$1" "$RESET"
}

# render_menu <cursor> <divider-index|-1> <items...>
# Item format: "N. label" optionally followed by a TAB and a status string.
# Sets RENDERED_LINES to the number of lines printed.
RENDERED_LINES=0
render_menu() {
    local cursor="$1" divider="$2"
    shift 2
    local items=("$@")
    local col=46
    local lines=0 i

    for i in "${!items[@]}"; do
        if [[ "$i" -eq "$divider" ]]; then
            printf '\r\033[K%s    %s%s%s\n' "$UI_M" "$U_BORDER" "$(repeat_char ┄ $(( UI_W - 8 )))" "$RESET"
            lines=$(( lines + 1 ))
        fi

        local raw="${items[$i]}"
        local main="${raw%%$'\t'*}"
        local status=""
        [[ "$raw" == *$'\t'* ]] && status="${raw#*$'\t'}"
        local num="${main%%. *}"
        local label="${main#*. }"

        local ll pad
        ll=$(vis_len "$label")
        pad=$(( col - ll ))
        (( pad < 1 )) && pad=1

        if [[ "$i" -eq "$cursor" ]]; then
            printf '\r\033[K%s  %s%s %s%s  %s%s%*s%s\n' "$UI_M" "$BOLD$U_ACC" "$G_PTR" "$num" "$RESET" "$BOLD" "$label$RESET" "$pad" "" "$status"
        else
            printf '\r\033[K%s    %s%s%s  %s%*s%s\n' "$UI_M" "$U_MUTED" "$num" "$RESET" "$label$RESET" "$pad" "" "$status"
        fi
        lines=$(( lines + 1 ))
    done

    printf '\r\033[K\n'
    printf '\r\033[K%s  %s%s%s\n' "$UI_M" "$U_MUTED" "$G_HINT" "$RESET"
    RENDERED_LINES=$(( lines + 2 ))
}

LOGO_LINES=(
"██╗  ██╗ █████╗ ███╗   ██╗███████╗██╗  ██╗██╗██████╗  █████╗ "
"██║ ██╔╝██╔══██╗████╗  ██║██╔════╝██║ ██╔╝██║██╔══██╗██╔══██╗"
"█████╔╝ ███████║██╔██╗ ██║█████╗  █████╔╝ ██║██████╔╝███████║"
"██╔═██╗ ██╔══██║██║╚██╗██║██╔══╝  ██╔═██╗ ██║██╔══██╗██╔══██║"
"██║  ██╗██║  ██║██║ ╚████║███████╗██║  ██╗██║██║  ██║██║  ██║"
"╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝╚═╝╚═╝  ╚═╝╚═╝  ╚═╝"
)

draw_logo() {
    local lpad=$(( (UI_W - 61) / 2 ))
    local sp
    printf -v sp '%*s' "$lpad" ""
    # vertical gradient: mauve -> sky
    local stops=("203 166 247" "190 175 245" "176 186 242" "162 198 240" "149 209 237" "137 220 235")
    local i
    for i in "${!LOGO_LINES[@]}"; do
        read -r r g b <<< "${stops[$i]}"
        local r2=$(( r - 25 < 0 ? 0 : r - 25 )) g2=$(( g + 20 > 255 ? 255 : g + 20 )) b2=$b
        printf '\r\033[K%s%s%s\n' "$UI_M" "$sp" "$(grad "${LOGO_LINES[$i]}" "$r" "$g" "$b" "$r2" "$g2" "$b2")"
    done
}

mode_label() {
    case "$INSTALL_STATE" in
        fresh)   t "installer.ui.mode_fresh" ;;
        current) t "installer.ui.mode_current" ;;
        legacy)  t "installer.ui.mode_legacy" ;;
        *)       printf '%s' "$INSTALL_STATE" ;;
    esac
}

draw_banner() {
    clear
    ui_update_margin
    printf '\n'
    draw_logo

    local tagline
    tagline="Dual-Mode Desktop Shell  $G_DOT  Serpantinum + Windows 11 UI"
    local tl=${#tagline}
    printf '\r\033[K%s%*s%s%s%s\n\n' "$UI_M" $(( (UI_W - tl) / 2 )) "" "$U_MUTED" "$tagline" "$RESET"

    local OSC8_GH=$'\e]8;;https://github.com/'"${REPO_SLUG}"$'\a'
    local OSC8_END=$'\e]8;;\a'
    local vw=$(( UI_W - 4 - 10 ))

    box_top "$(t "installer.ui.section_system")"
    box_line "$(kv "$(strip_label "$(t "installer.ui.user")")" "$(trunc "$USER_NAME" $vw)")"
    box_line "$(kv "$(strip_label "$(t "installer.ui.os")")" "$(trunc "$OS_NAME" $vw)")"
    box_line "$(kv "$(strip_label "$(t "installer.ui.cpu")")" "$(trunc "$CPU_INFO" $vw)")"
    local gi glabel
    for gi in "${!GPU_LIST[@]}"; do
        glabel=""
        [[ "$gi" -eq 0 ]] && glabel="$(strip_label "$(t "installer.ui.gpu")")"
        box_line "$(kv "$glabel" "$(trunc "${GPU_LIST[$gi]}" $vw)")"
    done
    box_sep
    local ver_str="${TARGET_VERSION:-?}  ${U_MUTED}(${TARGET_COMMIT:-?})${RESET}"
    box_line "$(kv "Version" "$ver_str")    $(kv "Mode" "${U_ACC2}$(mode_label)${RESET}" 5)"
    box_line "$(kv "GitHub" "${OSC8_GH}${U_ACC2}github.com/${REPO_SLUG}${RESET}${OSC8_END}")"
    box_bottom
    printf '\n'
}

cleanup_terminal() {
    printf "\e[?25h" 2>/dev/null || true
    stty echo icanon 2>/dev/null || true
}
trap cleanup_terminal EXIT INT TERM

read_key() {
    local key=""
    local rest=""
    IFS= read -rsn1 key 2>/dev/null
    if [[ "$key" == $'\x1b' ]]; then
        read -rsn2 -t 0.05 rest 2>/dev/null
        if [[ "$rest" == "[A" || "$rest" == "OA" ]]; then
            echo "UP"
            return
        elif [[ "$rest" == "[B" || "$rest" == "OB" ]]; then
            echo "DOWN"
            return
        elif [[ "$rest" == "[C" || "$rest" == "OC" ]]; then
            echo "RIGHT"
            return
        elif [[ "$rest" == "[D" || "$rest" == "OD" ]]; then
            echo "LEFT"
            return
        elif [[ "$rest" == *"["* ]]; then
            local trailing=""
            while read -rsn1 -t 0.05 trailing 2>/dev/null; do
                [[ -z "$trailing" ]] && break
            done
            echo "ESC"
            return
        elif [[ -z "$rest" ]]; then
            echo "ESC"
            return
        fi
        echo "ESC"
        return
    elif [[ -z "$key" || "$key" == $'\n' || "$key" == $'\r' ]]; then
        echo "ENTER"
        return
    elif [[ "$key" == " " ]]; then
        echo "SPACE"
        return
    fi
    echo "$key"
}

init_compositor_detection() {
    local installed=()
    for comp in hyprland niri sway mango; do
        if command -v "$comp" &>/dev/null || pm_is_installed "$(compositor_package_name "$comp")"; then
            installed+=("$comp")
        fi
    done

    local running=""
    local de="${XDG_CURRENT_DESKTOP,,}"
    local session="${DESKTOP_SESSION,,}"

    if [[ -n "$MANGO_INSTANCE_SIGNATURE" ]] || pgrep -x "mango" &>/dev/null || [[ "$de" == *"mango"* ]] || [[ "$session" == *"mango"* ]]; then
        running="mango"
    elif [[ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]] || pgrep -x "Hyprland" &>/dev/null || pgrep -x "hyprland" &>/dev/null || [[ "$de" == *"hyprland"* ]] || [[ "$session" == *"hyprland"* ]]; then
        running="hyprland"
    elif [[ -n "$SWAYSOCK" ]] || pgrep -x "sway" &>/dev/null || [[ "$de" == *"sway"* ]] || [[ "$session" == *"sway"* ]]; then
        running="sway"
    elif pgrep -x "niri" &>/dev/null || [[ "$de" == *"niri"* ]] || [[ "$session" == *"niri"* ]]; then
        running="niri"
    fi

    if [ -n "$running" ]; then
        SELECTED_COMPOSITORS=("$running")
        DETECTED_COMPOSITOR_LABEL="$running"
    elif [ -f "$HOME/.local/state/serpantinum/version" ]; then
        local saved_comps
        saved_comps=$(awk -F= '/^SELECTED_COMPOSITORS=/{gsub(/"/, "", $2); print $2}' "$HOME/.local/state/serpantinum/version" 2>/dev/null || true)
        if [ -n "$saved_comps" ]; then
            read -r -a SELECTED_COMPOSITORS <<< "$saved_comps"
            DETECTED_COMPOSITOR_LABEL="$(IFS=, ; echo "${SELECTED_COMPOSITORS[*]}")"
        fi
    fi

    if [ ${#SELECTED_COMPOSITORS[@]} -eq 0 ]; then
        if [ ${#installed[@]} -gt 1 ]; then
            MULTIPLE_COMPOSITORS_DETECTED=true
            SELECTED_COMPOSITORS=()
        elif [ ${#installed[@]} -eq 1 ]; then
            SELECTED_COMPOSITORS=("${installed[0]}")
            DETECTED_COMPOSITOR_LABEL="${installed[0]}"
        else
            UNSUPPORTED_COMPOSITOR_DETECTED=true
            DETECTED_COMPOSITOR_LABEL="$(t "installer.ui.unsupported_compositor")"
            SELECTED_COMPOSITORS=()
        fi
    fi
}
show_package_overview() {
    local target_list=("${REQUIRED_PKGS[@]}")
    for comp in "${SELECTED_COMPOSITORS[@]}"; do
        target_list+=("$comp")
    done
    if [ "$OPT_SDDM" = true ]; then
        local sddm_pkgs=()
        mapfile -t sddm_pkgs < <(sddm_packages)
        target_list+=("${sddm_pkgs[@]}")
    fi
    target_list+=("${PM_EXTRA_PKGS[@]}")

    local missing_raw
    missing_raw=$(pm_missing_pkgs "${target_list[@]}")

    declare -A is_missing
    while IFS= read -r p; do
        [[ -n "$p" ]] && is_missing["$p"]=1
    done <<< "$missing_raw"

    local overview_items=()
    for pkg in "${target_list[@]}"; do
        if [[ -n "${is_missing[$pkg]}" ]]; then
            overview_items+=("$(t "installer.ui.package_missing" "pkg=$pkg")")
        else
            overview_items+=("$(t "installer.ui.package_installed" "pkg=$pkg")")
        fi
    done

    cleanup_terminal
    printf "%s\n" "${overview_items[@]}" | fzf \
        --ansi \
        --layout=reverse \
        --border=rounded \
        --margin=1,2 \
        --height=25 \
        --prompt="$(t "installer.ui.packages_prompt")" \
        --header="$(t "installer.ui.packages_header")" > /dev/null || true
    stty -echo icanon 2>/dev/null || true
    printf "\e[?25l"
}

remove_compositor() {
    local target="$1"
    local updated=()
    for c in "${SELECTED_COMPOSITORS[@]}"; do
        if [[ "$c" != "$target" ]]; then
            updated+=("$c")
        fi
    done
    SELECTED_COMPOSITORS=("${updated[@]}")
}

comp_item() {
    # comp_item <num> <id> <label> <installed:true|false>
    local num="$1" id="$2" label="$3" inst="$4"
    local box="${U_MUTED}${G_OFF}${RESET}"
    [[ " ${SELECTED_COMPOSITORS[*]} " =~ " $id " ]] && box="${U_OK}${G_ON}${RESET}"
    local st
    if [[ "$inst" == true ]]; then
        st="${U_OK}$(strip_label "$(t "installer.ui.installed")")${RESET}"
    else
        st="${U_MUTED}$(strip_label "$(t "installer.ui.not_installed")")${RESET}"
    fi
    printf '%s. %s  %s\t%s' "$num" "$box" "$label" "$st"
}

manage_compositors_menu() {
    draw_banner
    stty -echo 2>/dev/null || true
    printf "\e[?25l"
    section_header "$(strip_label "$(t "installer.ui.compositors_title")")"
    printf '\n'

    local cursor=0
    local rendered_lines=0

    while true; do
        local i_hypr=false i_niri=false i_sway=false i_mango=false
        { command -v hyprland &>/dev/null || pm_is_installed hyprland; } && i_hypr=true
        { command -v niri &>/dev/null || pm_is_installed niri; } && i_niri=true
        { command -v sway &>/dev/null || pm_is_installed sway; } && i_sway=true
        { command -v mango &>/dev/null || pm_is_installed "$(compositor_package_name mango)"; } && i_mango=true

        local items=(
            "$(comp_item 1 hyprland Hyprland "$i_hypr")"
            "$(comp_item 2 niri Niri "$i_niri")"
            "$(comp_item 3 sway Sway "$i_sway")"
            "$(comp_item 4 mango Mango "$i_mango")"
            "5. ${U_OK}${G_OK} $(t "installer.ui.done")${RESET}"
        )

        if [ "$rendered_lines" -gt 0 ]; then
            printf "\033[%dA" "$rendered_lines"
        fi
        render_menu "$cursor" 4 "${items[@]}"
        rendered_lines=$RENDERED_LINES

        local key
        key=$(read_key)

        local toggle=""
        case "$key" in
            UP|[kK])
                if [ "$cursor" -gt 0 ]; then cursor=$(( cursor - 1 )); else cursor=$(( ${#items[@]} - 1 )); fi
                ;;
            DOWN|[jJ])
                if [ "$cursor" -lt $(( ${#items[@]} - 1 )) ]; then cursor=$(( cursor + 1 )); else cursor=0; fi
                ;;
            "1") toggle=hyprland ;;
            "2") toggle=niri ;;
            "3") toggle=sway ;;
            "4") toggle=mango ;;
            "5"|ESC|[qQ]) break ;;
            ENTER|SPACE)
                case "$cursor" in
                    0) toggle=hyprland ;;
                    1) toggle=niri ;;
                    2) toggle=sway ;;
                    3) toggle=mango ;;
                    4) break ;;
                esac
                ;;
        esac

        if [[ -n "$toggle" ]]; then
            if [[ " ${SELECTED_COMPOSITORS[*]} " =~ " $toggle " ]]; then
                remove_compositor "$toggle"
            else
                SELECTED_COMPOSITORS+=("$toggle")
            fi
        fi
    done
}

manage_sddm_menu() {
    draw_banner
    stty -echo 2>/dev/null || true
    printf "\e[?25l"
    section_header "$(strip_label "$(t "installer.ui.sddm_title")")"

    local current_dm=""
    local dms=("gdm" "gdm3" "lightdm" "sddm" "lxdm" "lxdm-gtk3" "ly")
    for dm in "${dms[@]}"; do
        if systemctl is-enabled "$dm.service" &>/dev/null || systemctl is-active "$dm.service" &>/dev/null; then
            current_dm="$dm"
            break
        fi
    done

    if [ -n "$current_dm" ]; then
        printf '\r\033[K%s  %s%s\n\n' "$UI_M" "$U_MUTED" "$(t "installer.ui.sddm_detected_active" "dm=${RESET}${BOLD}${U_WARN}${current_dm}${RESET}")"
    else
        printf '\r\033[K%s  %s%s%s\n\n' "$UI_M" "$U_MUTED" "$(t "installer.ui.sddm_detected_none")" "$RESET"
    fi

    local cursor=0
    local rendered_lines=0

    while true; do
        local S_SDDM S_RDM S_WAY
        if [ "$OPT_SDDM" = true ]; then S_SDDM=$(pill_on "$(t "installer.ui.status_enabled")"); else S_SDDM=$(pill_off "$(t "installer.ui.status_disabled")"); fi
        if [ "$REPLACE_DM" = true ]; then S_RDM=$(pill_on "$(t "installer.ui.status_yes")"); else S_RDM=$(pill_off "$(t "installer.ui.status_no")"); fi
        if [ "$SDDM_WAYLAND" = true ]; then S_WAY=$(pill_on "$(t "installer.ui.status_wayland")"); else S_WAY=$(pill_off "$(t "installer.ui.status_x11")"); fi

        local items=()
        items+=("1. $(t "installer.ui.sddm_opt_install")"$'\t'"$S_SDDM")
        if [ -n "$current_dm" ] && [ "$current_dm" != "sddm" ]; then
            items+=("2. $(t "installer.ui.sddm_opt_disable" "dm=$current_dm")"$'\t'"$S_RDM")
        fi
        items+=("3. $(t "installer.ui.sddm_opt_wayland")"$'\t'"$S_WAY")
        items+=("4. ${U_OK}${G_OK} $(t "installer.ui.done")${RESET}")

        if [ "$rendered_lines" -gt 0 ]; then
            printf "\033[%dA" "$rendered_lines"
        fi
        render_menu "$cursor" $(( ${#items[@]} - 1 )) "${items[@]}"
        rendered_lines=$RENDERED_LINES

        local key
        key=$(read_key)

        case "$key" in
            UP|[kK])
                if [ "$cursor" -gt 0 ]; then cursor=$(( cursor - 1 )); else cursor=$(( ${#items[@]} - 1 )); fi
                ;;
            DOWN|[jJ])
                if [ "$cursor" -lt $(( ${#items[@]} - 1 )) ]; then cursor=$(( cursor + 1 )); else cursor=0; fi
                ;;
            ENTER|SPACE)
                local selected_str="${items[$cursor]%%$'\t'*}"
                case "$selected_str" in
                    "1."*)
                        OPT_SDDM=$([ "$OPT_SDDM" = true ] && echo false || echo true)
                        if [ "$OPT_SDDM" = true ] && [ -n "$current_dm" ] && [ "$current_dm" != "sddm" ]; then
                            REPLACE_DM=true
                        fi
                        ;;
                    "2."*)
                        REPLACE_DM=$([ "$REPLACE_DM" = true ] && echo false || echo true)
                        ;;
                    "3."*)
                        SDDM_WAYLAND=$([ "$SDDM_WAYLAND" = true ] && echo false || echo true)
                        ;;
                    "4."*)
                        break
                        ;;
                esac
                ;;
            ESC|[qQ])
                break
                ;;
        esac
    done
}

# Returns 0 to proceed, 1 to stay in the menu (no compositor chosen).
ui_require_compositor() {
    if [ ${#SELECTED_COMPOSITORS[@]} -eq 0 ]; then
        ui_error "$(t "installer.ui.error_no_compositor")"
        sleep 1.5
        return 1
    fi
    return 0
}

ui_exit() {
    cleanup_terminal
    clear
    exit 0
}

run_installer_ui() {
    local cursor=0

    while true; do
        draw_banner
        stty -echo 2>/dev/null || true
        printf "\e[?25l"
        section_header "$(t "installer.ui.section_config")"

        local rendered_lines=0

        while true; do
            local comps_csv
            comps_csv="$(IFS=, ; echo "${SELECTED_COMPOSITORS[*]}")"
            local COMP_STATUS
            if [ ${#SELECTED_COMPOSITORS[@]} -eq 0 ]; then
                COMP_STATUS="${U_ERR}${G_WARN} $(t "installer.ui.status_none_selected")${RESET}"
            else
                COMP_STATUS="$(pill_on "${comps_csv//,/, }")"
            fi

            local S_SDDM S_TEL S_WP S_DUAL
            if [ "$OPT_SDDM" = true ]; then S_SDDM=$(pill_on "$(t "installer.ui.status_enabled")"); else S_SDDM=$(pill_off "$(t "installer.ui.status_disabled")"); fi
            if [ "$ENABLE_TELEMETRY" = true ]; then S_TEL=$(pill_on "$(t "installer.ui.status_enabled")"); else S_TEL=$(pill_off "$(t "installer.ui.status_disabled")"); fi
            if [ "$INSTALL_FULL_WALLPAPERS" = true ]; then S_WP=$(pill_on "$(t "installer.ui.status_full_pack")"); else S_WP=$(pill_off "$(t "installer.ui.status_random_pack")"); fi
            if [[ "${CLI_DUAL_NIRI:-false}" == "true" ]]; then
                S_DUAL=$(pill_on "Niri 1 (iNiR) + Niri 2")
            elif declare -F is_dual_niri_mode >/dev/null 2>&1 && is_dual_niri_mode; then
                S_DUAL=$(pill_on "Auto (iNiR detected)")
            else
                S_DUAL=$(pill_off "Single Niri")
            fi

            local comp_label
            comp_label="$(t "installer.ui.target_compositor_label" "comps=")"
            comp_label="${comp_label%% (*}"

            local items=()
            items+=("1. $(t "installer.ui.menu_overview" "count=${#REQUIRED_PKGS[@]}")")
            items+=("2. ${comp_label}"$'\t'"$COMP_STATUS")
            items+=("3. $(t "installer.ui.menu_sddm")"$'\t'"$S_SDDM")
            items+=("4. $(t "installer.ui.menu_wallpapers")"$'\t'"$S_WP")
            items+=("5. $(t "installer.ui.menu_telemetry")"$'\t'"$S_TEL")
            items+=("6. Dual Niri (iNiR + Serpantinum)"$'\t'"$S_DUAL")

            if [[ "$INSTALL_STATE" == "current" ]]; then
                items+=("7. ${U_OK}${G_OK} $(t "installer.ui.menu_update")${RESET}")
                items+=("8. ${U_WARN}${G_RE} $(t "installer.ui.menu_reinstall")${RESET}")
                items+=("9. ${U_MUTED}$(t "installer.ui.menu_exit")${RESET}")
            else
                items+=("7. ${U_OK}${G_OK} $(t "installer.ui.menu_install")${RESET}")
                items+=("8. ${U_MUTED}$(t "installer.ui.menu_exit")${RESET}")
            fi

            if [ "$rendered_lines" -gt 0 ]; then
                printf "\033[%dA" "$rendered_lines"
            fi
            render_menu "$cursor" 6 "${items[@]}"
            rendered_lines=$RENDERED_LINES

            local key
            key=$(read_key)

            # Map ENTER/SPACE on the highlighted row to its number key.
            if [[ "$key" == ENTER || "$key" == SPACE ]]; then
                key="${items[$cursor]%%.*}"
            fi

            case "$key" in
                UP|[kK])
                    if [ "$cursor" -gt 0 ]; then cursor=$(( cursor - 1 )); else cursor=$(( ${#items[@]} - 1 )); fi
                    ;;
                DOWN|[jJ])
                    if [ "$cursor" -lt $(( ${#items[@]} - 1 )) ]; then cursor=$(( cursor + 1 )); else cursor=0; fi
                    ;;
                "1")
                    show_package_overview
                    break
                    ;;
                "2")
                    manage_compositors_menu
                    break
                    ;;
                "3")
                    manage_sddm_menu
                    break
                    ;;
                "4")
                    INSTALL_FULL_WALLPAPERS=$([ "$INSTALL_FULL_WALLPAPERS" = true ] && echo false || echo true)
                    ;;
                "5")
                    ENABLE_TELEMETRY=$([ "$ENABLE_TELEMETRY" = true ] && echo false || echo true)
                    ;;
                "6")
                    CLI_DUAL_NIRI=$([ "${CLI_DUAL_NIRI:-false}" = true ] && echo false || echo true)
                    ;;
                "7")
                    ui_require_compositor || break
                    IS_REINSTALL=false
                    cleanup_terminal
                    return 0
                    ;;
                "8")
                    if [[ "$INSTALL_STATE" == "current" ]]; then
                        ui_require_compositor || break
                        IS_REINSTALL=true
                        cleanup_terminal
                        return 0
                    else
                        ui_exit
                    fi
                    ;;
                "9")
                    [[ "$INSTALL_STATE" == "current" ]] && ui_exit
                    ;;
                ESC|[qQ])
                    ui_exit
                    ;;
            esac
        done
    done
}

draw_completion_screen() {
    local target_ver="$1"
    local target_commit="$2"
    cleanup_terminal
    clear 2>/dev/null || true
    ui_update_margin
    printf '\n'
    draw_logo
    printf '\n'

    local ok_msg
    ok_msg="$(t "installer.ui.installed_success" "ver=$target_ver" "commit=$target_commit")"
    ok_msg="${ok_msg#✔ }"

    box_top "${G_OK} Done"
    box_line "${BOLD}${U_OK}${G_OK} ${ok_msg}${RESET}"
    if [ ${#FAILED_PKGS[@]} -gt 0 ]; then
        box_sep
        box_line "${BOLD}${U_ERR}${G_WARN} $(t "installer.ui.failed_packages")${RESET}"
        local fp
        for fp in "${FAILED_PKGS[@]}"; do
            box_line "   ${U_WARN}${G_DOT} ${fp}${RESET}"
        done
    fi
    box_sep
    box_line "${U_MUTED}$(trunc "$(t "installer.ui.restart_prompt")" $(( UI_W - 6 )))${RESET}"
    box_bottom
    printf '\n'

    if [[ "${AUTO_YES:-false}" == true ]]; then
        return 0
    fi

    local restart_choice=""
    local prompt_msg
    prompt_msg="${UI_M}  ${BOLD}${U_ACC}${G_PTR}${RESET} $(t "installer.ui.ask_reboot")"

    if [ -t 0 ]; then
        read -r -p "$prompt_msg" restart_choice
    elif [ -e /dev/tty ]; then
        read -r -p "$prompt_msg" restart_choice < /dev/tty
    fi

    if [[ "$restart_choice" =~ ^[Yy]$ ]]; then
        sudo reboot now
    fi
}
