#!/usr/bin/env bash
# Root helper (run via pkexec from Settings > SDDM): install the vendored
# ii-pixel theme when needed and point SDDM at the chosen theme.
# Usage: sddm-apply-theme.sh <theme-name>
set -u

theme="${1:-}"
[[ -n "$theme" ]] || exit 2
case "$theme" in
    *[!A-Za-z0-9._-]*|"") exit 2 ;;
esac

self="$(readlink -f "$0" 2>/dev/null || echo "$0")"
repo="$(dirname "$(dirname "$(dirname "$self")")")"

# Calling user (for assets ownership so wallpaper sync needs no sudo later)
call_user=""
if [[ -n "${PKEXEC_UID:-}" ]]; then
    call_user="$(id -un "$PKEXEC_UID" 2>/dev/null || true)"
fi
[[ -n "$call_user" ]] || call_user="$(logname 2>/dev/null || true)"
[[ -n "$call_user" ]] || call_user="${SUDO_USER:-}"
user_home=""
if [[ -n "$call_user" ]]; then
    user_home="$(getent passwd "$call_user" 2>/dev/null | cut -d: -f6 || true)"
fi

vendored=""
for cand in \
    "$repo/config/sddm/themes/$theme" \
    "${user_home:+$user_home/.config/sddm/themes/$theme}" \
    "${user_home:+$user_home/.local/share/serpantinum/config/sddm/themes/$theme}"; do
    if [[ -n "$cand" && -d "$cand" ]]; then
        vendored="$cand"
        break
    fi
done

dest="/usr/share/sddm/themes/$theme"
if [[ ! -d "$dest" && -n "$vendored" ]]; then
    mkdir -p "$dest" || exit 3
    cp -r "$vendored/." "$dest/" || exit 3
    chmod -R a+rX "$dest" 2>/dev/null || true
    # The background syncer (running as the user) must be able to rewrite the
    # greeter background without sudo/pkexec prompts.
    if [[ -n "$call_user" && -d "$dest/assets" ]]; then
        chown -R "$call_user" "$dest/assets" 2>/dev/null || true
    fi
fi

[[ -d "$dest" ]] || exit 3

mkdir -p /etc/sddm.conf.d || exit 4
printf '[Theme]\nCurrent=%s\n' "$theme" > /etc/sddm.conf.d/99-serpantinum-sddm.conf || exit 4
exit 0
