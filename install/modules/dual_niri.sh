#!/usr/bin/env bash
# Dual Niri (Niri 1 = Official iNiR, Niri 2 = Kanekira-Shell / Serpantinum 3-Mode)
# Shared detection & sync helpers sourced by install/install.sh and setup-dual-niri-inir.sh.

detect_inir_installed() {
    local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    [[ -f "$xdg_cfg/quickshell/inir/shell.qml" ]] && return 0
    [[ -f "$xdg_cfg/systemd/user/inir.service" || -L "$xdg_cfg/systemd/user/inir.service" ]] && return 0
    if command -v inir >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

detect_dual_niri_configured() {
    local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    if [[ -f "$xdg_cfg/niri-2/config.d/50-startup.kdl" ]] && grep -Fq 'hypr-shell-start' "$xdg_cfg/niri-2/config.d/50-startup.kdl" 2>/dev/null; then
        return 0
    fi
    if [[ -f "$xdg_cfg/systemd/user/niri.service.d/10-profile-isolation.conf" ]] \
        && [[ -f "$xdg_cfg/systemd/user/inir.service.d/10-niri1-only.conf" ]]; then
        return 0
    fi
    return 1
}

is_dual_niri_mode() {
    [[ "${CLI_DUAL_NIRI:-false}" == "true" ]] && return 0
    detect_dual_niri_configured && return 0
    detect_inir_installed && return 0
    return 1
}

resolve_serpantinum_niri_config_name() {
    if is_dual_niri_mode; then
        echo "niri-2"
    else
        echo "niri"
    fi
}

ensure_niri2_env_exports() {
    local niri2_dir="${1:-${XDG_CONFIG_HOME:-$HOME/.config}/niri-2}"
    local env_kdl="$niri2_dir/config.d/40-environment.kdl"
    [[ -f "$env_kdl" ]] || return 0
    if grep -Fq 'NIRI_PROFILE' "$env_kdl" 2>/dev/null; then
        return 0
    fi
    if command -v python3 >/dev/null 2>&1; then
        python3 - "$env_kdl" "$niri2_dir/config.kdl" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1])
cfg = sys.argv[2]
txt = p.read_text(encoding="utf-8")
needle = "environment {\n"
inject = (
    "environment {\n"
    "    // Keep Niri 2 (Serpantinum) isolated from Niri 1 (iNiR at ~/.config/niri/)\n"
    f'    NIRI_CONFIG "{cfg}"\n'
    '    NIRI_PROFILE "niri-2"\n\n'
)
if needle in txt:
    txt = txt.replace(needle, inject, 1)
    p.write_text(txt, encoding="utf-8")
PY
    fi
}

