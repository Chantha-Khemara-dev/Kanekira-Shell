CONFIG_DIR="$HOME/.config/serpantinum"
CONFIG_FILE="$CONFIG_DIR/settings.json"

init_serpantinum_config() {
    local project_root="$1"
    local wallpaper_dir="$2"
    local install_state="$3"
    local is_reinstall="$4"
    local template_json="$project_root/config/serpantinum/settings.json"
    local win11_template_json="$project_root/config/serpantinum/win11-config.json"
    local win11_config_file="$CONFIG_DIR/win11-config.json"
    local script_path="$project_root/src/scripts/location.sh"

    mkdir -p "$CONFIG_DIR"

    local sys_lang="en"
    command -v detect_system_language &>/dev/null && sys_lang="$(detect_system_language)"

    if [ -f "$template_json" ]; then
        if [ -f "$CONFIG_FILE" ] && [ -s "$CONFIG_FILE" ]; then
            local merged_json
            merged_json=$(jq -s --arg wp "$wallpaper_dir" --arg lang "$sys_lang" '
                (.[0] * .[1])
                * (if ($wp | length > 0) then {wallpaperDir: $wp} else {} end)
                * (if (.[1].general.language // null) == null then {general: {language: $lang}} else {} end)
            ' "$template_json" "$CONFIG_FILE" 2>/dev/null)
            if [ -n "$merged_json" ]; then
                echo "$merged_json" > "$CONFIG_FILE"
            fi
        else
            local initial_json
            initial_json=$(jq --arg wp "$wallpaper_dir" --arg lang "$sys_lang" '
                . * (if ($wp | length > 0) then {wallpaperDir: $wp} else {} end)
                  * {general: {language: $lang}}
            ' "$template_json" 2>/dev/null)
            if [ -n "$initial_json" ]; then
                echo "$initial_json" > "$CONFIG_FILE"
            else
                cp "$template_json" "$CONFIG_FILE"
            fi
        fi
    elif [ ! -f "$CONFIG_FILE" ]; then
        if [ -n "$wallpaper_dir" ]; then
            echo "{\"wallpaperDir\": \"$wallpaper_dir\"}" > "$CONFIG_FILE"
        else
            echo "{}" > "$CONFIG_FILE"
        fi
    fi

    if [ -f "$win11_template_json" ]; then
        if [ -f "$win11_config_file" ] && [ -s "$win11_config_file" ]; then
            local merged_win11
            merged_win11=$(jq -s '.[0] * .[1]' "$win11_template_json" "$win11_config_file" 2>/dev/null)
            if [ -n "$merged_win11" ]; then
                echo "$merged_win11" > "$win11_config_file"
            fi
        else
            cp "$win11_template_json" "$win11_config_file"
        fi
    fi

    # Set default notification sound if empty
    local default_sound="$HOME/.local/share/serpantinum/src/assets/sounds/notifications/Botanica.wav"
    if [ -f "$default_sound" ] && [ -f "$CONFIG_FILE" ]; then
        local updated_sound
        updated_sound=$(jq --arg sf "$default_sound" '
            if ((.notifications.soundFile // "") | length) == 0
            then .notifications = ((.notifications // {}) + {soundFile: $sf})
            else . end
        ' "$CONFIG_FILE" 2>/dev/null)
        [ -n "$updated_sound" ] && echo "$updated_sound" > "$CONFIG_FILE"
    fi

    # Pick an initial downloaded wallpaper for both Mode 1 and Mode 2 if none is set
    if [ -n "$wallpaper_dir" ] && [ -d "$wallpaper_dir" ]; then
        local first_wp
        first_wp=$(find "$wallpaper_dir" -maxdepth 1 -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) 2>/dev/null | sort | head -n 1)
        if [ -n "$first_wp" ]; then
            local wp_cache="$HOME/.cache/serpantinum/wallpaper"
            mkdir -p "$wp_cache"
            local wp_name
            wp_name="$(basename "$first_wp")"
            local seeded_outputs=("eDP-1")
            local st_file
            for st_file in /sys/class/drm/card*-*/status; do
                [ -r "$st_file" ] || continue
                if [ "$(<"$st_file")" = "connected" ]; then
                    local out_name="${st_file%/status}"
                    out_name="${out_name##*/}"
                    out_name="${out_name#card*-}"
                    [ -n "$out_name" ] && seeded_outputs+=("$out_name")
                fi
            done
            local out
            for out in "${seeded_outputs[@]}"; do
                if [ ! -s "$wp_cache/current_${out}" ]; then
                    printf '%s' "$first_wp" > "$wp_cache/current_${out}"
                    printf '%s' "$wp_name" > "$wp_cache/current_${out}_name"
                fi
            done
            if [ -f "$win11_config_file" ]; then
                local updated_win11_wp
                updated_win11_wp=$(jq --arg wp "$first_wp" '
                    if ((.background.wallpaperPath // "") | length) == 0 then
                        .background = ((.background // {}) + {wallpaperPath: $wp})
                        | .waffles = ((.waffles // {}) + {background: (((.waffles.background // {}) + {useMainWallpaper: true, wallpaperPath: $wp}))})
                    else . end
                ' "$win11_config_file" 2>/dev/null)
                [ -n "$updated_win11_wp" ] && echo "$updated_win11_wp" > "$win11_config_file"
            fi
        fi
    fi

    if [[ "$is_reinstall" == "true" || "$install_state" == "fresh" || "$install_state" == "legacy" ]]; then
        # Pre-generate Niri live overrides (macOS animation preset + floating Settings window-rule)
        local niri_helper=""
        if [ -f "$project_root/src/scripts/niri_settings.py" ]; then
            niri_helper="$project_root/src/scripts/niri_settings.py"
        elif [ -f "$HOME/.local/share/serpantinum/src/scripts/niri_settings.py" ]; then
            niri_helper="$HOME/.local/share/serpantinum/src/scripts/niri_settings.py"
        fi
        local serp_niri_cfg="$HOME/.config/${SERPANTINUM_NIRI_CONFIG_NAME:-niri}/config.kdl"
        if [ -n "${NIRI_CONFIG:-}" ]; then
            serp_niri_cfg="$NIRI_CONFIG"
        elif [ -f "$HOME/.config/niri-2/config.d/50-startup.kdl" ] && grep -Fq 'hypr-shell-start' "$HOME/.config/niri-2/config.d/50-startup.kdl" 2>/dev/null; then
            serp_niri_cfg="$HOME/.config/niri-2/config.kdl"
        fi
        if [ -n "$niri_helper" ] && [ -f "$serp_niri_cfg" ] && command -v python3 >/dev/null 2>&1; then
            NIRI_CONFIG="$serp_niri_cfg" python3 "$niri_helper" set '{"animEnabled":true,"winOpenStyle":"popin 90%","winCloseStyle":"popin 90%","winMoveStyle":"slide","wsStyle":"slidefade 20%","curveId":"quint","animSpeed":6}' >/dev/null 2>&1 || true
        fi

        if [ -f "$script_path" ]; then
            bash "$script_path" --refresh >/dev/null 2>&1 || true
        elif [ -f "$HOME/.local/share/serpantinum/src/scripts/location.sh" ]; then
            bash "$HOME/.local/share/serpantinum/src/scripts/location.sh" --refresh >/dev/null 2>&1 || true
        fi
    fi
}
