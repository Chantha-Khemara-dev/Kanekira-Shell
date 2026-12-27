#!/usr/bin/env bash

EXTRA_CONFIGS=(
    "kitty"
    "alacritty"
    "fish"
    "fastfetch"
    "starship.toml"
    "waybar"
    "btop"
    "cava"
    "gtk-3.0"
    "gtk-4.0"
    "dxvk.conf"
)

render_wallpaper_progress() {
    local current="$1"
    local total="$2"
    local label="${3:-Installing wallpapers}"
    local bar_width=30
    local percent=0
    if [ "$total" -gt 0 ]; then
        percent=$(( current * 100 / total ))
    fi
    local filled=0
    if [ "$total" -gt 0 ]; then
        filled=$(( current * bar_width / total ))
    fi
    local empty=$(( bar_width - filled ))
    local bar_fill=""
    local bar_empty=""
    if [ "$filled" -gt 0 ]; then
        bar_fill=$(printf "%*s" "$filled" "" | tr ' ' '=')
    fi
    if [ "$empty" -gt 0 ]; then
        bar_empty=$(printf "%*s" "$empty" "" | tr ' ' ' ')
    fi
    printf "\r\e[36m[ INFO ]\e[0m %s \e[32m[%s%s]\e[0m %3d%% (%d/%d)" "$label" "$bar_fill" "$bar_empty" "$percent" "$current" "$total"
}

get_wallpaper_dir() {
    local user_pics=""
    if [ -f "$HOME/.config/user-dirs.dirs" ]; then
        user_pics=$(grep '^XDG_PICTURES_DIR' "$HOME/.config/user-dirs.dirs" 2>/dev/null | cut -d= -f2 | tr -d '"' | sed "s|\$HOME|$HOME|g")
    fi
    if [[ -z "$user_pics" || "$user_pics" == "$HOME" ]]; then
        if command -v xdg-user-dir &>/dev/null; then
            user_pics="$(xdg-user-dir PICTURES 2>/dev/null || true)"
        fi
    fi
    if [[ -z "$user_pics" || "$user_pics" == "$HOME" ]]; then
        user_pics="$HOME/Pictures"
    fi
    user_pics="${user_pics%/}"
    echo "$user_pics/Wallpapers"
}

