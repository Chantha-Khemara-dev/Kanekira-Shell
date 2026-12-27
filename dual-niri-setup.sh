#!/usr/bin/env bash
# One-line Dual Niri installer for Kanekira-Shell + Official iNiR:
#   curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/dual-niri-setup.sh | bash
#
# Sets up two completely isolated Niri sessions automatically:
#   - Niri 1 (iNiR)        : ~/.config/niri/config.kdl   (Official iNiR, auto-installed if missing)
#   - Niri 2 (Serpantinum) : ~/.config/niri-2/config.kdl (Kanekira-Shell 3-Mode UI)
set -euo pipefail

main() {
    local slug="${REPO_SLUG:-Chantha-Khemara-dev/Kanekira-Shell}"
    local branch="${SERPANTINUM_BRANCH:-main}"

    # If Kanekira-Shell is already installed locally and up-to-date enough to have the setup script,
    # run it directly (unless --update was requested).
    local run_update=false
    local pass_args=()
    for arg in "$@"; do
        if [[ "$arg" == "--update" ]]; then
            run_update=true
        else
            pass_args+=("$arg")
        fi
    done

    local local_setup=""
    for cand in \
        "$HOME/.config/quickshell/serpantinum/scripts/bin/setup-dual-niri-inir.sh" \
        "$HOME/.local/share/serpantinum/scripts/bin/setup-dual-niri-inir.sh"; do
        if [[ -x "$cand" ]]; then
            local_setup="$cand"
            break
        fi
    done

    if [[ -n "$local_setup" && "$run_update" == false ]]; then
        if [ -t 0 ]; then
            exec bash "$local_setup" "${pass_args[@]}"
        elif [ -r /dev/tty ]; then
            exec bash "$local_setup" "${pass_args[@]}" < /dev/tty
        else
            exec bash "$local_setup" "${pass_args[@]}"
        fi
    fi

    # Otherwise install/update Kanekira-Shell with --dual-niri enabled (auto-handles iNiR + Niri 2 + SDDM).
    local dir
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    curl -fsSL "https://raw.githubusercontent.com/${slug}/${branch}/install/install.sh" -o "$dir/install.sh"
    if [ -t 0 ]; then
        bash "$dir/install.sh" --dual-niri "${pass_args[@]}"
    elif [ -r /dev/tty ]; then
        bash "$dir/install.sh" --dual-niri "${pass_args[@]}" < /dev/tty
    else
        bash "$dir/install.sh" --dual-niri "${pass_args[@]}"
    fi
}

main "$@"