install_dual_niri_user_isolation() {
    local project_root="$1"
    local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
    local bin_dir="$HOME/.local/bin"
    local systemd_user_dir="$xdg_cfg/systemd/user"
    local guard_src=""

    for cand in \
        "$project_root/scripts/bin/niri-session-guard" \
        "$HOME/.config/quickshell/serpantinum/scripts/bin/niri-session-guard" \
        "$HOME/.local/share/serpantinum/scripts/bin/niri-session-guard"; do
        if [[ -f "$cand" ]]; then
            guard_src="$cand"
            break
        fi
    done

    mkdir -p "$bin_dir" "$systemd_user_dir/niri.service.d" "$systemd_user_dir/inir.service.d"

    if [[ -n "$guard_src" ]]; then
        chmod +x "$guard_src" 2>/dev/null || true
        ln -sf "$guard_src" "$bin_dir/niri-session-guard"
    fi

    cat > "$systemd_user_dir/niri.service.d/10-profile-isolation.conf" <<'EOF'
[Service]
# Cleanly isolate Niri 1 (official iNiR) and Niri 2 (Serpantinum 3-mode) across session switches
# so no shell supervisor or daemon survives logout and attaches to the other session.
ExecStartPre=-%h/.local/bin/niri-session-guard pre-start
ExecStopPost=-%h/.local/bin/niri-session-guard post-stop
EOF

    cat > "$systemd_user_dir/inir.service.d/10-niri1-only.conf" <<'EOF'
[Service]
# Run iNiR ONLY in Niri 1 (~/.config/niri/).
# Skips cleanly in Niri 2 (Serpantinum) and in Hyprland, and survives `inir update`.
ExecCondition=%h/.local/bin/niri-session-guard check-inir-allowed
EOF

    cat > "$bin_dir/niri-1-session" <<'EOF'
#!/bin/sh
# Niri 1 — Official iNiR session (~/.config/niri/config.kdl)
unset NIRI_CONFIG NIRI_PROFILE INIR_ACCEL
systemctl --user unset-environment NIRI_CONFIG NIRI_PROFILE INIR_ACCEL 2>/dev/null || true
if [ -x "$HOME/.local/bin/niri-session-guard" ]; then
    "$HOME/.local/bin/niri-session-guard" stop-serpantinum || true
fi
cleanup() {
    if [ -x "$HOME/.local/bin/niri-session-guard" ]; then
        "$HOME/.local/bin/niri-session-guard" post-stop || true
    fi
}
trap cleanup EXIT INT TERM
/usr/bin/niri-session "$@"
EOF

    cat > "$bin_dir/niri-2-session" <<'EOF'
#!/bin/sh
# Niri 2 — Isolated Serpantinum 3-mode session (~/.config/niri-2/config.kdl)
# Keeps Niri 1 (iNiR at ~/.config/niri/) completely untouched.

CFG="${XDG_CONFIG_HOME:-$HOME/.config}/niri-2/config.kdl"
mkdir -p "$(dirname "$CFG")"
if [ ! -f "$CFG" ] && [ -f /usr/share/doc/niri/default-config.kdl ]; then
    cp /usr/share/doc/niri/default-config.kdl "$CFG"
fi

if [ -x "$HOME/.local/bin/niri-session-guard" ]; then
    "$HOME/.local/bin/niri-session-guard" stop-inir || true
fi

export NIRI_CONFIG="$CFG"
export NIRI_PROFILE="niri-2"
unset INIR_ACCEL

cleanup() {
    if [ -x "$HOME/.local/bin/niri-session-guard" ]; then
        "$HOME/.local/bin/niri-session-guard" post-stop || true
    fi
    systemctl --user unset-environment NIRI_CONFIG NIRI_PROFILE INIR_ACCEL 2>/dev/null || true
}
trap cleanup EXIT INT TERM

/usr/bin/niri-session "$@"
EOF

    cat > "$bin_dir/install-niri-2-sddm.sh" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Run with sudo: sudo $0" >&2
    exit 1
fi

SRC_BIN_DIR="$(cd -- "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"

install -Dm755 "$SRC_BIN_DIR/niri-1-session" /usr/local/bin/niri-1-session
install -Dm755 "$SRC_BIN_DIR/niri-2-session" /usr/local/bin/niri-2-session

if [[ -f /usr/share/wayland-sessions/niri.desktop && ! -f /usr/share/wayland-sessions/niri.desktop.orig ]]; then
    cp /usr/share/wayland-sessions/niri.desktop /usr/share/wayland-sessions/niri.desktop.orig
fi

cat > /usr/share/wayland-sessions/niri.desktop <<'DESKTOP1'
[Desktop Entry]
Name=Niri 1 (iNiR)
Comment=Official iNiR session (~/.config/niri/config.kdl)
Exec=/usr/local/bin/niri-1-session
Type=Application
DesktopNames=niri
DESKTOP1

cat > /usr/share/wayland-sessions/niri-2.desktop <<'DESKTOP2'
[Desktop Entry]
Name=Niri 2 (Serpantinum)
Comment=Serpantinum 3-Mode session (~/.config/niri-2/config.kdl)
Exec=/usr/local/bin/niri-2-session
Type=Application
DesktopNames=niri
DESKTOP2

chmod 644 /usr/share/wayland-sessions/niri.desktop /usr/share/wayland-sessions/niri-2.desktop

echo "Installed SDDM sessions:"
grep -H "^Name=\|^Exec=" /usr/share/wayland-sessions/niri*.desktop
EOF

    chmod +x "$bin_dir/niri-1-session" "$bin_dir/niri-2-session" "$bin_dir/install-niri-2-sddm.sh"

    rm -f "$systemd_user_dir/hyprland-session.target.wants/inir.service" \
          "$systemd_user_dir/umbriel.service.wants/inir.service" 2>/dev/null || true

    systemctl --user daemon-reload 2>/dev/null || true
}

sync_dual_niri_after_install() {
    local project_root="$1"
    local explicit_dual="${2:-false}"
    local opt_sddm="${3:-true}"
    local auto_yes="${4:-false}"

    if [[ "$explicit_dual" == "true" ]]; then
        local setup_bin="$project_root/scripts/bin/setup-dual-niri-inir.sh"
        [[ -x "$setup_bin" ]] || setup_bin="$HOME/.local/bin/setup-dual-niri-inir.sh"
        if [[ -x "$setup_bin" ]]; then
            local args=()
            [[ "$auto_yes" == "true" ]] && args+=(--yes)
            [[ "$opt_sddm" == "false" ]] && args+=(--no-sddm)
            bash "$setup_bin" "${args[@]}"
        fi
        return 0
    fi

    # Automatic protection & sync when iNiR or Dual Niri is already present on this machine:
    if detect_dual_niri_configured || detect_inir_installed; then
        local xdg_cfg="${XDG_CONFIG_HOME:-$HOME/.config}"
        local niri2_dir="$xdg_cfg/niri-2"

        if [[ ! -f "$niri2_dir/config.kdl" && -d "$project_root/compositors/niri" ]]; then
            mkdir -p "$niri2_dir"
            cp -a "$project_root/compositors/niri/." "$niri2_dir/"
        fi
        ensure_niri2_env_exports "$niri2_dir"
        install_dual_niri_user_isolation "$project_root"

        # Install SDDM dual sessions automatically if missing and sudo is allowed
        if [[ "$opt_sddm" != "false" && ! -f /usr/share/wayland-sessions/niri-2.desktop ]]; then
            if command -v sudo >/dev/null 2>&1; then
                sudo "$HOME/.local/bin/install-niri-2-sddm.sh" 2>/dev/null || true
            fi
        fi
    fi
}
