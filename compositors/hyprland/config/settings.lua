hl.config({
  general = {
    border_size = 0,
    gaps_in = 4,
    gaps_out = 10,
    float_gaps = 10,
    resize_on_border = true,
    extend_border_grab_area = 30,
  },

  decoration = {
    rounding = 12,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    blur = {
      enabled = true,
      size = 8,
      passes = 2,
      new_optimizations = true,
    },
    shadow = {
      enabled = false,
    },
  },

  input = {
    kb_layout = "us,kh",
    -- Compositor-level layout switch: Alt+Shift keeps working on the
    -- lock screen, where normal Hyprland keybinds are disabled.
    kb_options = "grp:alt_shift_toggle",
    follow_mouse = 1,
    repeat_delay = 250,
    repeat_rate = 50,
    accel_profile = "flat",
    touchpad = {
      natural_scroll = true,
      disable_while_typing = false,
    },
  },

  -- Keep the mouse pointer where it was clicked. Without this, focusing a
  -- window from the dock (focuswindow / hl.dsp.focus) warps the cursor to the
  -- centre of the app, making the dock hard to click.
  cursor = {
    no_warps = true,
  },

  misc = {
    focus_on_activate = false,
    font_family = "JetBrains Mono",
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
  },
})

hl.curve("myBezier", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.05} } })

hl.animation({ leaf = "windows", enabled = true, speed = 5, bezier = "myBezier", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5, bezier = "myBezier", style = "popin 80%" })
hl.animation({ leaf = "layers", enabled = true, speed = 5, bezier = "myBezier", style = "fade" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 5, bezier = "myBezier", style = "fade" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 5, bezier = "myBezier", style = "fade" })
hl.animation({ leaf = "fade", enabled = true, speed = 5, bezier = "myBezier" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "myBezier", style = "slide" })
hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 5, bezier = "myBezier", style = "fade" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 5, bezier = "myBezier", style = "fade" })

-- ── Window Rules ──
hl.window_rule({
  name = "spotify-solid",
  match = { class = "spotify" },
  opacity = "1 1",
})

-- ── Layer Rules (3-Mode Switcher & Caelestia Drawers) ──
hl.layer_rule({
  name = "hypr-mode-switcher-blur",
  match = { namespace = "^(hypr-mode-switcher|caelestia-drawers)$" },
  blur = true,
  ignore_alpha = 0.05,
})
