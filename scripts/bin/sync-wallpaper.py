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
    if os.path.exists(out) and os.path.getsize(out) > 0:
        return out
    try:
        subprocess.run(
            ["ffmpeg", "-y", "-ss", "00:00:02", "-i", video,
             "-vframes", "1", "-q:v", "2", out],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=20,
        )
    except Exception:
        pass
    return out if os.path.exists(out) and os.path.getsize(out) > 0 else ""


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


def sddm_current_theme():
    theme = ""
    confs = sorted(glob.glob("/etc/sddm.conf.d/*.conf")) + ["/etc/sddm.conf"]
    for conf in confs:
        for line in read_text(conf).splitlines():
            m = re.match(r"\s*Current\s*=\s*(\S+)", line)
            if m:
                theme = m.group(1).strip()
    return theme or "ii-pixel"


def sddm_bg_path():
    theme = sddm_current_theme()
    tdir = f"/usr/share/sddm/themes/{theme}"
    bg = ""
    for line in read_text(os.path.join(tdir, "theme.conf")).splitlines():
        m = re.match(r"\s*(?:defaultB|b)ackground\s*=\s*(\S+)", line)
        if m:
            bg = m.group(1).strip()
            break
    if bg:
        if os.path.isabs(bg):
            return bg
        return os.path.join(tdir, bg)
    return os.path.join(tdir, "assets/background.png")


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


def apply_to_sddm(wp, force=False):
    if not force and not sddm_sync_enabled():
        return False
    src = ensure_still(wp) if is_video(wp) else wp
    if not src or not os.path.exists(src):
        src = wp
    if not src or not os.path.exists(src):
        return False
    dst = sddm_bg_path()
    # Skip identical content (avoid rewriting the greeter file every poll).
    try:
        if os.path.exists(dst) and os.path.getsize(dst) == os.path.getsize(src):
            h = lambda p: hashlib.md5(open(p, "rb").read()).hexdigest()  # noqa: E731
            if h(dst) == h(src):
                return True
    except Exception:
        pass
    ok = copy_file_fallback(src, dst)
    if ok:
        update_awww_cache(src)
    else:
        log(f"WARN could not write SDDM background {dst}")
    return ok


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


def sddm_info():
    themes = set()
    sysdir = "/usr/share/sddm/themes"
    if os.path.isdir(sysdir):
        themes.update(d for d in os.listdir(sysdir) if os.path.isdir(os.path.join(sysdir, d)))
    themes.update(vendored_themes())
    wp = resolve()
    bg = sddm_bg_path()
    src = (ensure_still(wp) if wp and is_video(wp) else wp) or ""
    matches = bool(src and os.path.exists(bg) and md5_of(src) == md5_of(bg) and md5_of(bg))
    return {
        "themes": sorted(themes),
        "currentTheme": sddm_current_theme(),
        "sddmBackground": bg,
        "desktopWallpaper": wp,
        "sddmMatches": matches,
        "syncEnabled": sddm_sync_enabled(),
    }


def main():
    args = sys.argv[1:]
    if "--sddm-info" in args:
        print(json.dumps(sddm_info()))
        return 0
    if "--apply-sddm" in args:
        wp = resolve()
        if wp:
            apply_to_sddm(wp, force=True)
            log(f"SDDM forced apply {wp}")
        return 0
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
