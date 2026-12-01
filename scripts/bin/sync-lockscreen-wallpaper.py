#!/usr/bin/env python3
import configparser
import json
import os
import re
import subprocess
import sys
from gi.repository import Gio, GLib

LOCK_FILE = os.path.expanduser("~/.config/kscreenlockerrc")
DESKTOP_FILE = os.path.expanduser("~/.config/plasma-org.kde.plasma.desktop-appletsrc")
CONFIG_DIR = os.path.expanduser("~/.config")
INIR_CONFIG = os.path.expanduser("~/.config/inir/config.json")
INIR_DIR = os.path.expanduser("~/.config/inir")
# Serpantinum (the currently running shell) keeps the wallpaper it is actually
# displaying here, one file per monitor: current_<monitor>.
SERP_DIR = os.path.expanduser("~/.cache/serpantinum/wallpaper")
SDDM_BG = "/usr/share/sddm/themes/ii-pixel/assets/background.png"
STILLS_DIR = os.path.expanduser("~/Pictures/Wallpapers/video-stills")
VIDEO_EXTS = [".mp4", ".webm", ".mkv", ".avi", ".mov"]

sync_timeout_id = None

def ensure_still_for_video(video_url):
    """Ensure a high-res PNG still exists for fast lockscreen poster display."""
    if not video_url:
        return
    path = video_url.replace("file://", "")
    if not os.path.exists(path):
        return
    os.makedirs(STILLS_DIR, exist_ok=True)
    base = os.path.splitext(os.path.basename(path))[0]
    out = os.path.join(STILLS_DIR, f"{base}.png")
    if not os.path.exists(out) or os.path.getsize(out) == 0:
        try:
            subprocess.run(
                ["ffmpeg", "-y", "-ss", "00:00:02", "-i", path, "-vframes", "1", "-q:v", "2", out],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=5
            )
        except Exception:
            pass

