if status is-interactive
    # No greeting
    set fish_greeting

    # Use starship prompt
    if command -v starship &>/dev/null
        starship init fish | source
    end

    # Apply terminal color sequences (Material You from wallpaper)
    if test -f ~/.local/state/quickshell/user/generated/terminal/sequences.txt
        cat ~/.local/state/quickshell/user/generated/terminal/sequences.txt
    end

    # Aliases
    alias clear "printf '\033[2J\033[3J\033[1;1H'" # fix: kitty doesn't clear scrollback properly
    alias celar "printf '\033[2J\033[3J\033[1;1H'"
    alias claer "printf '\033[2J\033[3J\033[1;1H'"
    if command -v eza &>/dev/null
        alias ls 'eza --icons=auto'
    end
    alias q 'inir run'

    # Serpantinum (Quickshell) — edit / reload shortcuts
    set -gx SERP_DIR ~/.config/quickshell/serpantinum
    alias shell-cd 'cd $SERP_DIR'
    alias shell-edit 'code $SERP_DIR'
    alias shell-nvim 'nvim $SERP_DIR/src/quickshell'
    alias shell-reload 'serpantinum reload'
    alias shell-restart 'ui-restart'
    alias shell-update 'kanekira-update'
    alias shell-log 'tail -f /tmp/serpantinum.log'
    alias shell-err "grep -iE 'error|warn' /tmp/serpantinum.log | tail -20"
    alias shell-status 'git -C $SERP_DIR status --short'
end

# opencode
fish_add_path $HOME/.opencode/bin
function opencode --wraps=opencode
    command opencode $argv
    set -l rc $status
    if test "$argv[1]" != "serve"
        pkill -f "opencode serve --service" 2>/dev/null
    end
    return $rc
end

# Global Gaming & GPU Optimizations
set -gx __GL_SHADER_DISK_CACHE 1
set -gx __GL_SHADER_DISK_CACHE_SKIP_CLEANUP 1
set -gx __GL_SHADER_DISK_CACHE_SIZE 10737418240
set -gx MESA_SHADER_CACHE_MAX_SIZE 10G
set -gx __GL_MaxFramesAllowed 1
set -gx PROTON_ENABLE_NVAPI 1
set -gx DXVK_ENABLE_NVAPI 1
set -gx DXVK_CONFIG_FILE $HOME/.config/dxvk.conf
set -gx MALLOC_TRIM_THRESHOLD_ 131072

fish_add_path $HOME/.spicetify

# QODER_DISPATCHER_PATH v1
fish_add_path -p -m $HOME/.qoder/entry
# END QODER_DISPATCHER_PATH v1
