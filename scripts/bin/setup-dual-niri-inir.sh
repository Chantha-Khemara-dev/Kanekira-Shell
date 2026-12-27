#!/usr/bin/env bash
# Auto Dual-Niri Setup for Kanekira-Shell + Official iNiR:
#   - Niri 1 (~/.config/niri/)   -> Official iNiR (100% upstream, native "Update Now")
#   - Niri 2 (~/.config/niri-2/) -> Kanekira-Shell / Serpantinum 3-Mode UI
#
# Handles BOTH cases automatically:
#   1. Already have iNiR -> keeps ~/.config/niri/ untouched, sets up Serpantinum on Niri 2.
#   2. Don't have iNiR   -> moves/prepares Serpantinum on Niri 2 first, installs Official iNiR
#                           automatically into Niri 1, and isolates both sessions cleanly.
set -euo pipefail

AUTO_YES=false
NO_SDDM=false
NO_INSTALL_INIR=false
STATUS_ONLY=false
INIR_REPO_URL="${INIR_REPO_URL:-https://github.com/snowarch/iNiR.git}"

usage() {
    cat <<'EOF'
Usage: setup-dual-niri-inir.sh [OPTIONS]

Automatically configure two isolated Niri sessions:
  - Niri 1 (iNiR)        : ~/.config/niri/config.kdl   (Official iNiR + native updates)
  - Niri 2 (Serpantinum) : ~/.config/niri-2/config.kdl (Kanekira-Shell 3-Mode UI)

If Official iNiR is not installed yet, it is automatically cloned and installed
into Niri 1 after safeguarding Serpantinum in Niri 2 (unless --no-install-inir is set).

Options:
  -y, --yes           Non-interactive mode (auto-accept defaults)
  --no-sddm           Skip sudo install to /usr/share/wayland-sessions
  --no-install-inir   Do not auto-install iNiR if missing (configure isolation only)
  --status            Print current Dual Niri isolation status without making changes
  -h, --help          Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -y|--yes)          AUTO_YES=true; shift ;;
        --no-sddm)         NO_SDDM=true; shift ;;
        --no-install-inir) NO_INSTALL_INIR=true; shift ;;
        --status)          STATUS_ONLY=true; shift ;;
        -h|--help)         usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

if [[ "${EUID}" -eq 0 ]]; then
    echo "Run this script as your normal user (not root). Sudo is only used when installing SDDM sessions." >&2
    exit 1
fi

# ── Minimal Kanekira Catppuccin TUI helpers ──────────────────────────────────
RESET=$'\e[0m'
BOLD=$'\e[1m'
UI_TRUECOLOR=false
case "${COLORTERM:-}" in *truecolor*|*24bit*) UI_TRUECOLOR=true ;; esac
case "${TERM:-}" in xterm-kitty|foot*|alacritty*|wezterm*|xterm-ghostty) UI_TRUECOLOR=true ;; esac
_rgb() { printf '\e[38;2;%d;%d;%dm' "$1" "$2" "$3"; }
if [[ "$UI_TRUECOLOR" == true ]]; then
    U_ACC=$(_rgb 203 166 247)
    U_ACC2=$(_rgb 137 220 235)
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

UI_W=74
_vis_len() {
    local s
    s=$(printf '%s' "$1" | sed -E $'s/\x1b\\[[0-9;]*m//g')
    printf '%d' "${#s}"
}
_rep() {
    local ch="$1" n="$2" out=""
    (( n <= 0 )) && return
    printf -v out '%*s' "$n" ""
    printf '%s' "${out// /$ch}"
}
_box_top() {
    local title="$1" inner=$(( UI_W - 2 )) tl
    tl=$(_vis_len "$title")
    printf '  %s╭─ %s%s%s %s%s╮%s\n' "$U_BORDER" "$BOLD$U_ACC" "$title" "$RESET" "$U_BORDER" "$(_rep ─ $(( inner - tl - 3 )))" "$RESET"
}
_box_line() {
    local content="$1" inner=$(( UI_W - 4 )) l pad
    l=$(_vis_len "$content")
    pad=$(( inner - l ))
    (( pad < 0 )) && pad=0
    printf '  %s│%s %s%*s %s│%s\n' "$U_BORDER" "$RESET" "$content" "$pad" "" "$U_BORDER" "$RESET"
}
_box_sep()    { printf '  %s├%s┤%s\n' "$U_BORDER" "$(_rep ─ $(( UI_W - 2 )))" "$RESET"; }
_box_bottom() { printf '  %s╰%s╯%s\n' "$U_BORDER" "$(_rep ─ $(( UI_W - 2 )))" "$RESET"; }
_kv()         { printf '%s%-20s%s %s%s%s' "$U_MUTED" "$1" "$RESET" "$U_TEXT" "$2" "$RESET"; }
_pill_ok()    { printf '%s● %s%s' "$U_OK" "$1" "$RESET"; }
_pill_warn()  { printf '%s● %s%s' "$U_WARN" "$1" "$RESET"; }
_pill_off()   { printf '%s○ %s%s' "$U_MUTED" "$1" "$RESET"; }
_step_ok()    { printf '  %s✔%s %s\n' "$U_OK" "$RESET" "$1"; }
_step_info()  { printf '  %s❯%s %s\n' "$U_ACC2" "$RESET" "$1"; }
_step_warn()  { printf '  %s⚠%s %s\n' "$U_WARN" "$RESET" "$1"; }

