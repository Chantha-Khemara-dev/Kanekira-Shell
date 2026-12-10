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

dest=""
for root in /usr/local/share/sddm/themes /usr/share/sddm/themes; do
    if [[ -d "$root/$theme" ]]; then
        dest="$root/$theme"
        break
    fi
done

if [[ -z "$dest" && -n "$vendored" ]]; then
    dest="/usr/share/sddm/themes/$theme"
    mkdir -p "$dest" || exit 3
    cp -r "$vendored/." "$dest/" || exit 3
    chmod -R a+rX "$dest" 2>/dev/null || true
fi

# Unknown theme (not installed anywhere and not vendored): fail cleanly
# instead of pointing Current= at a greeter that does not exist.
[[ -n "$dest" && -d "$dest" ]] || exit 3

# The background syncer (running as the user) must be able to rewrite the
# greeter background without sudo/pkexec prompts. Hand over just the
# directory holding the configured background (assets/ for ii-pixel,
# images/ for elarun, the theme root for maldives).
bg_rel=""
for conf in "$dest/theme.conf.user" "$dest/theme.conf"; do
    [[ -f "$conf" ]] || continue
    bg_rel="$(grep -iE '^[[:space:]]*(defaultbackground|background)[[:space:]]*=' "$conf" 2>/dev/null | head -n1 | cut -d= -f2- | tr -d ' \t\r\"' || true)"
    [[ -n "$bg_rel" ]] && break
done
bg_dir="$dest"
case "$bg_rel" in
    /*) bg_dir="$(dirname "$bg_rel")" ;;
    */*) bg_dir="$dest/$(dirname "$bg_rel")" ;;
esac
mkdir -p "$bg_dir" 2>/dev/null || true
if [[ -n "$call_user" ]]; then
    chown -R "$call_user" "$bg_dir" 2>/dev/null || true
    if [[ -d "$dest/assets" ]]; then
        chown -R "$call_user" "$dest/assets" 2>/dev/null || true
    fi
fi

mkdir -p /etc/sddm.conf.d || exit 4
printf '[Theme]\nCurrent=%s\n' "$theme" > /etc/sddm.conf.d/99-serpantinum-sddm.conf || exit 4

# Re-sync the current desktop wallpaper into the newly selected theme
# (as the calling user, so file ownership stays correct).
sync_py=""
for cand in \
    "$repo/scripts/bin/sync-wallpaper.py" \
    "${user_home:+$user_home/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper.py}" \
    "${user_home:+$user_home/.local/bin/sync-wallpaper.py}" \
    "/usr/local/bin/sync-wallpaper.py"; do
    if [[ -n "$cand" && -f "$cand" ]]; then
        sync_py="$cand"
        break
    fi
done
if [[ -n "$sync_py" && -n "$call_user" && -n "$user_home" ]]; then
    if command -v runuser >/dev/null 2>&1; then
        runuser -u "$call_user" -- env HOME="$user_home" \
            python3 "$sync_py" --apply-sddm --theme "$theme" >/dev/null 2>&1 || true
    elif command -v sudo >/dev/null 2>&1; then
        sudo -u "$call_user" env HOME="$user_home" \
            python3 "$sync_py" --apply-sddm --theme "$theme" >/dev/null 2>&1 || true
    fi
fi
exit 0