install_wallpapers() {
    local full_pack="${1:-true}"
    local wallpaper_dir
    wallpaper_dir=$(get_wallpaper_dir)
    local wallpaper_repo="https://github.com/ilyamiro/shell-wallpapers.git"
    local clone_dir="${XDG_CACHE_HOME:-"$HOME/.cache"}/serpantinum-wallpapers"

    mkdir -p "$wallpaper_dir"

    local sync_success=false
    if [ -d "$clone_dir/.git" ]; then
        if git -C "$clone_dir" fetch --depth 1 origin 2>/dev/null; then
            if git -C "$clone_dir" reset --hard FETCH_HEAD 2>/dev/null || \
               git -C "$clone_dir" reset --hard origin/HEAD 2>/dev/null || \
               git -C "$clone_dir" reset --hard origin/main 2>/dev/null || \
               git -C "$clone_dir" reset --hard origin/master 2>/dev/null; then
                sync_success=true
            fi
        fi
    fi

    if [ "$sync_success" != true ]; then
        rm -rf "$clone_dir"
        echo -e "\n\e[36m[ INFO ]\e[0m Cloning wallpapers repository..."
        git clone --depth 1 "$wallpaper_repo" "$clone_dir" 2>/dev/null || true
    fi

    local src_dir="$clone_dir"
    if [ -d "$clone_dir/images" ]; then
        src_dir="$clone_dir/images"
    fi

    if [ ! -d "$src_dir" ]; then
        return 0
    fi

    if [ "$full_pack" = true ]; then
        local files=()
        while IFS= read -r f; do
            [[ -n "$f" ]] && files+=("$f")
        done < <(find "$src_dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" -o -iname "*.webp" \) 2>/dev/null)

        local total=${#files[@]}
        local count=0

        if [ "$total" -gt 0 ]; then
            for file in "${files[@]}"; do
                cp "$file" "$wallpaper_dir/" 2>/dev/null || true
                count=$((count + 1))
                render_wallpaper_progress "$count" "$total" "Installing wallpapers"
            done
            echo ""
        else
            find "$src_dir" -type f ! -name "README.md" ! -name "LICENSE" ! -path "*/.git/*" -exec cp {} "$wallpaper_dir/" \; 2>/dev/null || true
        fi
    else
        if [ -z "$(ls -A "$wallpaper_dir" 2>/dev/null | grep -iE '\.(jpg|jpeg|png|gif|webp)$')" ]; then
            local random_pics=()
            while IFS= read -r pic; do
                [[ -n "$pic" ]] && random_pics+=("$pic")
            done < <(find "$src_dir" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.gif" -o -iname "*.webp" \) 2>/dev/null | shuf -n 3)

            local total=${#random_pics[@]}
            local count=0

            if [ "$total" -gt 0 ]; then
                for pic in "${random_pics[@]}"; do
                    cp "$pic" "$wallpaper_dir/" 2>/dev/null || true
                    count=$((count + 1))
                    render_wallpaper_progress "$count" "$total" "Installing wallpapers"
                done
                echo ""
            fi
        fi
    fi
}

resolve_sddm_backend() {
    local requested_wayland="${1:-false}"
    local wayland_cmd="" bin

    if bin="$(find_sddm_binary weston)"; then
        wayland_cmd="$bin --shell=kiosk"
    elif bin="$(find_sddm_binary kwin_wayland)"; then
        wayland_cmd="$bin --no-global-shortcuts --no-lockscreen --locale1"
    fi

    local has_xorg=false
    if sddm_has_xorg; then
        has_xorg=true
    fi

    if [ "$requested_wayland" = true ]; then
        if [ -n "$wayland_cmd" ]; then
            printf 'wayland\n%s\n' "$wayland_cmd"
            return 0
        elif [ "$has_xorg" = true ]; then
            echo -e "  \e[33m[ WARN ]\e[0m $(t "installer.deploy.sddm_no_wayland_compositor")" >&2
            echo "x11"
            return 0
        fi
    else
        if [ "$has_xorg" = true ]; then
            echo "x11"
            return 0
        elif [ -n "$wayland_cmd" ]; then
            echo -e "  \e[33m[ WARN ]\e[0m $(t "installer.deploy.sddm_no_xorg" "compositor=${wayland_cmd%% *}")" >&2
            printf 'wayland\n%s\n' "$wayland_cmd"
            return 0
        fi
    fi

    echo -e "  \e[31m[ ERROR ]\e[0m $(t "installer.deploy.sddm_no_backend")" >&2
    return 1
}

configure_sddm_cursor() {
    local conf="$1" theme=""
    if [ -d /usr/share/icons/Adwaita/cursors ]; then
        theme="Adwaita"
    else
        theme="$(find /usr/share/icons -mindepth 2 -maxdepth 2 -type d -name cursors 2>/dev/null | head -n 1 | xargs -r dirname | xargs -r basename)"
    fi
    [ -n "$theme" ] || return 0
    sudo sed -i -e "/^ThemeDir=/a CursorTheme=$theme" -e "/^ThemeDir=/a CursorSize=24" "$conf"
}

setup_sddm() {
    local project_root="$1"
    local install_state="${2:-$INSTALL_STATE}"
    local is_reinstall="${3:-$IS_REINSTALL}"

    if [ "$OPT_SDDM" != true ]; then
        return 0
    fi

    local sddm_display_server=""
    local sddm_compositor_cmd=""
    local backend_output=""
    if ! backend_output=$(resolve_sddm_backend "$SDDM_WAYLAND"); then
        echo -e "  \e[33m[ WARN ]\e[0m $(t "installer.deploy.sddm_skipped")" >&2
        return 0
    fi

    {
        read -r sddm_display_server
        read -r sddm_compositor_cmd || true
    } <<< "$backend_output"

    local is_update=false
    if [[ "$install_state" == "current" && "$is_reinstall" != "true" ]]; then
        is_update=true
    fi

    local init_sys="generic"
    if declare -f detect_init_system >/dev/null; then
        init_sys=$(detect_init_system)
    fi

    echo -e "\n\e[36m[ INFO ]\e[0m $(t "installer.deploy.configuring_sddm")"

    if [ "$is_update" != true ] && [ "$REPLACE_DM" = true ]; then
        local dms=("gdm" "gdm3" "lightdm" "lxdm" "lxdm-gtk3" "ly" "greetd" "emptty")
        for dm in "${dms[@]}"; do
            if declare -f pm_disable_display_manager >/dev/null; then
                pm_disable_display_manager "$dm" "$init_sys"
            elif declare -f disable_system_service >/dev/null; then
                disable_system_service "$dm" "$init_sys"
            fi
            if pm_is_installed "$dm"; then
                echo "  $(t "installer.deploy.disabling_dm" "dm=$dm")"
                pm_remove_pkg "$dm"
            fi
        done
    fi

    sudo rm -rf /usr/share/sddm/themes/matugen-minimal
    sudo rm -rf /usr/share/sddm/themes/material-you
    sudo rm -rf /usr/share/sddm/themes/ii-pixel
    sudo rm -f /etc/sddm.conf.d/*matugen*.conf
    sudo rm -f /etc/sddm.conf.d/*material-you*.conf
    sudo rm -f /etc/sddm.conf.d/*ii-pixel*.conf

    if [ "$is_update" != true ] && [ -f /etc/sddm.conf ]; then
        sudo cp -a /etc/sddm.conf "/etc/sddm.conf.backup.$(date +%Y%m%d_%H%M%S)" 2>/dev/null || true
        sudo rm -f /etc/sddm.conf
    fi

    local sddm_theme_src="$project_root/config/sddm/themes/ii-pixel"
    local sddm_theme_dest="/usr/share/sddm/themes/ii-pixel"

    if [ -d "$sddm_theme_src" ]; then
        sudo mkdir -p "$sddm_theme_dest"
        sudo cp -r "$sddm_theme_src/." "$sddm_theme_dest/"
        sudo chmod -R 755 "$sddm_theme_dest"
        # Let the user's wallpaper sync rewrite the greeter background in
        # place, without sudo/pkexec prompts on every wallpaper change.
        sudo chown -R "$(id -un)" "$sddm_theme_dest/assets" 2>/dev/null || true
        if [ -d "$sddm_theme_src/font" ]; then
            sudo mkdir -p /usr/share/fonts/TTF
            sudo cp -r "$sddm_theme_src/font/"*.ttf /usr/share/fonts/TTF/ 2>/dev/null || true
            fc-cache -f /usr/share/fonts >/dev/null 2>&1 || true
        fi
    fi

    sudo mkdir -p /etc/sddm.conf.d

    if [ "$sddm_display_server" = "wayland" ]; then
        cat <<EOF | sudo tee /etc/sddm.conf.d/10-ii-pixel.conf > /dev/null
[Theme]
Current=ii-pixel
ThemeDir=/usr/share/sddm/themes

[General]
DisplayServer=wayland
GreeterEnvironment=QT_WAYLAND_DISABLE_WINDOWDECORATION=1
InputMethod=

[Wayland]
CompositorCommand=$sddm_compositor_cmd
EOF
    else
        cat <<EOF | sudo tee /etc/sddm.conf.d/10-ii-pixel.conf > /dev/null
[Theme]
Current=ii-pixel
ThemeDir=/usr/share/sddm/themes

[General]
DisplayServer=x11
InputMethod=
EOF
    fi

    if [ "$PM_SDDM_CURSOR_FIX" = true ]; then
        configure_sddm_cursor /etc/sddm.conf.d/10-ii-pixel.conf
    fi

    if declare -f pm_configure_sddm_session >/dev/null; then
        pm_configure_sddm_session /etc/sddm.conf.d/10-ii-pixel.conf
    fi

    if declare -f pm_enable_display_manager >/dev/null; then
        pm_enable_display_manager "sddm" "$init_sys"
    elif [[ "$init_sys" == "systemd" ]]; then
        sudo systemctl enable -f sddm.service 2>/dev/null || sudo systemctl enable sddm.service 2>/dev/null || true
    elif declare -f enable_system_service >/dev/null; then
        enable_system_service "sddm" "$init_sys"
    else
        case "$init_sys" in
            systemd)
                sudo systemctl enable -f sddm.service 2>/dev/null || sudo systemctl enable sddm.service 2>/dev/null || true
                ;;
            openrc)
                sudo rc-update add sddm default 2>/dev/null || true
                sudo rc-service sddm start 2>/dev/null || true
                ;;
            dinit)
                sudo dinitctl enable sddm 2>/dev/null || sudo dinitctl start sddm 2>/dev/null || true
                ;;
            runit)
                if [ -d "/etc/sv/sddm" ]; then
                    sudo ln -sf "/etc/sv/sddm" /var/service/ 2>/dev/null || true
                fi
                ;;
            s6)
                sudo s6-rc-bundle-update -b add default sddm 2>/dev/null || true
                ;;
            *)
                sudo systemctl enable sddm.service -f 2>/dev/null || true
                ;;
        esac
    fi

    echo -e "  \e[32m$(t "installer.deploy.sddm_success")\e[0m"
}

setup_pam_service() {
    local pam_dir="/etc/pam.d"
    local target="$pam_dir/serpantinum"
    local base=""

    [ -d "$pam_dir" ] || return 0
    [ -e /etc/NIXOS ] && return 0

    for candidate in system-auth login; do
        if [ -f "$pam_dir/$candidate" ]; then
            base="$candidate"
            break
        fi
    done
    [ -n "$base" ] || return 0

    local content=""
    if ! grep -qs "pam_fprintd" "$pam_dir/$base"; then
        content+="-auth       sufficient   pam_fprintd.so"$'\n'
    fi
    content+="auth        include      $base"$'\n'
    content+="account     include      $base"$'\n'

    if [ -f "$target" ] && [ "$(cat "$target" 2>/dev/null)" = "${content%$'\n'}" ]; then
        return 0
    fi

    printf '%s' "$content" | sudo tee "$target" >/dev/null 2>&1 || true
    sudo chmod 644 "$target" 2>/dev/null || true
}

setup_default_fish_shell() {
    local fish_bin=""
    fish_bin="$(command -v fish 2>/dev/null || true)"
    [ -n "$fish_bin" ] && [ -x "$fish_bin" ] || return 0

    if [ -f /etc/shells ] && ! grep -Fxq "$fish_bin" /etc/shells 2>/dev/null; then
        printf '%s\n' "$fish_bin" | sudo tee -a /etc/shells >/dev/null 2>&1 || true
    fi

    local current_shell=""
    current_shell="$(getent passwd "$USER" 2>/dev/null | cut -d: -f7 || true)"
    if [ "$current_shell" != "$fish_bin" ]; then
        sudo chsh -s "$fish_bin" "$USER" >/dev/null 2>&1 || sudo usermod -s "$fish_bin" "$USER" >/dev/null 2>&1 || true
    fi
}

remove_settings_desktop_entry() {
    local data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
    local apps_dir="$data_home/applications"
    local icons_dir="$data_home/icons/hicolor"

    if [ -f "$apps_dir/serpantinum-settings.desktop" ]; then
        rm -f "$apps_dir/serpantinum-settings.desktop"
        if command -v update-desktop-database >/dev/null 2>&1; then
            update-desktop-database "$apps_dir" >/dev/null 2>&1 || true
        fi
    fi

    if [ -f "$icons_dir/scalable/apps/serpantinum-settings.svg" ]; then
        rm -f "$icons_dir/scalable/apps/serpantinum-settings.svg"
        if command -v gtk-update-icon-cache >/dev/null 2>&1; then
            gtk-update-icon-cache -qf "$icons_dir" >/dev/null 2>&1 || true
        fi
    fi
}

deploy_package() {
    local REPO_ROOT="$1"
    local OLD_COMMIT="$2"
    local NEW_COMMIT="$3"
    local IS_REINSTALL="$4"
    local INSTALL_STATE="$5"
    shift 5
    local COMPOSITORS=("$@")

    local TARGET_BASE="$HOME/.local/share/serpantinum"
    local BIN_DIR="$HOME/.local/bin"

    local is_update=false
    if [[ "$INSTALL_STATE" == "current" && "$IS_REINSTALL" != "true" ]]; then
        is_update=true
    fi

    local do_full_deploy=true

    if [ "$IS_REINSTALL" != "true" ] && [ -n "$OLD_COMMIT" ] && [ "$OLD_COMMIT" != "unknown" ] && [ -d "$REPO_ROOT/.git" ] \
        && [ -f "$TARGET_BASE/src/quickshell/Shell.qml" ] \
        && [ -f "$TARGET_BASE/src/assets/shaders/effects/liquid_glass.frag.qsb" ]; then
        if git -C "$REPO_ROOT" cat-file -e "$OLD_COMMIT" 2>/dev/null; then
            do_full_deploy=false
        fi
    fi

    if [ "$do_full_deploy" = true ]; then
        rm -rf "$TARGET_BASE"
        mkdir -p "$TARGET_BASE/bin" "$TARGET_BASE/src" "$TARGET_BASE/modes" "$TARGET_BASE/scripts" "$BIN_DIR"

        if [ -d "$REPO_ROOT/bin" ] && [ "$(ls -A "$REPO_ROOT/bin" 2>/dev/null)" ]; then
            cp -r "$REPO_ROOT/bin/." "$TARGET_BASE/bin/"
            chmod +x "$TARGET_BASE/bin/"* 2>/dev/null || true
        fi

        if [ -d "$REPO_ROOT/src" ] && [ "$(ls -A "$REPO_ROOT/src" 2>/dev/null)" ]; then
            cp -r "$REPO_ROOT/src/." "$TARGET_BASE/src/"
            find "$TARGET_BASE/src/scripts" -type f \( -name "*.sh" -o -name "*.py" \) -exec chmod +x {} + 2>/dev/null || true
        fi

        if [ -d "$REPO_ROOT/modes" ] && [ "$(ls -A "$REPO_ROOT/modes" 2>/dev/null)" ]; then
            cp -r "$REPO_ROOT/modes/." "$TARGET_BASE/modes/"
            find "$TARGET_BASE/modes" -type f \( -name "*.sh" -o -name "*.py" -o -path "*/scripts/*" \) -exec chmod +x {} + 2>/dev/null || true
        fi

        if [ -d "$REPO_ROOT/scripts" ] && [ "$(ls -A "$REPO_ROOT/scripts" 2>/dev/null)" ]; then
            cp -r "$REPO_ROOT/scripts/." "$TARGET_BASE/scripts/"
            find "$TARGET_BASE/scripts" -type f -exec chmod +x {} + 2>/dev/null || true
        fi

        if [ "$is_update" != "true" ]; then
            local extra_backup_dir="$HOME/.config/kanekira-backup/backup_$(date +%Y%m%d_%H%M%S)"
            for cfg in "${EXTRA_CONFIGS[@]}"; do
                local src_cfg="$REPO_ROOT/config/$cfg"
                local dest_cfg="$HOME/.config/$cfg"
                if [ -d "$src_cfg" ]; then
                    if [ -d "$dest_cfg" ] && [ "$(ls -A "$dest_cfg" 2>/dev/null)" ]; then
                        mkdir -p "$extra_backup_dir/$cfg"
                        cp -a "$dest_cfg/." "$extra_backup_dir/$cfg/" 2>/dev/null || true
                    fi
                    mkdir -p "$dest_cfg"
                    cp -a "$src_cfg/." "$dest_cfg/"
                    find "$dest_cfg" -type f -name "*.sh" -exec chmod +x {} + 2>/dev/null || true
                elif [ -f "$src_cfg" ]; then
                    if [ -f "$dest_cfg" ]; then
                        mkdir -p "$extra_backup_dir"
                        cp -a "$dest_cfg" "$extra_backup_dir/" 2>/dev/null || true
                    fi
                    mkdir -p "$(dirname "$dest_cfg")"
                    cp "$src_cfg" "$dest_cfg"
                fi
            done
        fi

        if [ "$is_update" != "true" ]; then
            for comp in "${COMPOSITORS[@]}"; do
                local target_config_name
                case "$comp" in
                    hyprland) target_config_name="hypr" ;;
                    niri) target_config_name="${SERPANTINUM_NIRI_CONFIG_NAME:-niri}" ;;
                    sway) target_config_name="sway" ;;
                    *) target_config_name="$comp" ;;
                esac

                local TARGET_CONFIG_DIR="$HOME/.config/$target_config_name"
                local BACKUP_BASE="$HOME/.config/${target_config_name}_backup"
                local BACKUP_DIR="$BACKUP_BASE/backup_$(date +%Y%m%d_%H%M%S)"

                local SRC_COMP_DIR=""
                if [ -d "$REPO_ROOT/compositors/$comp" ] && [ "$(ls -A "$REPO_ROOT/compositors/$comp" 2>/dev/null)" ]; then
                    SRC_COMP_DIR="$REPO_ROOT/compositors/$comp"
                elif [ -d "$REPO_ROOT/compositor/$comp" ] && [ "$(ls -A "$REPO_ROOT/compositor/$comp" 2>/dev/null)" ]; then
                    SRC_COMP_DIR="$REPO_ROOT/compositor/$comp"
                fi

                if [ -n "$SRC_COMP_DIR" ]; then
                    if [ -d "$TARGET_CONFIG_DIR" ] && [ "$(ls -A "$TARGET_CONFIG_DIR" 2>/dev/null)" ]; then
                        mkdir -p "$BACKUP_DIR"
                        cp -a "$TARGET_CONFIG_DIR/." "$BACKUP_DIR/" 2>/dev/null || true
                    fi

                    mkdir -p "$TARGET_CONFIG_DIR"
                    cp -r "$SRC_COMP_DIR/." "$TARGET_CONFIG_DIR/"

                    find "$TARGET_CONFIG_DIR" -type f -o -type l | while IFS= read -r dest_file; do
                        local rel_path="${dest_file#$TARGET_CONFIG_DIR/}"
                        if [ ! -e "$SRC_COMP_DIR/$rel_path" ] && [ ! -L "$SRC_COMP_DIR/$rel_path" ]; then
                            rm -f "$dest_file"
                        fi
                    done

                    find "$TARGET_CONFIG_DIR" -depth -type d -empty ! -path "$TARGET_CONFIG_DIR" -delete 2>/dev/null || true
                fi
            done
        fi
    else
        mkdir -p "$TARGET_BASE/bin" "$TARGET_BASE/src" "$BIN_DIR"

        local changed_files=""
        local deleted_files=""

        if [ "$OLD_COMMIT" != "$NEW_COMMIT" ]; then
            changed_files=$(git -C "$REPO_ROOT" diff --name-only --no-renames --diff-filter=AM "$OLD_COMMIT" "$NEW_COMMIT" 2>/dev/null || true)
            deleted_files=$(git -C "$REPO_ROOT" diff --name-only --no-renames --diff-filter=D "$OLD_COMMIT" "$NEW_COMMIT" 2>/dev/null || true)
        fi

        if [ -n "$deleted_files" ]; then
            while IFS= read -r file; do
                [[ -z "$file" ]] && continue
                if [[ "$file" == bin/* ]]; then
                    rm -f "$TARGET_BASE/$file"
                elif [[ "$file" == src/* ]]; then
                    rm -f "$TARGET_BASE/$file"
                elif [[ "$file" == modes/* ]]; then
                    rm -f "$TARGET_BASE/$file"
                elif [[ "$file" == scripts/* ]]; then
                    rm -f "$TARGET_BASE/$file"
                elif [[ "$file" == config/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local rel_cfg="${file#config/}"
                        local cfg_name="${rel_cfg%%/*}"
                        for cfg in "${EXTRA_CONFIGS[@]}"; do
                            if [[ "$cfg" == "$cfg_name" ]]; then
                                rm -f "$HOME/.config/$rel_cfg"
                            fi
                        done
                    fi
                elif [[ "$file" == compositors/* || "$file" == compositor/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local comp_part="${file#compositor*/}"
                        local comp_name="${comp_part%%/*}"
                        local comp_file="${comp_part#*/}"
                        for comp in "${COMPOSITORS[@]}"; do
                            if [[ "$comp" == "$comp_name" ]]; then
                                local target_config_name
                                case "$comp" in
                                    hyprland) target_config_name="hypr" ;;
                                    niri) target_config_name="${SERPANTINUM_NIRI_CONFIG_NAME:-niri}" ;;
                                    sway) target_config_name="sway" ;;
                                    *) target_config_name="$comp" ;;
                                esac
                                rm -f "$HOME/.config/$target_config_name/$comp_file"
                            fi
                        done
                    fi
                fi
            done <<< "$deleted_files"
        fi

        if [ -n "$changed_files" ]; then
            while IFS= read -r file; do
                [[ -z "$file" ]] && continue
                if [[ "$file" == bin/* ]]; then
                    mkdir -p "$(dirname "$TARGET_BASE/$file")"
                    cp "$REPO_ROOT/$file" "$TARGET_BASE/$file"
                    chmod +x "$TARGET_BASE/$file" 2>/dev/null || true
                elif [[ "$file" == src/* ]]; then
                    mkdir -p "$(dirname "$TARGET_BASE/$file")"
                    cp "$REPO_ROOT/$file" "$TARGET_BASE/$file"
                    if [[ "$file" == *.sh || "$file" == *.py ]]; then
                        chmod +x "$TARGET_BASE/$file" 2>/dev/null || true
                    fi
                elif [[ "$file" == modes/* ]]; then
                    mkdir -p "$(dirname "$TARGET_BASE/$file")"
                    cp "$REPO_ROOT/$file" "$TARGET_BASE/$file"
                    if [[ "$file" == *.sh || "$file" == *.py || "$file" == */scripts/* ]]; then
                        chmod +x "$TARGET_BASE/$file" 2>/dev/null || true
                    fi
                elif [[ "$file" == scripts/* ]]; then
                    mkdir -p "$(dirname "$TARGET_BASE/$file")"
                    cp "$REPO_ROOT/$file" "$TARGET_BASE/$file"
                    chmod +x "$TARGET_BASE/$file" 2>/dev/null || true
                elif [[ "$file" == config/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local rel_cfg="${file#config/}"
                        local cfg_name="${rel_cfg%%/*}"
                        for cfg in "${EXTRA_CONFIGS[@]}"; do
                            if [[ "$cfg" == "$cfg_name" ]]; then
                                mkdir -p "$(dirname "$HOME/.config/$rel_cfg")"
                                cp "$REPO_ROOT/$file" "$HOME/.config/$rel_cfg"
                            fi
                        done
                    fi
                elif [[ "$file" == compositors/* || "$file" == compositor/* ]]; then
                    if [ "$is_update" != "true" ]; then
                        local comp_part="${file#compositor*/}"
                        local comp_name="${comp_part%%/*}"
                        local comp_file="${comp_part#*/}"
                        for comp in "${COMPOSITORS[@]}"; do
                            if [[ "$comp" == "$comp_name" ]]; then
                                local target_config_name
                                case "$comp" in
                                    hyprland) target_config_name="hypr" ;;
                                    niri) target_config_name="${SERPANTINUM_NIRI_CONFIG_NAME:-niri}" ;;
                                    sway) target_config_name="sway" ;;
                                    *) target_config_name="$comp" ;;
                                esac
                                mkdir -p "$(dirname "$HOME/.config/$target_config_name/$comp_file")"
                                cp "$REPO_ROOT/$file" "$HOME/.config/$target_config_name/$comp_file"
                            fi
                        done
                    fi
                fi
            done <<< "$changed_files"
        fi
    fi

    if [ -f "$REPO_ROOT/version.txt" ]; then
        rm -f "$TARGET_BASE/src/version.txt"
        cp "$REPO_ROOT/version.txt" "$TARGET_BASE/src/version.txt"
    fi

    # Clear stale QML bytecode & Qt shader caches so updated QML/QSB files
    # never collide with cached artifacts from an older release.
    rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/qmlcache" \
           "${XDG_CACHE_HOME:-$HOME/.cache}/serpantinum/qmlcache" \
           "${XDG_CACHE_HOME:-$HOME/.cache}/qtshadercache-x86_64-little_endian-lp64" 2>/dev/null || true

    if [ -f "$TARGET_BASE/bin/serpantinum" ]; then
        ln -sf "$TARGET_BASE/bin/serpantinum" "$BIN_DIR/serpantinum"
        sudo ln -sf "$TARGET_BASE/bin/serpantinum" /usr/local/bin/serpantinum 2>/dev/null || true
    fi

    if [ -f "$TARGET_BASE/bin/serpantinumd" ]; then
        ln -sf "$TARGET_BASE/bin/serpantinumd" "$BIN_DIR/serpantinumd"
        sudo ln -sf "$TARGET_BASE/bin/serpantinumd" /usr/local/bin/serpantinumd 2>/dev/null || true
    fi

    if [ -d "$TARGET_BASE/scripts/bin" ]; then
        for helper in "$TARGET_BASE/scripts/bin/"*; do
            [ -f "$helper" ] || continue
            chmod +x "$helper" 2>/dev/null || true
            local helper_name
            helper_name="$(basename "$helper")"
            ln -sf "$helper" "$BIN_DIR/$helper_name"
            if [ "$helper_name" != "serpantinum-core" ]; then
                sudo ln -sf "$helper" "/usr/local/bin/$helper_name" 2>/dev/null || true
            fi
        done
    fi

    local qs_link="$HOME/.config/quickshell/serpantinum"
    if [ ! -e "$qs_link" ] && [ ! -L "$qs_link" ]; then
        mkdir -p "$(dirname "$qs_link")"
        ln -sf "$TARGET_BASE" "$qs_link"
    fi

    mkdir -p "$HOME/.config/serpantinum"
    if [ ! -f "$HOME/.config/serpantinum/active-mode" ]; then
        printf 'serpantinum\n' > "$HOME/.config/serpantinum/active-mode"
    fi

    remove_settings_desktop_entry

    setup_pam_service

    sanitize_compositor_blackscreen_configs() {
        # Fix hardware-specific Hyprland/Niri configs on existing installs during
        # updates without overwriting user customizations.
        if [ ! -e "/dev/dri/intel-igpu" ]; then
            local hypr_env="$HOME/.config/hypr/config/env.lua"
            if [ -f "$hypr_env" ] && grep -Fq '/dev/dri/intel-igpu' "$hypr_env" && ! grep -Fq 'file_exists' "$hypr_env"; then
                sed -i \
                    -e 's|^hl\.env("__EGL_VENDOR_LIBRARY_FILENAMES".*|-- &|' \
                    -e 's|^hl\.env("LIBVA_DRIVER_NAME".*|-- &|' \
                    -e 's|^hl\.env("VDPAU_DRIVER".*|-- &|' \
                    -e 's|^hl\.env("AQ_DRM_DEVICES".*|-- &|' \
                    "$hypr_env"
            fi

            local hypr_mon="$HOME/.config/hypr/config/monitors.lua"
            if [ -f "$hypr_mon" ] && grep -Fq '"1920x1080@144"' "$hypr_mon"; then
                sed -i 's|"1920x1080@144"|"preferred"|g' "$hypr_mon"
            fi

            local hypr_conf_file="$HOME/.config/hypr/hyprland.conf"
            if [ -f "$hypr_conf_file" ] && grep -Fq 'eDP-1,1920x1080@144' "$hypr_conf_file"; then
                sed -i 's|eDP-1,1920x1080@144|eDP-1,preferred|g' "$hypr_conf_file"
            fi

            local serp_niri_dir="$HOME/.config/${SERPANTINUM_NIRI_CONFIG_NAME:-niri}"
            if [ -n "${NIRI_CONFIG:-}" ]; then
                serp_niri_dir="$(dirname "$NIRI_CONFIG")"
            elif [ -f "$HOME/.config/niri-2/config.d/50-startup.kdl" ] && grep -Fq 'hypr-shell-start' "$HOME/.config/niri-2/config.d/50-startup.kdl" 2>/dev/null; then
                serp_niri_dir="$HOME/.config/niri-2"
            fi

            local niri_kdl="$serp_niri_dir/config.kdl"
            if [ -f "$niri_kdl" ]; then
                sed -i \
                    -e 's|^\([[:space:]]*\)mode "1920x1080@144\.001"|\1// mode "1920x1080@144.001"|' \
                    -e 's|^\([[:space:]]*\)mode "1920x1080@60\.000"|\1// mode "1920x1080@60.000"|' \
                    "$niri_kdl"
            fi
        fi

        local serp_niri_dir="$HOME/.config/${SERPANTINUM_NIRI_CONFIG_NAME:-niri}"
        if [ -n "${NIRI_CONFIG:-}" ]; then
            serp_niri_dir="$(dirname "$NIRI_CONFIG")"
        elif [ -f "$HOME/.config/niri-2/config.d/50-startup.kdl" ] && grep -Fq 'hypr-shell-start' "$HOME/.config/niri-2/config.d/50-startup.kdl" 2>/dev/null; then
            serp_niri_dir="$HOME/.config/niri-2"
        fi

        local niri_binds="$serp_niri_dir/config.d/70-binds.kdl"
        if [ -f "$niri_binds" ] && grep -Fq '/home/kanekira/.config/quickshell/serpantinum/src/quickshell/Shell.qml' "$niri_binds"; then
            sed -i \
                -e 's|spawn "qs" "-p" "/home/kanekira/\.config/quickshell/serpantinum/src/quickshell/Shell\.qml" "ipc" "call" "altSwitcher" "next"|spawn "sh" "-c" "qs -p \\"$HOME/.config/quickshell/serpantinum/src/quickshell/Shell.qml\\" ipc call altSwitcher next"|g' \
                -e 's|spawn "qs" "-p" "/home/kanekira/\.config/quickshell/serpantinum/src/quickshell/Shell\.qml" "ipc" "call" "altSwitcher" "prev"|spawn "sh" "-c" "qs -p \\"$HOME/.config/quickshell/serpantinum/src/quickshell/Shell.qml\\" ipc call altSwitcher prev"|g' \
                "$niri_binds"
        fi
    }
    sanitize_compositor_blackscreen_configs

    local serp_niri_dir="$HOME/.config/${SERPANTINUM_NIRI_CONFIG_NAME:-niri}"
    if [ -n "${NIRI_CONFIG:-}" ]; then
        serp_niri_dir="$(dirname "$NIRI_CONFIG")"
    elif [ -f "$HOME/.config/niri-2/config.d/50-startup.kdl" ] && grep -Fq 'hypr-shell-start' "$HOME/.config/niri-2/config.d/50-startup.kdl" 2>/dev/null; then
        serp_niri_dir="$HOME/.config/niri-2"
    fi

    # Keep wallpaper placement and the mode switcher effect. Do not add native
    # blur to the shell's fullscreen overlay surface: Niri blurs the whole
    # output behind that surface, including areas outside the visible panel.
    local niri_rules="$serp_niri_dir/config.d/80-layer-rules.kdl"
    if [ -f "$niri_rules" ]; then
        # Remove the previous fullscreen-overlay blur rule if this is an upgrade.
        sed -i '/^\/\/ Native live glass for Serpantinum layer-shell surfaces\./,/^$/d' "$niri_rules"
        if ! grep -Fq '^caelestia-background$' "$niri_rules" 2>/dev/null; then
            cat >> "$niri_rules" <<'KDL_CAE'

