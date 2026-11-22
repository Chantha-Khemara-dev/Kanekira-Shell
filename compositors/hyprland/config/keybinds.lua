local mainMod = _G.mainMod or "SUPER"
local terminal = _G.terminal or "kitty"

-- Mouse gestures & window move/resize
-- 3-finger swipe: native workspace gesture with smooth finger-following animation
hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
-- 2-finger swipe: also switches workspace, but slower (throttled)
hl.gesture({ fingers = 2, direction = "left",  action = function() hl.exec_cmd("env WS_THROTTLE_MS=250 scroll-ws down") end })
hl.gesture({ fingers = 2, direction = "right", action = function() hl.exec_cmd("env WS_THROTTLE_MS=250 scroll-ws up") end })
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Keyboard Layout Toggle (US <-> KH)
hl.bind("ALT + Shift_L", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"))
hl.bind("SHIFT + Alt_L", hl.dsp.exec_cmd("hyprctl switchxkblayout all next"))

-- Serpantinum Shell Overlays & Actions (Matching Niri config)
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("serpantinum msg toggle launcher"))
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("serpantinum msg toggle system"))
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("serpantinum msg toggle music"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("serpantinum msg toggle clipboard"))
hl.bind(mainMod .. " + comma", hl.dsp.exec_cmd("serpantinum settings"))
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd("serpantinum settings"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd("serpantinum screenshot"))
hl.bind("CTRL + SHIFT + S", hl.dsp.exec_cmd("serpantinum screenshot"))
hl.bind("Print", hl.dsp.exec_cmd("serpantinum screenshot"), { locked = true })
hl.bind("SUPER + Print", hl.dsp.exec_cmd("serpantinum screenshot --full"), { locked = true })
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd("serpantinum msg toggle wallpaper"))
hl.bind(mainMod .. " + CTRL + P", hl.dsp.exec_cmd("hyprpicker -a"))
hl.bind(mainMod .. " + ALT + L", hl.dsp.exec_cmd("serpantinum lock"), { locked = true })
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.exec_cmd("serpantinum exit"))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("serpantinum reload"))

-- Apps & Extra Tools (Matching Niri)
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("Telegram"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("nautilus"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("xdg-open https://"))
hl.bind(mainMod .. " + SHIFT + G", hl.dsp.exec_cmd("heroic"))
hl.bind(mainMod .. " + ALT + C", hl.dsp.exec_cmd("kcalc"))
hl.bind("CTRL + SHIFT + Escape", hl.dsp.exec_cmd("missioncenter"))
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd("/home/kanekira/.local/bin/display-switcher"))
hl.bind(mainMod .. " + ALT + S", hl.dsp.exec_cmd("/home/kanekira/.local/bin/sleep-timer"))
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd("/home/kanekira/.local/bin/antigravity-app --siri"))
hl.bind(mainMod .. " + ALT + A", hl.dsp.exec_cmd("/home/kanekira/.local/bin/antigravity-app --siri"))
hl.bind(mainMod .. " + Z", hl.dsp.exec_cmd("sh -c 'grim -t ppm - | wayland-boomer'"))
hl.bind(mainMod .. " + ALT + Z", hl.dsp.exec_cmd("kmag"))
hl.bind(mainMod .. " + SHIFT + F23", hl.dsp.exec_cmd("codium"))

