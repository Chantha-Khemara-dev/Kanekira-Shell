hl.env("XDG_CURRENT_DESKTOP", "Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")
hl.env("XDG_MENU_PREFIX", "plasma-")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_STYLE_OVERRIDE", "Darkly")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("XCURSOR_THEME", "capitaine-cursors-light")
hl.env("XCURSOR_SIZE", "16")
hl.env("HYPRCURSOR_THEME", "capitaine-cursors-light")
hl.env("HYPRCURSOR_SIZE", "16")
hl.env("QSG_ATLAS_WIDTH", "1024")
hl.env("QSG_ATLAS_HEIGHT", "1024")

local function file_exists(path)
  local f = io.open(path, "r")
  if f then
    f:close()
    return true
  end
  return false
end

-- Only apply Intel/Mesa/hybrid-DRM pins when the matching hardware nodes exist;
-- hardcoding them breaks other laptops with a black screen.
if file_exists("/dev/dri/intel-igpu") then
  hl.env("AQ_DRM_DEVICES", "/dev/dri/intel-igpu:/dev/dri/nvidia-dgpu")
  if file_exists("/usr/share/glvnd/egl_vendor.d/50_mesa.json") then
    hl.env("__EGL_VENDOR_LIBRARY_FILENAMES", "/usr/share/glvnd/egl_vendor.d/50_mesa.json")
  end
  hl.env("LIBVA_DRIVER_NAME", "iHD")
  hl.env("VDPAU_DRIVER", "va_gl")
end