// Real Caelestia wallpaper surface in Niri overview backdrop.
layer-rule {
    match namespace="^caelestia-background$"
    place-within-backdrop true
}
KDL_CAE
        fi
        if ! grep -Fq '^hypr-mode-switcher$' "$niri_rules" 2>/dev/null; then
            cat >> "$niri_rules" <<'KDL_MSW'

// Blur behind Win+Shift+W UI Mode Switcher overlay.
layer-rule {
    match namespace="^hypr-mode-switcher$"
    background-effect {
        blur true
        xray false
    }
}
KDL_MSW
        fi
        if ! grep -Fq 'qs-floating-overlay' "$niri_rules" 2>/dev/null; then
            sed -i '/^\/\/ Serpantinum macOS Native Blur:/,/^}/d' "$niri_rules"
            cat >> "$niri_rules" <<'KDL_MACOS'

// Serpantinum macOS Native Blur: per-region BackgroundEffect.blurRegion asks
// Niri to blur only the exact rounded cards/pills (never fullscreen overlays);
// xray false blurs real app windows and desktop widgets underneath too.
layer-rule {
    match namespace="^(qs-bar|qs-master|qs-dashboard|qs-clipboard|qs-dock|qs-applauncher|qs-popups|qs-floating-overlay|qs-overview|qs-altswitcher|qs-session|qs-osk|qs-closeconfirm|qs-lyrics-picker|qs-widget-.*|serpantinum-sidebar-left|serpantinum-settings-overlay|qs-settings-test-overlay|quickshell:overlay|airpods-popup|osd|desktopmenu|dockappmenu|sidemusic|traymenu)$"
    background-effect {
        xray false
    }
}
KDL_MACOS
        elif ! grep -Fq 'serpantinum-settings-overlay' "$niri_rules" 2>/dev/null; then
            # Upgrade: the Settings overlay surface (serpantinum-settings-overlay)
            # was missing from the regex, so its per-region blurRegion was
            # ignored by Niri and Settings rendered transparent/unreadable.
            sed -i 's#serpantinum-sidebar-left#serpantinum-sidebar-left|serpantinum-settings-overlay|qs-settings-test-overlay#' "$niri_rules"
        fi
        if ! grep -Eq '^[[:space:]]*blur[[:space:]]*\{' "$niri_rules" 2>/dev/null; then
            cat >> "$niri_rules" <<'KDL_BLUR_GLOBAL'