draw_dual_header() {
    printf '\n'
    printf '  %s%s██╗  ██╗ █████╗ ███╗   ██╗███████╗██╗  ██╗██╗██████╗  █████╗ %s\n' "$BOLD" "$U_ACC" "$RESET"
    printf '  %s%s██║ ██╔╝██╔══██╗████╗  ██║██╔════╝██║ ██╔╝██║██╔══██╗██╔══██╗%s\n' "$BOLD" "$U_ACC" "$RESET"
    printf '  %s%s█████╔╝ ███████║██╔██╗ ██║█████╗  █████╔╝ ██║██████╔╝███████║%s\n' "$BOLD" "$U_ACC2" "$RESET"
    printf '  %s%s██╔═██╗ ██╔══██║██║╚██╗██║██╔══╝  ██╔═██╗ ██║██╔══██╗██╔══██║%s\n' "$BOLD" "$U_ACC2" "$RESET"
    printf '  %s%s██║  ██╗██║  ██║██║ ╚████║███████╗██║  ██╗██║██║  ██║██║  ██║%s\n' "$BOLD" "$U_ACC2" "$RESET"
    printf '  %s%s╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═══╝╚══════╝╚═╝  ╚═╝╚═╝╚═╝  ╚═╝╚═╝  ╚═╝%s\n' "$BOLD" "$U_ACC2" "$RESET"
    printf '  %sDual Niri Setup  ·  Niri 1 (Official iNiR)  +  Niri 2 (Serpantinum 3-Mode)%s\n\n' "$U_MUTED" "$RESET"
}

resolve_shell_root() {
    local self_dir
    self_dir="$(cd -- "$(dirname -- "$(realpath "${BASH_SOURCE[0]}")")" && pwd -P)"
    local cand
    for cand in \
        "$(cd -- "$self_dir/../.." 2>/dev/null && pwd -P || true)" \
        "${SERPANTINUM_ROOT:-}" \
        "$HOME/.config/quickshell/serpantinum" \
        "$HOME/.local/share/serpantinum"; do
        if [[ -n "$cand" && -d "$cand/compositors/niri" ]]; then
            printf '%s' "$cand"
            return 0
        fi
    done
    return 1
}

SHELL_ROOT="$(resolve_shell_root)" || {
    echo "Could not locate Kanekira-Shell root (compositors/niri not found)." >&2
    exit 1
}

if [[ -f "$SHELL_ROOT/install/modules/dual_niri.sh" ]]; then
    # shellcheck disable=SC1091
    source "$SHELL_ROOT/install/modules/dual_niri.sh"
fi

XDG_CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
BIN_DIR="$HOME/.local/bin"
SYSTEMD_USER_DIR="$XDG_CFG/systemd/user"
NIRI1_DIR="$XDG_CFG/niri"
NIRI2_DIR="$XDG_CFG/niri-2"
INIR_DIR="$XDG_CFG/quickshell/inir"

niri1_is_serp=false
[[ -f "$NIRI1_DIR/config.d/50-startup.kdl" ]] && grep -Fq 'hypr-shell-start' "$NIRI1_DIR/config.d/50-startup.kdl" && niri1_is_serp=true
niri2_is_serp=false
[[ -f "$NIRI2_DIR/config.d/50-startup.kdl" ]] && grep -Fq 'hypr-shell-start' "$NIRI2_DIR/config.d/50-startup.kdl" && niri2_is_serp=true
has_inir=false
[[ -f "$INIR_DIR/shell.qml" ]] && has_inir=true

