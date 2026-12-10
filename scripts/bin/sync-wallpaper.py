#!/usr/bin/env python3
"""One wallpaper everywhere, changed in realtime.

Serpantinum (all monitors), Caelestia, iNiR/iRiS, Win11 mode and the SDDM
greeter always show the same wallpaper. Whichever store changed most
recently wins; all other stores are rewritten to match:

  sources/targets:
    - Serpantinum  ~/.cache/serpantinum/wallpaper/current_<screen> (all screens)
    - Caelestia    ~/.local/state/caelestia/wallpaper/path.txt (+ current link)
    - iNiR/iRiS    ~/.config/illogical-impulse/config.json background.wallpaperPath
                   (+ every wallpapersByMonitor entry collapsed to the same path)
    - Win11        ~/.config/serpantinum/win11-config.json background.wallpaperPath
                   (+ waffles.background + wallpapersByMonitor collapsed)
    - SDDM         the active theme's background file (video still for videos)
    - awww cache   ~/.cache/awww (win11 awww provider startup state)

The SDDM copy can be turned off in Settings > SDDM ("Sync wallpaper with
desktop"); explicit --apply-sddm from that tab always copies once.

Usage:
  sync-wallpaper.py --watch          daemon (poll sources every 2s)
  sync-wallpaper.py --apply <path>   set this wallpaper everywhere now
  sync-wallpaper.py --resolve-apply  newest source wins, apply everywhere
  sync-wallpaper.py --apply-sddm     copy current wallpaper to SDDM only
  sync-wallpaper.py --sddm-info      JSON status for the Settings SDDM tab
"""
import getpass
import glob
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
SERP_DIR = os.path.join(HOME, ".cache/serpantinum/wallpaper")
CAE_WP = os.path.join(HOME, ".local/state/caelestia/wallpaper/path.txt")
CAE_LINK = os.path.join(HOME, ".local/state/caelestia/wallpaper/current")
INIR_CFG = os.path.join(HOME, ".config/illogical-impulse/config.json")
WIN11_CFG = os.path.join(HOME, ".config/serpantinum/win11-config.json")
SETTINGS = os.path.join(HOME, ".config/serpantinum/settings.json")
STILLS_DIR = os.path.join(HOME, "Pictures/Wallpapers/video-stills")
CANONICAL = os.path.join(HOME, ".local/state/serpantinum/wallpaper-canonical.txt")
LOG = "/tmp/sync-wallpaper.log"
VIDEO_EXTS = {".mp4", ".webm", ".mkv", ".avi", ".mov", ".m4v", ".gif"}


def log(msg):
    try:
        with open(LOG, "a", encoding="utf-8") as f:
            f.write(f"[{time.strftime('%H:%M:%S')}] {msg}\n")
    except Exception:
        pass


def clean(p):
    if not p:
        return ""
    return str(p).strip().replace("file://", "").strip()


def is_video(p):
    return os.path.splitext(p)[1].lower() in VIDEO_EXTS


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8", errors="ignore") as f:
            return f.read()
    except Exception:
        return ""