-- Window Management
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = 0, action = "toggle" }))
hl.bind(mainMod .. " + D", hl.dsp.window.fullscreen({ mode = 1, action = "toggle" }))
hl.bind(mainMod .. " + A", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + SHIFT + SPACE", hl.dsp.window.float({ action = "toggle" }))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("hyprctl dispatch centerwindow"))

-- Window resizing
hl.bind(mainMod .. " + minus", hl.dsp.window.resize({ x = -80, y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + equal", hl.dsp.window.resize({ x = 80, y = 0, relative = true }), { repeating = true })
hl.bind(mainMod .. " + SHIFT + minus", hl.dsp.window.resize({ x = 0, y = -80, relative = true }), { repeating = true })
hl.bind(mainMod .. " + SHIFT + equal", hl.dsp.window.resize({ x = 0, y = 80, relative = true }), { repeating = true })

-- Focus (Arrows + Vim HJKL)
hl.bind(mainMod .. " + Left",  hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + Right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + Up",    hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + Down",  hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + H",     hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + L",     hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + K",     hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + J",     hl.dsp.focus({ direction = "down" }))

-- Move Windows (Arrows + Vim HJKL)
hl.bind(mainMod .. " + SHIFT + Left",  hl.dsp.window.move({ direction = "l" }))
hl.bind(mainMod .. " + SHIFT + Right", hl.dsp.window.move({ direction = "r" }))
hl.bind(mainMod .. " + SHIFT + Up",    hl.dsp.window.move({ direction = "u" }))
hl.bind(mainMod .. " + SHIFT + Down",  hl.dsp.window.move({ direction = "d" }))
hl.bind(mainMod .. " + SHIFT + H",     hl.dsp.window.move({ direction = "l" }))
hl.bind(mainMod .. " + SHIFT + L",     hl.dsp.window.move({ direction = "r" }))
hl.bind(mainMod .. " + SHIFT + K",     hl.dsp.window.move({ direction = "u" }))
hl.bind(mainMod .. " + SHIFT + J",     hl.dsp.window.move({ direction = "d" }))

-- Workspaces 1-9
for i = 1, 9 do
  local ws = tostring(i)
  hl.bind(mainMod .. " + " .. ws, hl.dsp.exec_cmd("serpantinum msg workspace " .. ws))
  hl.bind(mainMod .. " + CTRL + " .. ws, hl.dsp.exec_cmd("serpantinum msg workspace " .. ws .. " move"))
  hl.bind(mainMod .. " + SHIFT + " .. ws, hl.dsp.exec_cmd("serpantinum msg workspace " .. ws .. " move"))
end

-- Page Up / Page Down / Mouse Scroll
hl.bind(mainMod .. " + Page_Down", hl.dsp.exec_cmd("bash ~/.config/quickshell/serpantinum/src/scripts/qs_manager.sh workspace-scroll next"))
hl.bind(mainMod .. " + Page_Up",   hl.dsp.exec_cmd("bash ~/.config/quickshell/serpantinum/src/scripts/qs_manager.sh workspace-scroll prev"))
hl.bind(mainMod .. " + CTRL + Page_Down", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + CTRL + Page_Up",   hl.dsp.window.move({ workspace = "e-1" }))
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mainMod .. " + CTRL + mouse_down", hl.dsp.window.move({ workspace = "e+1" }))
hl.bind(mainMod .. " + CTRL + mouse_up",   hl.dsp.window.move({ workspace = "e-1" }))

-- Hardware & Niri Media/Volume/Brightness Keys
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("serpantinum brightness lower"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("serpantinum brightness raise"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("serpantinum volume lower"), { locked = true, repeating = true })
hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("serpantinum volume raise"), { locked = true, repeating = true })
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd("serpantinum volume mute-toggle"), { locked = true })
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd("serpantinum volume mic-toggle"), { locked = true })

-- Alt Media/Volume/Brightness Keys (Niri style)
hl.bind(mainMod .. " + ALT + Up",    hl.dsp.exec_cmd("serpantinum volume raise"), { repeating = true })
hl.bind(mainMod .. " + ALT + Down",  hl.dsp.exec_cmd("serpantinum volume lower"), { repeating = true })
hl.bind(mainMod .. " + ALT + M",     hl.dsp.exec_cmd("serpantinum volume mic-toggle"), { locked = true })
hl.bind(mainMod .. " + ALT + Right", hl.dsp.exec_cmd("serpantinum brightness raise"), { repeating = true })
hl.bind(mainMod .. " + ALT + Left",  hl.dsp.exec_cmd("serpantinum brightness lower"), { repeating = true })
hl.bind(mainMod .. " + ALT + SPACE", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })

-- Playerctl Hardware keys
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"), { locked = true })