draw_status_card() {
    local s_inir s_n1 s_n2 s_guard s_drop1 s_drop2 s_sddm
    if $has_inir; then s_inir="$(_pill_ok "Installed (~/.config/quickshell/inir)")"; else s_inir="$(_pill_warn "Not installed (will auto-install)")"; fi
    if [[ -f "$NIRI1_DIR/config.kdl" ]]; then
        if $niri1_is_serp; then s_n1="$(_pill_warn "Serpantinum (will move to Niri 2)")"; else s_n1="$(_pill_ok "Official iNiR (~/.config/niri/)")"; fi
    else
        s_n1="$(_pill_off "Missing (will be created)")"
    fi
    if [[ -f "$NIRI2_DIR/config.kdl" ]]; then
        if $niri2_is_serp; then s_n2="$(_pill_ok "Serpantinum 3-Mode (~/.config/niri-2/)")"; else s_n2="$(_pill_warn "Present (will configure Serpantinum)")"; fi
    else
        s_n2="$(_pill_off "Not created yet (will create)")"
    fi
    if [[ -x "$BIN_DIR/niri-session-guard" ]]; then s_guard="$(_pill_ok "Ready")"; else s_guard="$(_pill_off "Not installed")"; fi
    if [[ -f "$SYSTEMD_USER_DIR/niri.service.d/10-profile-isolation.conf" && -f "$SYSTEMD_USER_DIR/inir.service.d/10-niri1-only.conf" ]]; then
        s_drop1="$(_pill_ok "Active (niri + inir drop-ins)")"
    else
        s_drop1="$(_pill_off "Not configured yet")"
    fi
    if [[ -f /usr/share/wayland-sessions/niri-2.desktop ]]; then
        s_sddm="$(_pill_ok "Niri 1 (iNiR) + Niri 2 (Serpantinum)")"
    else
        s_sddm="$(_pill_off "Single session (will install dual)")"
    fi

    _box_top "Dual Niri Isolation Status"
    _box_line "$(_kv "Official iNiR" "$s_inir")"
    _box_line "$(_kv "Niri 1 (Default)" "$s_n1")"
    _box_line "$(_kv "Niri 2 (Isolated)" "$s_n2")"
    _box_sep
    _box_line "$(_kv "Session Guard" "$s_guard")"
    _box_line "$(_kv "Systemd Drop-ins" "$s_drop1")"
    _box_line "$(_kv "SDDM Sessions" "$s_sddm")"
    _box_bottom
    printf '\n'
}

draw_dual_header
draw_status_card

if $STATUS_ONLY; then
    exit 0
fi

# Interactive confirmation summary when running in a TTY (unless -y/--yes)
if ! $AUTO_YES && [[ -t 0 ]]; then
    _box_top "Plan"
    if $has_inir; then
        _box_line "${U_OK}●${RESET} Keep Official iNiR untouched on ${BOLD}Niri 1${RESET} (~/.config/niri/)"
    elif $NO_INSTALL_INIR; then
        _box_line "${U_WARN}●${RESET} Skip installing iNiR (--no-install-inir)"
    else
        _box_line "${U_ACC2}●${RESET} Auto-install Official iNiR into ${BOLD}Niri 1${RESET} (~/.config/niri/)"
    fi
    _box_line "${U_OK}●${RESET} Configure Kanekira-Shell 3-Mode on ${BOLD}Niri 2${RESET} (~/.config/niri-2/)"
    _box_line "${U_OK}●${RESET} Install niri-session-guard + systemd isolation drop-ins"
    if ! $NO_SDDM; then
        _box_line "${U_OK}●${RESET} Install SDDM sessions: ${BOLD}Niri 1 (iNiR)${RESET} & ${BOLD}Niri 2 (Serpantinum)${RESET}"
    fi
    _box_bottom
    printf '\n'
    read -r -p "  ${BOLD}${U_ACC}❯${RESET} Proceed with Dual Niri setup? [Y/n] " ans
    if [[ "${ans:-Y}" =~ ^[Nn]$ ]]; then
        _step_warn "Cancelled. No changes were made."
        exit 0
    fi
    printf '\n'
fi

# Step 1: Safeguard / prepare Niri 2 (~/.config/niri-2/) for Serpantinum FIRST
if $niri2_is_serp; then
    _step_ok "Existing Serpantinum Niri 2 config preserved ($NIRI2_DIR)"
elif $niri1_is_serp; then
    _step_info "Copying your existing Serpantinum config ($NIRI1_DIR) -> $NIRI2_DIR..."
    if [[ -d "$NIRI2_DIR" ]]; then
        ts="$(date +%Y%m%d-%H%M%S)"
        mv "$NIRI2_DIR" "${NIRI2_DIR}.bak-${ts}"
        _step_info "Backed up previous $NIRI2_DIR -> ${NIRI2_DIR}.bak-${ts}"
    fi
    cp -a "$NIRI1_DIR" "$NIRI2_DIR"
    ts="$(date +%Y%m%d-%H%M%S)"
    mv "$NIRI1_DIR" "${NIRI1_DIR}.serp-bak-${ts}"
    _step_ok "Moved Serpantinum config to $NIRI2_DIR (backup: ${NIRI1_DIR}.serp-bak-${ts})"
