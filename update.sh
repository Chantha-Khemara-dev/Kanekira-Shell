#!/usr/bin/env bash
# One-line Kanekira-Shell updater (auto-preserves Dual Niri + iNiR if present):
#   curl -fsSL https://raw.githubusercontent.com/Chantha-Khemara-dev/Kanekira-Shell/main/update.sh | bash
# Pass --dual-niri to also auto-configure Dual Niri (Niri 1 = Official iNiR, Niri 2 = Serpantinum).
set -euo pipefail

main() {
    local slug="${REPO_SLUG:-Chantha-Khemara-dev/Kanekira-Shell}"
    local branch="${SERPANTINUM_BRANCH:-main}"
    local dir
    dir="$(mktemp -d)"
    trap 'rm -rf "$dir"' EXIT
    curl -fsSL "https://raw.githubusercontent.com/${slug}/${branch}/install/install.sh" -o "$dir/install.sh"
    if [ -t 0 ]; then
        bash "$dir/install.sh" "$@"
    elif [ -r /dev/tty ]; then
        bash "$dir/install.sh" "$@" < /dev/tty
    else
        bash "$dir/install.sh" "$@"
    fi
}

main "$@"
