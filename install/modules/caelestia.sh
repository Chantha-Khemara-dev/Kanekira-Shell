#!/usr/bin/env bash

# Installs and configures Real Caelestia Mode (Hyprland + Niri), caelestia-cli,
# Cava visualiser config, 360px video wallpaper thumbnails, and mode switch .desktop entries.
setup_caelestia_mode() {
    local project_root="${1:-$HOME/.local/share/serpantinum}"
    local patch_dir="$project_root/modes/caelestia-patches"
    local target_base="$HOME/.local/share/serpantinum"
    local cae_repo="$HOME/.local/share/caelestia-niri"
    local cae_pfx="$HOME/.local/opt/caelestia-niri"
    local cli_pfx="$HOME/.local/opt/caelestia-cli"

    # 1. Clone caelestia-niri if missing (contains upstream/ for Hyprland + run/ for Niri)
    if [[ ! -d "$cae_repo/.git" ]] && command -v git &>/dev/null; then
        mkdir -p "$(dirname "$cae_repo")"
        git clone --recursive https://github.com/tadeasf/caelestia-niri.git "$cae_repo" >/dev/null 2>&1 || true
    fi

    # 2. Build C++ plugins (aubio, libcava, m3shapes, Caelestia.*) if missing
    if [[ -d "$cae_repo" && ! -d "$cae_pfx/qml/Caelestia/Config" ]]; then
        if declare -f pm_install &>/dev/null; then
            pm_install cmake ninja meson pkgconf fftw iniparser libqalculate uv 2>/dev/null || true
        fi
        if [[ -x "$cae_repo/build.py" ]]; then
            CAELESTIA_PREFIX="$cae_pfx" python3 "$cae_repo/build.py" >/dev/null 2>&1 || true
        fi
    fi

    # 3. Install real caelestia-dots/cli (Python >= 3.13) into isolated venv if missing
    if [[ ! -x "$cli_pfx/bin/caelestia" ]]; then
        mkdir -p "$(dirname "$cli_pfx")"
        if command -v uv &>/dev/null; then
            uv venv "$cli_pfx" --python 3.13 --clear >/dev/null 2>&1 || uv venv "$cli_pfx" --python python3 --clear >/dev/null 2>&1 || true
            if [[ -x "$cli_pfx/bin/python" ]]; then
                uv pip install --python "$cli_pfx/bin/python" git+https://github.com/caelestia-dots/cli.git >/dev/null 2>&1 || true
            fi
        elif command -v python3 &>/dev/null; then
            python3 -m venv "$cli_pfx" >/dev/null 2>&1 || true
            [[ -x "$cli_pfx/bin/pip" ]] && "$cli_pfx/bin/pip" install -q git+https://github.com/caelestia-dots/cli.git >/dev/null 2>&1 || true
        fi
    fi

    # 4. Link modes/caelestia -> ~/.local/share/caelestia-niri/run for both install roots
    if [[ -d "$cae_repo/run" ]]; then
        local root_dir
        for root_dir in "$target_base" "$HOME/.config/quickshell/serpantinum"; do
            if [[ -d "$root_dir" && ! -L "$root_dir" ]]; then
                mkdir -p "$root_dir/modes"
                ln -sfn "$cae_repo/run" "$root_dir/modes/caelestia"
            fi
        done
    fi

    # 5. Apply portable Kanekira Caelestia patches (shared -> upstream + run + overlay; niri -> run + overlay)
    if [[ -d "$patch_dir/shared" ]]; then
        local dest rel
        while IFS= read -r -d '' f; do
            rel="${f#"$patch_dir/shared/"}"
            for dest in "$cae_repo/upstream" "$cae_repo/run" "$cae_repo/overlay"; do
                [[ -d "$dest" ]] || continue
                mkdir -p "$dest/$(dirname "$rel")"
                cp -f "$f" "$dest/$rel"
                [[ "$rel" == scripts/* ]] && chmod +x "$dest/$rel" 2>/dev/null || true
            done
        done < <(find "$patch_dir/shared" -type f -print0)
    fi

    if [[ -d "$patch_dir/niri" ]]; then
        local dest rel
        while IFS= read -r -d '' f; do
            rel="${f#"$patch_dir/niri/"}"
            for dest in "$cae_repo/run" "$cae_repo/overlay"; do
                [[ -d "$dest" ]] || continue
                mkdir -p "$dest/$(dirname "$rel")"
                cp -f "$f" "$dest/$rel"
                [[ "$rel" == scripts/* ]] && chmod +x "$dest/$rel" 2>/dev/null || true
            done
        done < <(find "$patch_dir/niri" -type f -print0)
    fi

    # 6. Safe cli.json (never overwrite user's GTK/Qt/Chrome/Discord themes on scheme changes)
    mkdir -p "$HOME/.config/caelestia" "$HOME/.local/state/caelestia"
    if [[ -f "$patch_dir/cli.json" && ! -f "$HOME/.config/caelestia/cli.json" ]]; then
        cp "$patch_dir/cli.json" "$HOME/.config/caelestia/cli.json"
    fi

    # Seed initial Caelestia shell.json if missing
    if [[ ! -f "$HOME/.config/caelestia/shell.json" ]]; then
        cat > "$HOME/.config/caelestia/shell.json" <<'JSONEOF'
{
    "appearance": {
        "transparency": {
            "enabled": false
        }
    },
    "background": {
        "visualiser": {
            "autoHide": true,
            "blur": false,
            "enabled": true
        },
        "wallpaperEnabled": true
    },
    "bar": {
        "workspaces": {
            "showUnoccupied": false,
            "shown": 10
        }
    },
    "launcher": {
        "showOnHover": false
    }
}
JSONEOF
    fi

    # Seed initial scheme.json if missing
    if [[ ! -f "$HOME/.local/state/caelestia/scheme.json" && -x "$cli_pfx/bin/caelestia" ]]; then
        "$cli_pfx/bin/caelestia" scheme set -n catppuccin -f mocha >/dev/null 2>&1 || true
    fi

    # 7. Fix ~/.config/cava/config if missing or containing broken __inir_no_music__ source
    if [[ -f "$patch_dir/cava.config" ]]; then
        if [[ ! -f "$HOME/.config/cava/config" ]] || grep -q "__inir_no_music__" "$HOME/.config/cava/config" 2>/dev/null; then
            mkdir -p "$HOME/.config/cava"
            cp "$patch_dir/cava.config" "$HOME/.config/cava/config"
        fi
    fi

    # 8. Install 3-Mode switcher .desktop entries using portable $HOME path
    local apps_dir="$HOME/.local/share/applications"
    mkdir -p "$apps_dir"
    cat > "$apps_dir/kanekira-switch-serpantinum.desktop" <<DESKEOF
[Desktop Entry]
Type=Application
Name=Switch to Serpantinum UI (Mode 1)
Comment=Switch desktop shell to Serpantinum UI
Exec=$HOME/.local/bin/hypr-mode-toggle.sh serpantinum
Icon=preferences-desktop-theme
Terminal=false
Categories=System;Settings;
DESKEOF
    cat > "$apps_dir/kanekira-switch-win11.desktop" <<DESKEOF
[Desktop Entry]
Type=Application
Name=Switch to Windows 11 UI (Mode 2)
Comment=Switch desktop shell to Windows 11 UI
Exec=$HOME/.local/bin/hypr-mode-toggle.sh win11
Icon=preferences-desktop-display
Terminal=false
Categories=System;Settings;
DESKEOF
    cat > "$apps_dir/kanekira-switch-caelestia.desktop" <<DESKEOF
[Desktop Entry]
Type=Application
Name=Switch to Real Caelestia Shell (Mode 3)
Comment=Switch desktop shell to Caelestia Shell
Exec=$HOME/.local/bin/hypr-mode-toggle.sh caelestia
Icon=preferences-desktop-wallpaper
Terminal=false
Categories=System;Settings;
DESKEOF
    cat > "$apps_dir/hypr-win11-settings.desktop" <<DESKEOF
[Desktop Entry]
Name=Settings
GenericName=Shell Settings
Comment=Settings for Serpantinum & Windows 11 UI
Exec=$HOME/.local/bin/hypr-ui-cmd.sh settings
Icon=preferences-system
Terminal=false
Type=Application
Categories=Settings;System;
Keywords=settings;preferences;win11;serpantinum;theme;bar;wallpaper;
NoDisplay=false
StartupWMClass=hypr-win11-settings
DESKEOF

    # 9. Pre-generate 360px JPEG thumbnails for video wallpapers (prevents freeze in Wallpapers grid)
    local wp_dir="$HOME/Pictures/Wallpapers"
    local thumb_dir="${XDG_CACHE_HOME:-$HOME/.cache}/caelestia/video-thumbs"
    if [[ -d "$wp_dir" ]] && command -v ffmpeg &>/dev/null; then
        mkdir -p "$thumb_dir"
        find "$wp_dir" -maxdepth 4 -type f \( -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.webm' -o -iname '*.mov' -o -iname '*.avi' \) -print0 |
            xargs -0 -n 1 -P 4 bash -c '
                f="$1"; wp_dir="$2"; thumb_dir="$3"
                rel="${f#"${wp_dir%/}/"}"
                [ "$rel" = "$f" ] && rel="$(basename "$f")"
                out="$thumb_dir/${rel//\//__}.jpg"
                if [ ! -s "$out" ]; then
                    ffmpeg -y -loglevel error -ss 00:00:01 -i "$f" -vframes 1 -vf "scale=360:-2" -q:v 4 "$out" 2>/dev/null ||
                        ffmpeg -y -loglevel error -i "$f" -vframes 1 -vf "scale=360:-2" -q:v 4 "$out" 2>/dev/null || true
                fi
            ' _ "$wp_dir" "$thumb_dir" || true
    fi
}