else
    _step_info "Creating $NIRI2_DIR from Kanekira-Shell Niri template..."
    if [[ -d "$NIRI2_DIR" ]]; then
        ts="$(date +%Y%m%d-%H%M%S)"
        mv "$NIRI2_DIR" "${NIRI2_DIR}.bak-${ts}"
    fi
    cp -a "$SHELL_ROOT/compositors/niri" "$NIRI2_DIR"
    _step_ok "Created $NIRI2_DIR"
fi

# Step 2: Inject NIRI_CONFIG and NIRI_PROFILE="niri-2" into Niri 2
ensure_niri2_env_exports "$NIRI2_DIR"
_step_ok "Ensured NIRI_CONFIG + NIRI_PROFILE=\"niri-2\" in Niri 2"

# Step 3: Install session guard + systemd drop-ins BEFORE installing/enabling iNiR
install_dual_niri_user_isolation "$SHELL_ROOT"
_step_ok "Installed niri-session-guard and systemd isolation drop-ins"

# Step 4: Handle Official iNiR for Niri 1 (auto-install if missing, or preserve if already installed)
if $has_inir; then
    _step_ok "Official iNiR already installed ($INIR_DIR)"
    if [[ ! -f "$NIRI1_DIR/config.kdl" && -d "$INIR_DIR/defaults/niri" ]]; then
        cp -a "$INIR_DIR/defaults/niri" "$NIRI1_DIR"
        _step_ok "Seeded $NIRI1_DIR from iNiR defaults"
    fi
else
    if $NO_INSTALL_INIR; then
        _step_warn "Skipped Official iNiR install (--no-install-inir)"
    else
        _step_info "Official iNiR not found — installing automatically into Niri 1..."
        if ! command -v git >/dev/null 2>&1; then
            echo "git is required to install Official iNiR." >&2
            exit 1
        fi
        mkdir -p "$(dirname "$INIR_DIR")"
        if [[ -d "$INIR_DIR" && ! -d "$INIR_DIR/.git" ]]; then
            ts="$(date +%Y%m%d-%H%M%S)"
            mv "$INIR_DIR" "${INIR_DIR}.bak-${ts}"
        fi
        if [[ ! -d "$INIR_DIR/.git" ]]; then
            git clone --depth 1 "$INIR_REPO_URL" "$INIR_DIR"
        fi
        if [[ -x "$INIR_DIR/setup" ]]; then
            inir_args=(install)
            if $AUTO_YES || [[ ! -t 0 ]]; then
                inir_args+=(-y)
            fi
            (cd "$INIR_DIR" && ./setup "${inir_args[@]}")
            has_inir=true
            _step_ok "Official iNiR installed into Niri 1"
        else
            _step_warn "$INIR_DIR/setup not found; complete iNiR install manually."
        fi
    fi
fi

# Step 5: Wire inir.service ONLY to niri.service (gated by 10-niri1-only.conf)
if $has_inir && command -v inir >/dev/null 2>&1; then
    inir service install >/dev/null 2>&1 || true
    inir service enable >/dev/null 2>&1 || true
    rm -f "$SYSTEMD_USER_DIR/hyprland-session.target.wants/inir.service" \
          "$SYSTEMD_USER_DIR/umbriel.service.wants/inir.service" 2>/dev/null || true
    systemctl --user daemon-reload 2>/dev/null || true
    _step_ok "Wired inir.service to Niri 1 only (never Niri 2 or Hyprland)"
fi

# Step 6: Validate both Niri configs
if command -v niri >/dev/null 2>&1; then
    [[ -f "$NIRI1_DIR/config.kdl" ]] && niri validate -c "$NIRI1_DIR/config.kdl" >/dev/null && _step_ok "Validated Niri 1 config"
    [[ -f "$NIRI2_DIR/config.kdl" ]] && niri validate -c "$NIRI2_DIR/config.kdl" >/dev/null && _step_ok "Validated Niri 2 config"
fi

# Step 7: Install SDDM Wayland sessions
if $NO_SDDM; then
    _step_warn "Skipped SDDM install (--no-sddm). Run: sudo $BIN_DIR/install-niri-2-sddm.sh"
else
    _step_info "Installing SDDM Wayland sessions (requires sudo)..."
    sudo "$BIN_DIR/install-niri-2-sddm.sh"
    _step_ok "Installed SDDM sessions"
fi

printf '\n'
_box_top "✔ Done"
_box_line "${BOLD}${U_OK}✔ Dual Niri Setup Complete!${RESET}"
_box_sep
_box_line "$(_kv "Niri 1 (iNiR)" "$NIRI1_DIR/config.kdl")"
_box_line "$(_kv "Niri 2 (Serpantinum)" "$NIRI2_DIR/config.kdl")"
_box_line "${U_MUTED}Log out and choose either session on the SDDM login screen.${RESET}"
_box_bottom
printf '\n'