// Niri's blur behind surfaces that ask for it (macOS Native Blur / iRiS Blur).
blur {
    passes 4
    offset 5.0
}
KDL_BLUR_GLOBAL
        fi
    fi

    # Allow Serpantinum Settings FloatingWindow to receive per-region macOS blur
    # when macOS Blur is enabled (replacing old hardcoded `blur false` overrides).
    for wr in "$serp_niri_dir/config.d/30-window-rules.kdl" "$serp_niri_dir/config.d/95-serpantinum-live.kdl"; do
        if [ -f "$wr" ]; then
            python3 - "$wr" <<'PY_WR'
import re, sys, pathlib
p = pathlib.Path(sys.argv[1])
txt = p.read_text(encoding="utf-8", errors="ignore")
orig = txt
def repl_block(m):
    blk = m.group(0)
    if ("Serpantinum Settings" in blk or "org\\.quickshell" in blk or "org.quickshell" in blk):
        blk = re.sub(r'(\bbackground-effect\s*\{\s*)blur\s+false(\s*\})', r'\1xray false\2', blk)
    return blk
txt = re.sub(r'window-rule\s*\{(?:[^{}]|\{[^{}]*\})*\}', repl_block, txt, flags=re.S)
if txt != orig:
    p.write_text(txt, encoding="utf-8")
PY_WR
        fi
    done

    local hypr_conf="$HOME/.config/hypr/hyprland.conf"
    if [ -f "$hypr_conf" ] && ! grep -Fq 'hypr-mode-switcher' "$hypr_conf" 2>/dev/null; then
        cat >> "$hypr_conf" <<'HYPR_RULES'

# Kanekira 3-Mode Switcher & Caelestia blur layer rules
layerrule = blur, match:namespace ^(hypr-mode-switcher|caelestia-drawers)$
layerrule = ignorealpha 0.05, match:namespace ^(hypr-mode-switcher|caelestia-drawers)$
HYPR_RULES
    fi
    if [ -f "$hypr_conf" ] && ! grep -Fq 'qs-bar' "$hypr_conf" 2>/dev/null; then
        cat >> "$hypr_conf" <<'HYPR_QSBAR'

# Kanekira Serpantinum top/side bar native blur
layerrule = blur, match:namespace ^qs-bar$
layerrule = ignorealpha 0.05, match:namespace ^qs-bar$
HYPR_QSBAR
    fi

    if [ "$is_update" != "true" ]; then
        setup_default_fish_shell
    fi
}