def write_text_atomic(path, content):
    d = os.path.dirname(path)
    if d:
        os.makedirs(d, exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(content)
    os.replace(tmp, path)


def read_json(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def dump_json(path, data):
    write_text_atomic(path, json.dumps(data, indent=2, ensure_ascii=False) + "\n")


def sddm_sync_enabled():
    d = read_json(SETTINGS)
    sddm = d.get("sddm")
    if isinstance(sddm, dict) and "syncWallpaper" in sddm:
        return bool(sddm["syncWallpaper"])
    if "sddmSyncWallpaper" in d:
        return bool(d["sddmSyncWallpaper"])
    return True


def serp_files():
    """Serpantinum per-monitor state files (current_<screen>, no suffixes)."""
    out = []
    try:
        for name in os.listdir(SERP_DIR):
            if not name.startswith("current_") or name.endswith("_name"):
                continue
            rest = name[len("current_"):]
            if "." in rest or "search_session" in rest:
                continue
            out.append(os.path.join(SERP_DIR, name))
    except Exception:
        pass
    return sorted(out)


def get_serp():
    files = serp_files()
    files.sort(key=lambda p: (0 if p.endswith("current_eDP-1") else 1, p))
    for p in files:
        v = clean(read_text(p))
        if v and os.path.exists(v):
            try:
                return v, os.path.getmtime(p)
            except Exception:
                return v, 0
    return "", 0


def get_cae():
    v = clean(read_text(CAE_WP))
    if v and os.path.exists(v):
        try:
            return v, os.path.getmtime(CAE_WP)
        except Exception:
            return v, 0
    return "", 0


def inir_wallpaper(d):
    if not isinstance(d, dict):
        return ""
    bg = d.get("background") or {}
    if not isinstance(bg, dict):
        return ""
    for m in bg.get("wallpapersByMonitor") or []:
        if isinstance(m, dict) and m.get("monitor") == "eDP-1" and m.get("path"):
            return clean(m["path"])
    monitors = bg.get("wallpapersByMonitor") or []
    if monitors and isinstance(monitors[0], dict) and monitors[0].get("path"):
        return clean(monitors[0]["path"])
    return clean(bg.get("wallpaperPath", ""))


def get_inir():
    if not os.path.exists(INIR_CFG):
        return "", 0
    v = inir_wallpaper(read_json(INIR_CFG))
    if v and os.path.exists(v):
        try:
            return v, os.path.getmtime(INIR_CFG)
        except Exception:
            return v, 0
    return "", 0


def win11_wallpaper(d):
    if not isinstance(d, dict):
        return ""
    bg = d.get("background") or {}
    v = clean(bg.get("wallpaperPath", "")) if isinstance(bg, dict) else ""
    if v:
        return v
    waf = ((d.get("waffles") or {}).get("background") or {})
    return clean(waf.get("wallpaperPath", "")) if isinstance(waf, dict) else ""


def get_win11():
    if not os.path.exists(WIN11_CFG):
        return "", 0
    v = win11_wallpaper(read_json(WIN11_CFG))
    if v and os.path.exists(v):
        try:
            return v, os.path.getmtime(WIN11_CFG)
        except Exception:
            return v, 0
    return "", 0


def sources():
    return {
        "serpantinum": get_serp(),
        "caelestia": get_cae(),
        "inir": get_inir(),
        "win11": get_win11(),
    }


def resolve():
    best_v, best_m = "", -1
    for _name, (v, m) in sources().items():
        if v and m > best_m:
            best_v, best_m = v, m
    if best_v:
        return best_v
    return clean(read_text(CANONICAL))


def ensure_still(video):
    if not video or not os.path.exists(video):
        return ""
    os.makedirs(STILLS_DIR, exist_ok=True)
    base = os.path.splitext(os.path.basename(video))[0]
    out = os.path.join(STILLS_DIR, base + ".png")
    try:
        fresh = os.path.exists(out) and os.path.getsize(out) > 0 \
            and os.path.getmtime(out) >= os.path.getmtime(video)
    except Exception:
        fresh = False
    if fresh:
        return out
    for args in (["-ss", "00:00:02"], []):  # seek first, else first frame (short clips/gifs)
        try:
            subprocess.run(
                ["ffmpeg", "-y", *args, "-i", video,
                 "-vframes", "1", "-q:v", "2", out],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20,
            )
        except Exception:
            pass
        if os.path.exists(out) and os.path.getsize(out) > 0:
            return out
    return ""


def update_awww_cache(image_path):
    if not image_path or not os.path.exists(image_path):
        return
    try:
        probe = subprocess.run(["awww", "query"], stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, timeout=1)
        alive = probe.returncode == 0
    except Exception:
        alive = False
    if alive:
        try:
            subprocess.run(["awww", "img", "--transition-type", "none", image_path],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2)
        except Exception:
            pass
    base = os.path.join(HOME, ".cache/awww")
    if os.path.isdir(base):
        for root, _dirs, files in os.walk(base):
            for fname in files:
                try:
                    with open(os.path.join(root, fname), "wb") as f:
                        f.write(b"\x00crop:center\x00Lanczos3\x00" + image_path.encode("utf-8"))
                except Exception:
                    pass


THEME_ROOTS = ["/usr/share/sddm/themes", "/usr/local/share/sddm/themes"]


def parse_ini(path):
    """Tiny INI reader: {section_lower: {key_lower: (key, value)}}."""
    sections = {}
    section = ""
    for line in read_text(path).splitlines():
        s = line.strip()
        if not s or s.startswith(("#", ";")):
            continue
        if s.startswith("[") and "]" in s:
            section = s[1:s.index("]")].strip().lower()
            sections.setdefault(section, {})
        elif "=" in s:
            k, v = s.split("=", 1)
            sections.setdefault(section, {})[k.strip().lower()] = (k.strip(), v.strip().strip("\"'"))
    return sections


def ini_get(sections, section, key):
    return sections.get(section.lower(), {}).get(key.lower(), ("", ""))[1]


def sddm_current_theme():
    theme = ""
    # /etc/sddm.conf first, then conf.d in lexical order (later wins).
    confs = ["/etc/sddm.conf"] + sorted(glob.glob("/etc/sddm.conf.d/*.conf"))
    for conf in confs:
        v = ini_get(parse_ini(conf), "Theme", "Current")
        if v:
            theme = v.strip()
    return theme


def theme_dir(name):
    if not name:
        return ""
    for root in THEME_ROOTS:
        d = os.path.join(root, name)
        if os.path.isdir(d):
            return d
    # Vendored fallback (before install): <repo>/config/sddm/themes/<name>
    here = os.path.dirname(os.path.abspath(__file__))
    repo = os.path.dirname(os.path.dirname(here))
    d = os.path.join(repo, "config/sddm/themes", name)
    return d if os.path.isdir(d) else ""


def valid_theme_dir(d):
    return os.path.isdir(d) and any(os.path.exists(os.path.join(d, f))
                                    for f in ("metadata.desktop", "theme.conf", "Main.qml"))


def list_sddm_themes():
    """Installed (system + local) plus repo-vendored theme names, deduped."""
    seen = {}
    for root in ["/usr/local/share/sddm/themes", "/usr/share/sddm/themes"]:
        if os.path.isdir(root):
            for name in sorted(os.listdir(root)):
                d = os.path.join(root, name)
                if valid_theme_dir(d) and name not in seen:
                    seen[name] = d
    for name in vendored_themes():
        d = theme_dir(name)
        if d and name not in seen:
            seen[name] = d
    return seen  # {name: dir}


BG_KEYS = ("background", "defaultbackground", "backgroundimage", "backgroundvideo",
           "videobackground", "video", "wallpapervideo")


def theme_conf_values(tdir):
    """Merged [General] values from theme.conf.user (wins) over theme.conf."""
    merged = {}
    for fname in ("theme.conf", "theme.conf.user"):
        for lk, (k, v) in parse_ini(os.path.join(tdir, fname)).get("general", {}).items():
            merged[lk] = v
    return merged


def theme_background(name):
    """Resolved absolute background path for a theme ('' if none configured)."""
    tdir = theme_dir(name)
    if not tdir:
        return ""
    vals = theme_conf_values(tdir)
    for key in ("background", "defaultbackground", "backgroundimage"):
        v = vals.get(key, "")
        if v:
            return v if os.path.isabs(v) else os.path.join(tdir, v)
    # No key: fall back to a conventional file if one ships with the theme.
    for cand in ("assets/background.png", "assets/background.jpg",
                 "background.png", "background.jpg", "background.jpeg"):
        p = os.path.join(tdir, cand)
        if os.path.exists(p):
            return p
    return ""


def theme_metadata(name):
    meta = parse_ini(os.path.join(theme_dir(name), "metadata.desktop"))
    plain = {}
    for kv in meta.values():
        for lk, (_k, v) in kv.items():
            if "[" not in lk:  # skip localized Name[xx] etc.
                plain.setdefault(lk, v)
    if not plain.get("name"):  # some themes only carry identity in theme.conf
        for kv in parse_ini(os.path.join(theme_dir(name), "theme.conf")).values():
            for lk, (_k, v) in kv.items():
                if "[" not in lk:
                    plain.setdefault(lk, v)
    return {k: plain.get(k, "") for k in
            ("name", "description", "author", "version", "type", "mainscript", "website")}


def theme_conf_summary(name):
    """Layout/color hints from [General] for the settings preview."""
    vals = theme_conf_values(theme_dir(name))
    keep = {}
    for lk, v in vals.items():
        if lk in BG_KEYS or "color" in lk or lk.startswith("iris") or lk in (
                "appearance", "blurred", "blur", "blurradius", "font", "fontfamily"):
            keep[lk] = v
    return keep


def sddm_bg_path(theme=None):
    return theme_background(theme or sddm_current_theme())


def copy_file_fallback(src, dst):
    d = os.path.dirname(dst)
    if d:
        os.makedirs(d, exist_ok=True)
    tmp = dst + ".tmp"
    try:
        shutil.copyfile(src, tmp)
        os.replace(tmp, dst)
        return True
    except Exception:
        pass
    # Root-owned theme installs: passwordless sudo only, never prompt.
    try:
        r = subprocess.run(["sudo", "-n", "cp", src, tmp],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
        if r.returncode == 0:
            r2 = subprocess.run(["sudo", "-n", "mv", tmp, dst],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
            return r2.returncode == 0
    except Exception:
        pass
    return False


def write_text_fallback(path, content):
    """Write directly, or via passwordless sudo -n (never prompts)."""
    try:
        write_text_atomic(path, content)
        return True
    except Exception:
        pass
    try:
        d = os.path.dirname(path)
        if d:
            os.makedirs(d, exist_ok=True)
        tmp = path + ".tmp"
        r = subprocess.run(["sudo", "-n", "tee", tmp], input=content.encode(),
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
        if r.returncode == 0:
            r2 = subprocess.run(["sudo", "-n", "mv", tmp, path],
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
            return r2.returncode == 0
    except Exception:
        pass
    return False


def ensure_readable(path):
    try:
        os.chmod(path, 0o644)
    except Exception:
        try:
            subprocess.run(["sudo", "-n", "chmod", "644", path],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
        except Exception:
            pass


def write_theme_conf_user(tdir, updates):
    """Set [General] keys in theme.conf.user, preserving existing entries."""
    path = os.path.join(tdir, "theme.conf.user")
    existing = parse_ini(path)
    general = {}
    for lk, (k, v) in existing.get("general", {}).items():
        general[k] = v
    for k, v in updates.items():
        general[k] = v
    lines = []
    written_general = False
    for sec, kv in existing.items():
        if sec == "general":
            written_general = True
            lines.append("[General]")
            lines += [f"{k}={v}" for k, v in general.items()]
        else:
            lines.append(f"[{sec}]")
            lines += [f"{k}={v}" for _lk, (k, v) in kv.items()]
    if not written_general:
        lines = ["[General]"] + [f"{k}={v}" for k, v in general.items()] + lines
    return write_text_fallback(path, "\n".join(lines) + "\n")


PIXEL_STYLES = ("classic", "cover", "frame", "lens")


def theme_supported_styles(name):
    """Login looks a theme itself offers (ii-pixel: classic + iris cover/frame/lens)."""
    tdir = theme_dir(name)
    if not tdir:
        return []
    if "appearance" in theme_conf_values(tdir):
        return list(PIXEL_STYLES)
    try:
        with open(os.path.join(tdir, "Main.qml"), errors="ignore") as f:
            main = f.read()
    except Exception:
        return []
    if "irisStyles" in main or "LoginLens" in main:
        return list(PIXEL_STYLES)
    return []


def set_sddm_style(theme, style):
    """Write appearance/irisLoginStyle to the theme's theme.conf.user (SDDM merges it over theme.conf)."""
    style = (style or "").strip().lower()
    if style not in PIXEL_STYLES:
        return False
    tdir = theme_dir(theme)
    if not tdir or style not in theme_supported_styles(theme):
        log(f"WARN SDDM style {style} not supported by theme {theme}")
        return False
    updates = {"appearance": "classic" if style == "classic" else "iris"}
    if style != "classic":
        updates["irisLoginStyle"] = style
    if not write_theme_conf_user(tdir, updates):
        log(f"WARN could not write SDDM style to {tdir}/theme.conf.user")
        return False
    ensure_readable(os.path.join(tdir, "theme.conf.user"))
    log(f"SDDM style theme={theme} style={style} ok=True")
    return True


def sddm_source(wp):
    """Media to hand SDDM: a still frame for video/gif, else the image itself."""
    if wp and is_video(wp):
        still = ensure_still(wp)
        if still:
            return still
    return wp


def apply_to_sddm(wp, force=False, theme=None):
    if not wp or not os.path.exists(wp):
        return False
    name = theme or sddm_current_theme()
    if not name:
        return False
    if not force and not sddm_sync_enabled():
        return False
    tdir = theme_dir(name)
    if not tdir:
        log(f"WARN SDDM theme dir missing for {name}")
        return False
    if not valid_theme_dir(tdir):
        log(f"WARN SDDM theme {name} has no metadata/theme.conf/Main.qml")
        return False

    src = sddm_source(wp)
    if not src or not os.path.exists(src):
        return False
    dst = theme_background(name) or os.path.join(tdir, "assets/background.png")
    # Keep the destination inside the theme dir when possible.
    try:
        inside = os.path.commonpath([os.path.abspath(dst), os.path.abspath(tdir)]) \
            == os.path.abspath(tdir)
    except Exception:
        inside = False
    if not inside:
        ext = os.path.splitext(src)[1].lower() or ".png"
        dst = os.path.join(tdir, "assets/background" + ext)

    # Skip identical content (avoid rewriting the greeter file every poll).
    if os.path.exists(dst) and os.path.getsize(dst) == os.path.getsize(src) \
            and md5_of(dst) == md5_of(src) and md5_of(src):
        ok = True
    else:
        ok = copy_file_fallback(src, dst)
    if not ok:
        log(f"WARN could not write SDDM background {dst}")
        return False
    ensure_readable(dst)

    updates = {}
    try:
        rel = os.path.relpath(dst, tdir)
    except Exception:
        rel = dst
    updates["background"] = rel
    # Themes with video keys get the real video; static-only themes keep the still.
    vals = theme_conf_values(tdir)
    video_keys = [k for k in ("backgroundvideo", "videobackground", "video", "wallpapervideo")
                  if k in vals]
    if is_video(wp) and video_keys:
        vdst = os.path.join(tdir, "assets/background" + os.path.splitext(wp)[1].lower())
        if copy_file_fallback(wp, vdst):
            ensure_readable(vdst)
            vrel = os.path.relpath(vdst, tdir)
            for k in video_keys:
                updates[k] = vrel
    if not write_theme_conf_user(tdir, updates):
        log(f"WARN could not write {tdir}/theme.conf.user")
        return False
    update_awww_cache(src)
    return True


def apply(wp, force_sddm=False):
    wp = clean(wp)
    if not wp or not os.path.exists(wp):
        return False
    changed = False

    # Serpantinum: every monitor the same single wallpaper.
    files = serp_files()
    if not files:
        files = [os.path.join(SERP_DIR, "current_eDP-1")]
    for p in files:
        if clean(read_text(p)) != wp:
            try:
                write_text_atomic(p, wp + "\n")
                write_text_atomic(p + "_name", os.path.basename(wp) + "\n")
                changed = True
            except Exception as e:
                log(f"WARN serp write {p}: {e}")

    # Caelestia
    try:
        if clean(read_text(CAE_WP)) != wp:
            write_text_atomic(CAE_WP, wp + "\n")
            changed = True
        if os.path.islink(CAE_LINK) or not os.path.exists(CAE_LINK):
            try:
                if os.path.islink(CAE_LINK):
                    os.unlink(CAE_LINK)
                os.symlink(wp, CAE_LINK)
            except Exception:
                pass
    except Exception as e:
        log(f"WARN caelestia write: {e}")

    # iNiR / iRiS (only when the separate install exists)
    if os.path.exists(INIR_CFG):
        try:
            d = read_json(INIR_CFG)
            bg = d.get("background")
            if isinstance(bg, dict):
                dirty = False
                if clean(bg.get("wallpaperPath", "")) != wp:
                    bg["wallpaperPath"] = wp
                    dirty = True
                mons = bg.get("wallpapersByMonitor")
                if isinstance(mons, list):
                    for m in mons:
                        if isinstance(m, dict) and clean(m.get("path", "")) != wp:
                            m["path"] = wp
                            dirty = True
                if dirty:
                    dump_json(INIR_CFG, d)
                    changed = True
        except Exception as e:
            log(f"WARN inir write: {e}")

    # Win11 mode config
    if os.path.exists(WIN11_CFG):
        try:
            d = read_json(WIN11_CFG)
            dirty = False
            bg = d.get("background")
            if isinstance(bg, dict):
                if clean(bg.get("wallpaperPath", "")) != wp:
                    bg["wallpaperPath"] = wp
                    dirty = True
                mons = bg.get("wallpapersByMonitor")
                if isinstance(mons, list):
                    for m in mons:
                        if isinstance(m, dict) and clean(m.get("path", "")) != wp:
                            m["path"] = wp
                            dirty = True
                bd = bg.get("backdrop")
                if isinstance(bd, dict) and clean(bd.get("wallpaperPath", "")) and clean(bd.get("wallpaperPath", "")) != wp:
                    bd["wallpaperPath"] = wp
                    dirty = True
            waf = (d.get("waffles") or {}).get("background")
            if isinstance(waf, dict) and clean(waf.get("wallpaperPath", "")) != wp:
                waf["wallpaperPath"] = wp
                dirty = True
            if dirty:
                dump_json(WIN11_CFG, d)
                changed = True
        except Exception as e:
            log(f"WARN win11 write: {e}")

    # Canonical record + SDDM + awww
    try:
        if clean(read_text(CANONICAL)) != wp:
            write_text_atomic(CANONICAL, wp + "\n")
    except Exception:
        pass
    apply_to_sddm(wp, force=force_sddm)
    log(f"APPLIED {wp}")
    return changed


def watch():
    canonical = resolve()
    if canonical:
        apply(canonical)
    log("watcher started")
    last = canonical
    while True:
        time.sleep(2)
        cand = resolve()
        if cand and cand != last:
            apply(cand)
            last = cand
        elif cand:
            last = cand


def md5_of(p):
    try:
        return hashlib.md5(open(p, "rb").read()).hexdigest()
    except Exception:
        return ""


def vendored_themes():
    here = os.path.dirname(os.path.abspath(__file__))
    repo = os.path.dirname(os.path.dirname(here))
    cand = os.path.join(repo, "config/sddm/themes")
    out = []
    if os.path.isdir(cand):
        out = [d for d in os.listdir(cand) if os.path.isdir(os.path.join(cand, d))]
    return out


def user_face():
    """Avatar the real greeter would show (AccountsService icon, then ~/.face)."""
    try:
        user = getpass.getuser()
    except Exception:
        user = os.environ.get("USER", "")
    cands = [
        f"/var/lib/AccountsService/icons/{user}" if user else "",
        os.path.join(HOME, ".face.icon"),
        os.path.join(HOME, ".face"),
    ]
    for c in cands:
        if c and os.path.isfile(c):
            return c
    return ""


def sddm_info():
    installed = list_sddm_themes()
    current = sddm_current_theme()
    wp = resolve()
    bg = theme_background(current) if current else ""
    src = sddm_source(wp) if wp else ""
    same_path = bool(wp and bg and os.path.realpath(wp) == os.path.realpath(bg))
    matches = bool(src and bg and os.path.exists(bg) and md5_of(bg)
                   and (same_path or md5_of(src) == md5_of(bg)))
    backgrounds = {}
    confs = {}
    metas = {}
    styles = {}
    for name in installed:
        backgrounds[name] = theme_background(name)
        confs[name] = theme_conf_summary(name)
        metas[name] = theme_metadata(name)
        styles[name] = theme_supported_styles(name)
    return {
        "themes": sorted(installed),
        "themeDirs": installed,
        "currentTheme": current,
        "sddmBackground": bg,
        "desktopWallpaper": wp,
        "desktopStill": src,
        "sddmMatches": matches,
        "userFace": user_face(),
        "syncEnabled": sddm_sync_enabled(),
        "themeBackgrounds": backgrounds,
        "themeConf": confs,
        "themeMeta": metas,
        "themeStyles": styles,
    }


def main():
    args = sys.argv[1:]
    if "--sddm-info" in args:
        print(json.dumps(sddm_info()))
        return 0
    if "--sddm-style" in args:
        i = args.index("--sddm-style")
        if i + 2 < len(args):
            return 0 if set_sddm_style(args[i + 1], args[i + 2]) else 1
        return 2
    if "--apply-sddm" in args:
        theme = None
        if "--theme" in args:
            i = args.index("--theme")
            if i + 1 < len(args):
                theme = args[i + 1]
        wp = resolve()
        ok = bool(wp and apply_to_sddm(wp, force=True, theme=theme))
        log(f"SDDM forced apply theme={theme or sddm_current_theme()} wp={wp} ok={ok}")
        return 0 if ok else 1
    if "--apply" in args:
        i = args.index("--apply")
        if i + 1 < len(args):
            return 0 if apply(args[i + 1]) else 1
        return 2
    if "--resolve-apply" in args or "--once" in args:
        wp = resolve()
        return 0 if (wp and apply(wp)) or wp else 1
    # default: watch
    watch()
    return 0


if __name__ == "__main__":
    sys.exit(main())