def update_awww_cache(image_path):
    """Keep awww daemon and on-disk cache in sync so login screen and startup match desktop wallpaper."""
    if not image_path or not os.path.exists(image_path):
        return
    # 1. Update running awww daemon, but only when one is actually alive.
    #    A bare `awww img` call with no daemon just hangs until the timeout.
    try:
        probe = subprocess.run(
            ["awww", "query"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=1
        )
        daemon_alive = probe.returncode == 0
    except Exception:
        daemon_alive = False
    if daemon_alive:
        try:
            subprocess.run(
                ["awww", "img", "--transition-type", "none", image_path],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=2
            )
        except Exception:
            pass
    # 2. Update cached state on disk so awww-daemon loads this exact wallpaper on startup
    awww_cache_base = os.path.expanduser("~/.cache/awww")
    if os.path.exists(awww_cache_base):
        for root_dir, _, files in os.walk(awww_cache_base):
            for fname in files:
                fpath = os.path.join(root_dir, fname)
                try:
                    with open(fpath, "wb") as f:
                        f.write(b"\x00crop:center\x00Lanczos3\x00" + image_path.encode("utf-8"))
                except Exception:
                    pass

def get_wallpaper_from_dbus():
    """Query live in-memory wallpaper properties directly from PlasmaShell via DBus."""
    try:
        res = subprocess.run(
            ["qdbus6", "org.kde.plasmashell", "/PlasmaShell", "org.kde.PlasmaShell.wallpaper", "0"],
            capture_output=True,
            text=True,
            timeout=2
        )
        if res.returncode == 0 and res.stdout.strip():
            props = {}
            match_plugin = re.search(r"wallpaperPlugin:\s*(\S+)", res.stdout)
            if match_plugin:
                props["wallpaperPlugin"] = match_plugin.group(1).strip()
            
            match_img = re.search(r"(?:^|\n|\s)Image:\s*([^\n]+)", res.stdout)
            if match_img:
                props["Image"] = match_img.group(1).strip()

            for line in res.stdout.splitlines():
                if ": " in line:
                    parts = line.split(": ", 1)
                    k = parts[0].strip()
                    v = parts[1].strip()
                    if k not in props:
                        props[k] = v
            return props
    except Exception:
        pass
    return None

def get_wallpaper_from_file():
    """Fallback / disk reader: read wallpaper properties from desktop-appletsrc."""
    if not os.path.exists(DESKTOP_FILE):
        return {}
    try:
        cp = configparser.ConfigParser()
        cp.read(DESKTOP_FILE, encoding="utf-8")
        
        desktop_id = None
        for s in cp.sections():
            if s.startswith("Containments][") and "Wallpaper" not in s and "Applets" not in s and "General" not in s:
                sec = dict(cp[s])
                if sec.get("plugin") == "org.kde.plasma.folder" or sec.get("formfactor") == "0":
                    desktop_id = s.split("][")[1].rstrip("]")
                    break
        if not desktop_id:
            desktop_id = "43"
        
        main_sec = dict(cp[f"Containments][{desktop_id}"])
        plugin = main_sec.get("wallpaperplugin", "org.kde.image")
        props = {"wallpaperPlugin": plugin}
        
        plugin_sec_name = f"Containments][{desktop_id}][Wallpaper][{plugin}][General"
        if cp.has_section(plugin_sec_name):
            psec = dict(cp[plugin_sec_name])
            if "image" in psec:
                props["Image"] = psec["image"]
            if "previewimage" in psec:
                props["PreviewImage"] = psec["previewimage"]
            if "lastvideo" in psec:
                props["LastVideo"] = psec["lastvideo"]
            if "videourls" in psec:
                props["VideoUrls"] = psec["videourls"]
            if "fillmode" in psec:
                props["FillMode"] = psec["fillmode"]
        return props
    except Exception as e:
        print(f"Error parsing desktop file: {e}", file=sys.stderr)
        return {}

def get_wallpaper_from_inir():
    """Read wallpaper properties from iNiR configuration."""
    if not os.path.exists(INIR_CONFIG):
        return None
    try:
        with open(INIR_CONFIG, "r", encoding="utf-8") as f:
            cfg = json.load(f)
        bg = cfg.get("background", {})
        monitors = bg.get("wallpapersByMonitor", [])
        path = ""
        for m in monitors:
            if m and m.get("monitor") == "eDP-1" and m.get("path"):
                path = m.get("path")
                break
        if not path and monitors and monitors[0].get("path"):
            path = monitors[0].get("path")
        if not path:
            path = bg.get("wallpaperPath", "")
        if path:
            ext = os.path.splitext(path)[1].lower()
            is_vid = ext in [".mp4", ".webm", ".mkv", ".avi", ".mov"]
            return {
                "wallpaperPlugin": "luisbocanegra.smart.video.wallpaper.reborn" if is_vid else "org.kde.image",
                "LastVideo": path if is_vid else "",
                "VideoUrls": json.dumps([{"filename": path, "enabled": True}]) if is_vid else "[]",
                "Image": path,
                "path": path,
                "isVideo": is_vid
            }
    except Exception as e:
        print(f"Error reading inir config: {e}", file=sys.stderr)
    return None

def _wallpaper_props_from_path(path):
    """Build wallpaper properties for a single file path."""
    if not path:
        return None
    path = path.strip().replace("file://", "")
    if not path or not os.path.exists(path):
        return None
    ext = os.path.splitext(path)[1].lower()
    is_vid = ext in VIDEO_EXTS
    return {
        "wallpaperPlugin": "luisbocanegra.smart.video.wallpaper.reborn" if is_vid else "org.kde.image",
        "LastVideo": path if is_vid else "",
        "VideoUrls": json.dumps([{"filename": path, "enabled": True}]) if is_vid else "[]",
        "Image": path,
        "path": path,
        "isVideo": is_vid
    }


def get_wallpaper_from_serpantinum():
    """Read the wallpaper the running Serpantinum shell is actually showing.

    Serpantinum writes the path it applied to
    ~/.cache/serpantinum/wallpaper/current_<monitor>. That is the real source of
    truth while Serpantinum is the session shell; the iNiR config only changes
    when iNiR itself runs.
    """
    if not os.path.isdir(SERP_DIR):
        return None
    try:
        names = [
            n for n in os.listdir(SERP_DIR)
            if n.startswith("current_")
            and not n.endswith("_name")
            and "." not in n[len("current_"):]
        ]
    except Exception:
        return None
    # Prefer the laptop panel, then anything else that has a usable path.
    names.sort(key=lambda n: (0 if n == "current_eDP-1" else 1, n))
    for name in names:
        try:
            with open(os.path.join(SERP_DIR, name), "r", encoding="utf-8") as f:
                path = f.read().strip()
        except Exception:
            continue
        props = _wallpaper_props_from_path(path)
        if props:
            return props
    return None


def apply_wallpaper_to_login(props):
    """Copy the active wallpaper (or a video still) to the SDDM greeter and awww cache."""
    wp_path = props.get("path") or props.get("Image") or ""
    if not wp_path or not os.path.exists(wp_path):
        return
    target_image = wp_path
    if props.get("isVideo"):
        ensure_still_for_video(wp_path)
        base = os.path.splitext(os.path.basename(wp_path))[0]
        still = os.path.join(STILLS_DIR, f"{base}.png")
        if os.path.exists(still) and os.path.getsize(still) > 0:
            target_image = still
    bg_dir = os.path.dirname(SDDM_BG)
    if os.path.isdir(bg_dir):
        try:
            import shutil
            tmp = SDDM_BG + ".tmp"
            shutil.copyfile(target_image, tmp)
            os.replace(tmp, SDDM_BG)
        except Exception as e:
            print(f"[Sync] Could not update SDDM background: {e}", file=sys.stderr, flush=True)
    update_awww_cache(target_image)


def detect_running_shell():
    """Return which quickshell config is currently running: 'serpantinum', 'inir' or ''."""
    try:
        for pid in os.listdir("/proc"):
            if not pid.isdigit():
                continue
            try:
                with open(f"/proc/{pid}/cmdline", "rb") as f:
                    cmd = f.read().decode("utf-8", "ignore")
            except Exception:
                continue
            if "quickshell" not in cmd:
                continue
            if "serpantinum/src/quickshell" in cmd:
                return "serpantinum"
            if "quickshell/inir" in cmd:
                return "inir"
    except Exception:
        pass
    return ""


def sync():
    """Sync live desktop wallpaper to lock screen (supports video, image, and any static wallpaper)."""
    file_props = get_wallpaper_from_file()
    dbus_props = get_wallpaper_from_dbus() or {}
    inir_props = get_wallpaper_from_inir() or {}
    serp_props = get_wallpaper_from_serpantinum() or {}

    props = {}
    props.update(file_props)
    props.update(dbus_props)
    if inir_props:
        props.update(inir_props)

    # Whichever shell is actually running wins; the other one's saved state is stale.
    running = detect_running_shell()
    if running == "inir" and inir_props:
        primary = inir_props
    elif running == "serpantinum" and serp_props:
        primary = serp_props
    else:
        primary = serp_props or inir_props
    if primary:
        props.update(primary)
        # Update the greeter (SDDM) + awww cache from the active shell.
        apply_wallpaper_to_login(primary)

    if not props:
        return

    plugin = props.get("wallpaperPlugin", "")
    if not plugin:
        return

    if "video" in plugin:
        video_urls = props.get("VideoUrls", "[]")
        last_video = props.get("LastVideo", "")

        active_video = ""
        try:
            urls = json.loads(video_urls)
            enabled_urls = [v.get("filename") for v in urls if v.get("enabled") and v.get("filename")]
            if enabled_urls:
                active_video = enabled_urls[0]
            elif last_video:
                active_video = last_video
        except Exception:
            if last_video:
                active_video = last_video

        if not active_video:
            return

        ensure_still_for_video(active_video)
        single_video_config = json.dumps([{"filename": active_video, "enabled": True}])

        target_content = f"""[Daemon]
LockOnResume=true
Timeout=5

[Greeter]
WallpaperPlugin=luisbocanegra.smart.video.wallpaper.reborn

[Greeter][Wallpaper][luisbocanegra.smart.video.wallpaper.reborn][General]
BackgroundColor=#000000
DebugEnabled=false
LastVideo={active_video}
VideoUrls={single_video_config}
"""
    else:
        # Static image or any other wallpaper plugin (e.g. org.kde.image, org.kde.slideshow, org.kde.potd)
        image_path = props.get("Image", "")
        if not image_path and file_props:
            image_path = file_props.get("Image", "")
        
        fill_mode = props.get("FillMode", "2")
        
        target_content = f"""[Daemon]
LockOnResume=true
Timeout=5

[Greeter]
WallpaperPlugin={plugin}

[Greeter][Wallpaper][{plugin}][General]
FillMode={fill_mode}
Image={image_path}
PreviewImage={image_path}
"""

    current_content = ""
    if os.path.exists(LOCK_FILE):
        try:
            with open(LOCK_FILE, "r", encoding="utf-8", errors="ignore") as f:
                current_content = f.read()
        except Exception:
            pass

    if current_content.strip() != target_content.strip():
        try:
            tmp_file = LOCK_FILE + ".tmp"
            with open(tmp_file, "w", encoding="utf-8") as f:
                f.write(target_content)
            os.replace(tmp_file, LOCK_FILE)
            active_info = active_video if 'video' in plugin else image_path
            print(f"[Sync] Updated lock screen wallpaper to ({plugin}): {active_info}", flush=True)
        except Exception as e:
            print(f"[Sync] Error updating lock file: {e}", file=sys.stderr, flush=True)

def trigger_sync():
    global sync_timeout_id
    if sync_timeout_id is not None:
        GLib.source_remove(sync_timeout_id)
    sync_timeout_id = GLib.timeout_add(300, do_debounced_sync)

def do_debounced_sync():
    global sync_timeout_id
    sync_timeout_id = None
    sync()
    return False

def on_wallpaper_changed(*args):
    trigger_sync()

def on_prepare_for_sleep(conn, sender, path, iface, signal, params, user_data):
    sync()

def on_config_dir_changed(monitor, file, other_file, event_type, user_data):
    if file and file.get_basename() in ["plasma-org.kde.plasma.desktop-appletsrc", "config.json"]:
        trigger_sync()

def on_serp_changed(monitor, file, other_file, event_type, user_data):
    if file and file.get_basename().startswith("current_"):
        trigger_sync()

def main():
    sync()
    if "--once" in sys.argv:
        return

    # 1. Watch ~/.config directory
    try:
        config_dir_file = Gio.File.new_for_path(CONFIG_DIR)
        dir_monitor = config_dir_file.monitor_directory(Gio.FileMonitorFlags.NONE, None)
        dir_monitor.connect("changed", on_config_dir_changed, None)
    except Exception as e:
        print(f"Warning: Failed to monitor config directory: {e}", file=sys.stderr)

    # Watch ~/.config/inir directory
    try:
        if os.path.exists(INIR_DIR):
            inir_dir_file = Gio.File.new_for_path(INIR_DIR)
            inir_dir_monitor = inir_dir_file.monitor_directory(Gio.FileMonitorFlags.NONE, None)
            inir_dir_monitor.connect("changed", on_config_dir_changed, None)
    except Exception as e:
        print(f"Warning: Failed to monitor inir directory: {e}", file=sys.stderr)

    # Watch Serpantinum's wallpaper state so a newly applied wallpaper reaches
    # the greeter immediately instead of waiting for logout or the poll.
    try:
        if os.path.exists(SERP_DIR):
            serp_dir_file = Gio.File.new_for_path(SERP_DIR)
            serp_dir_monitor = serp_dir_file.monitor_directory(Gio.FileMonitorFlags.NONE, None)
            serp_dir_monitor.connect("changed", on_serp_changed, None)
    except Exception as e:
        print(f"Warning: Failed to monitor serpantinum wallpaper dir: {e}", file=sys.stderr)

    # 2. Subscribe to KDE Plasma wallpaperChanged signal on session bus
    try:
        session_bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        session_bus.signal_subscribe(
            "org.kde.plasmashell",
            "org.kde.PlasmaShell",
            "wallpaperChanged",
            "/PlasmaShell",
            None,
            Gio.DBusSignalFlags.NONE,
            on_wallpaper_changed,
            None
        )
    except Exception as e:
        print(f"Warning: Failed to subscribe to Plasma wallpaperChanged: {e}", file=sys.stderr)

    # 3. Subscribe to logind PrepareForSleep signal on system bus
    try:
        system_bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        system_bus.signal_subscribe(
            "org.freedesktop.login1",
            "org.freedesktop.login1.Manager",
            "PrepareForSleep",
            "/org/freedesktop/login1",
            None,
            Gio.DBusSignalFlags.NONE,
            on_prepare_for_sleep,
            None
        )
    except Exception as e:
        print(f"Warning: Failed to subscribe to PrepareForSleep: {e}", file=sys.stderr)

    # 4. Periodic polling fallback every 30 seconds
    def periodic_sync():
        sync()
        return True

    GLib.timeout_add_seconds(30, periodic_sync)

    loop = GLib.MainLoop()
    try:
        loop.run()
    except (KeyboardInterrupt, SystemExit):
        pass

if __name__ == "__main__":
    main()
