#!/usr/bin/env python3
"""Fetch + parse wallpaper catalogue data for the Serpantinum Wallhaven tab.

The QML side used to download ~250 KB of HTML and parse it with regexes on the
UI thread. That both froze the pointer and could crash Qt's JS engine while it
allocated/garbage-collected the large strings. This helper does all fetching,
parsing and thumbnail caching off the UI thread and prints one small JSON array
which QML can parse instantly.

Usage (called from SidebarWallhavenTab.qml):
  wallhaven_fetch.py --provider all --page 1 --query "" --sort toplist \
      --nsfw 0 --cache-dir DIR --thumb-dir DIR --max-age 3600 --thumb-wait 6
"""

import argparse
import concurrent.futures as futures
import hashlib
import html
import json
import os
import random
import re
import subprocess
import sys
import time
import urllib.parse

UA = "Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0"
WATERCRAFT_HOST = "https://images.wallpaperscraft.com/image/single/"


def curl(url, timeout=8):
    """Fetch a URL as text. -4/--http1.1 is noticeably faster here."""
    if not url:
        return ""
    try:
        p = subprocess.run(
            ["curl", "-sSL", "-4", "--http1.1", "--compressed",
             "--max-time", str(timeout), "-A", UA, "--", url],
            capture_output=True, timeout=timeout + 4)
        return p.stdout.decode("utf-8", "replace")
    except Exception:
        return ""


def decode_attr(s):
    s = html.unescape(str(s or ""))
    return (s.replace("&quot;", '"').replace("&amp;", "&")
             .replace("&#39;", "'").replace("&lt;", "<").replace("&gt;", ">"))


def wcraft_order(sort):
    if sort == "hot":
        return "downloads"
    if sort == "date_added":
        return "date"
    return "ratings"


def wcraft_url(cat, page, query, sort, ignore_query=False):
    q = "" if ignore_query else (query or "").strip()
    order = wcraft_order(sort)
    pg = random.randint(1, 100) if sort == "random" else max(1, page or 1)
    if q:
        if q.lower() == "anime" and (not cat or cat in ("all", "anime")):
            return f"https://wallpaperscraft.com/catalog/anime/{order}/1920x1080/page{pg}"
        return ("https://wallpaperscraft.com/search/?order=" + order +
                f"&page={pg}&query={urllib.parse.quote(q)}&size=1920x1080")
    if not cat or cat == "all":
        return f"https://wallpaperscraft.com/all/{order}/1920x1080/page{pg}"
    return f"https://wallpaperscraft.com/catalog/{cat}/{order}/1920x1080/page{pg}"


def clean_booru_tags(query):
    s = (query or "").strip().lower()
    if not s:
        return []
    ignore = {"anime", "wallpaper", "wallpapers", "4k", "hd", "1080p",
              "background"}
    remap = {"girl": "1girl", "girls": "multiple_girls", "dark": "night",
             "nature": "landscape", "city": "cityscape"}
    words = [w for w in re.split(r"[\s,]+", s) if w and w not in ignore]
    if not words:
        return []
    if len(words) == 2 and len(words[1]) <= 3 and words[1].isdigit():
        return [words[0] + "-" + words[1]]
    if len(words) == 2 and words[0] not in remap and words[1] not in remap:
        return [words[0] + "_" + words[1]]
    return [remap.get(w, w) for w in words]


def booru_url(prov, page, limit, nsfw, query, sort):
    base = ("https://yande.re/post.json" if prov == "yandere"
            else "https://konachan.net/post.json")
    tags = clean_booru_tags(query)
    tags += ["width:1920..", "height:1080.."]
    if sort in ("toplist", "hot"):
        tags.append("order:score")
    elif sort == "random":
        tags.append("order:random")
    if prov == "konachan":
        tags.append("rating:safe")
    else:
        tags.append("rating:explicit" if nsfw else "rating:safe")
    pg = max(1, page or 1)
    return base + f"?limit={limit}&page={pg}&tags=" + urllib.parse.quote(" ".join(tags))


def web_search_url(query, page, sort):
    q = (query or "").strip()
    if not q:
        q = "4k desktop wallpaper"
    elif "wallpaper" not in q.lower():
        q += " 4k wallpaper"
    if sort == "date_added":
        q += " latest"
    pg = random.randint(1, 12) if sort == "random" else max(1, page or 1)
    first = (pg - 1) * 35 + 1
    return ("https://www.bing.com/images/async?q=" + urllib.parse.quote(q) +
            f"&first={first}&count=35&adlt=strict"
            "&qft=+filterui:imagesize-wallpaper+filterui:aspect-wide")


def motion_url(query, page, sort):
    q = (query or "").strip()
    if sort == "random":
        pg = random.randint(1, 30)
        if q and random.random() < 0.5:
            return "https://motionbgs.com" + (f"/{pg}/" if pg > 1 else "/")
        if q:
            alt = random.choice([q, "waifu", "anime", "girl", "cyberpunk", "genshin"])
            return "https://motionbgs.com/search?q=" + urllib.parse.quote(alt)
        return "https://motionbgs.com" + (f"/{pg}/" if pg > 1 else "/")
    pg = max(1, page or 1)
    if q:
        if pg == 1:
            return "https://motionbgs.com/search?q=" + urllib.parse.quote(q)
        # motionbgs /search ignores &page=, so rotate related queries then fall back to /<pg>/
        alts = ["waifu", "anime", "girl", "genshin", "cyberpunk"]
        if pg - 2 < len(alts) and q.lower() in ("anime girl", "ecchi"):
            return "https://motionbgs.com/search?q=" + urllib.parse.quote(alts[pg - 2])
        return f"https://motionbgs.com/{pg}/"
    return "https://motionbgs.com" + (f"/{pg}/" if pg > 1 else "/")


def parse_wcraft(prov, text):
    out, seen = [], set()
    for slug in re.findall(
            r"https://images\.wallpaperscraft\.com/image/single/"
            r"([a-zA-Z0-9_]+)_300x168\.jpg", text or ""):
        if slug in seen:
            continue
        seen.add(slug)
        out.append({
            "key": f"{prov}-{slug}",
            "id": slug,
            "source": prov,
            "thumb": WATERCRAFT_HOST + slug + "_1920x1080.jpg",
            "smallThumb": WATERCRAFT_HOST + slug + "_300x168.jpg",
            "path": WATERCRAFT_HOST + slug + "_3840x2160.jpg",
            "fallbackPath": WATERCRAFT_HOST + slug + "_1920x1080.jpg",
            "video": "",
            "videoFallback": "",
            "videoPreview": "",
            "url": "https://wallpaperscraft.com/wallpaper/" + slug,
            "res": "1920x1080",
            "sizeKb": 0,
        })
    return out


WATERMARK_HOSTS = ("shutterstock.", "istockphoto.", "gettyimages.", "alamy.",
                   "123rf.", "dreamstime.", "depositphotos.", "vecteezy.",
                   "freepik.")


def parse_web(prov, text):
    out, seen = [], set()
    rex = re.compile(r'm="(\{[^"]+\})"[^>]*href="([^"]*)"')
    for m in rex.finditer(text or ""):
        try:
            meta = json.loads(decode_attr(m.group(1)))
            href = decode_attr(m.group(2))
            murl = str(meta.get("murl") or "")
            turl = str(meta.get("turl") or "")
            purl = str(meta.get("purl") or murl)
            cid = re.sub(r"[^a-zA-Z0-9_-]", "",
                         str(meta.get("cid") or meta.get("md5") or len(out)))
            if not murl or any(h in murl.lower() or h in purl.lower()
                               for h in WATERMARK_HOSTS):
                continue
            if cid in seen:
                continue
            wm = re.search(r"expw=(\d+)", href)
            hm = re.search(r"exph=(\d+)", href)
            w = int(wm.group(1)) if wm else 0
            h = int(hm.group(1)) if hm else 0
            if w < 1920 or h < 1080 or w < h:
                continue
            seen.add(cid)
            crisp = turl + "&w=640&h=360&c=7&rs=1&qlt=92" if turl else murl
            hd = turl + "&w=1920&h=1080&qlt=100" if turl else murl
            out.append({
                "key": "web-" + cid,
                "id": cid,
                "source": "web",
                "thumb": murl,
                "smallThumb": crisp,
                "path": murl,
                "fallbackPath": hd,
                "video": "",
                "videoFallback": "",
                "videoPreview": "",
                "url": purl or murl,
                "res": f"{w}x{h}",
                "sizeKb": 0,
            })
        except Exception:
            continue
    return out


def parse_booru(prov, text):
    text = (text or "").strip()
    if not text or "<html" in text or "<!DOCTYPE" in text:
        return []
    try:
        obj = json.loads(text)
    except Exception:
        return []
    if not isinstance(obj, list):
        return []
    host = "https://yande.re" if prov == "yandere" else "https://konachan.net"
    out = []
    for w in obj:
        if not isinstance(w, dict) or not (w.get("file_url") or w.get("jpeg_url")):
            continue
        try:
            width, height = int(w.get("width") or 0), int(w.get("height") or 0)
        except Exception:
            continue
        if width < 1920 or height < 1080 or width < height:
            continue
        full = w.get("file_url") or w.get("jpeg_url") or w.get("sample_url") or ""
        sample = w.get("sample_url") or w.get("jpeg_url") or full
        grid = w.get("preview_url") or sample
        wid = str(w.get("id") or "")
        size = w.get("file_size") or 0
        out.append({
            "key": f"{prov}-{wid}",
            "id": wid,
            "source": prov,
            "thumb": sample,
            "smallThumb": grid,
            "path": full,
            "fallbackPath": sample,
            "video": "",
            "videoFallback": "",
            "videoPreview": "",
            "url": host + "/post/show/" + wid,
            "res": f"{width}x{height}",
            "sizeKb": round(size / 1024) if size else 0,
        })
    return out


def parse_motion(prov, text):
    out, seen = [], set()
    rex = re.compile(r'<a\s+title="([^"]*)"\s+href="?([^" >]+)"?[^>]*>([\s\S]*?)</a>')
    for m in rex.finditer(text or ""):
        block = m.group(3) or ""
        im = (re.search(r'src="([^"]*/media/[^"]+\.(?:jpg|jpeg|webp))"', block, re.I)
              or re.search(r'src=(/i/c/[^ >]+\.(?:jpg|jpeg|webp))', block, re.I))
        if not im:
            continue
        img = decode_attr(im.group(1))
        if img.startswith("//"):
            img = "https:" + img
        elif img.startswith("/"):
            img = "https://motionbgs.com" + img
        idm = re.search(r"/media/(\d+)/", img)
        wid = idm.group(1) if idm else str(len(out) + 1)
        if wid in seen:
            continue
        seen.add(wid)
        page_url = decode_attr(m.group(2) or "")
        if page_url.startswith("/"):
            page_url = "https://motionbgs.com" + page_url
        full = re.sub(r"/i/c/\d+x\d+/", "/", img)
        full = re.sub(r"\.webp$", ".jpg", full, flags=re.I)
        thumb = re.sub(r"/i/c/\d+x\d+/", "/i/c/960x540/", img)
        thumb = re.sub(r"\.webp$", ".jpg", thumb, flags=re.I)
        preview = re.sub(r"\.(?:3840x2160|1920x1080)?\.?jpg$", ".960x540.mp4",
                         full, flags=re.I)
        out.append({
            "key": "motionbgs-" + wid,
            "id": wid,
            "source": "motionbgs",
            "thumb": full,
            "smallThumb": thumb,
            "path": full,
            "fallbackPath": thumb,
            "video": "https://motionbgs.com/dl/4k/" + wid,
            "videoFallback": "https://motionbgs.com/dl/hd/" + wid,
            "videoPreview": preview,
            "url": page_url or "https://motionbgs.com",
            "res": "3840x2160" if "3840x2160" in full else "1920x1080",
            "sizeKb": 0,
        })
    return out


def wallhaven_url(query, page, sort, nsfw, atleast="", cats="111"):
    sorting = "random" if sort == "random" else ("date_added" if sort == "date_added" else ("hot" if sort == "hot" else "toplist"))
    purity = "110" if nsfw else "100"
    params = {
        "categories": cats,
        "purity": purity,
        "sorting": sorting,
        "page": str(max(1, page or 1)),
    }
    if atleast:
        params["atleast"] = atleast
    if query:
        params["q"] = query
    return "https://wallhaven.cc/api/v1/search?" + urllib.parse.urlencode(params)


def parse_wallhaven(prov, text):
    out, seen = [], set()
    try:
        data = json.loads(text or "{}").get("data", [])
    except Exception:
        return out
    for item in data:
        wid = str(item.get("id") or "")
        path = str(item.get("path") or "")
        thumbs = item.get("thumbs") or {}
        thumb = str(thumbs.get("large") or thumbs.get("original") or path)
        small = str(thumbs.get("small") or thumb)
        if not wid or not path or wid in seen:
            continue
        seen.add(wid)
        out.append({
            "key": f"wh-{wid}",
            "id": wid,
            "source": "wallhaven",
            "thumb": thumb,
            "smallThumb": small,
            "path": path,
            "fallbackPath": thumb,
            "url": str(item.get("url") or path),
            "res": str(item.get("resolution") or "1920x1080"),
            "sizeKb": int((item.get("file_size") or 0) / 1024),
        })
    return out


PARSERS = {
    "wcraft": parse_wcraft,
    "dark": parse_wcraft,
    "nature": parse_wcraft,
    "anime": parse_wcraft,
    "fantasy": parse_wcraft,
    "space": parse_wcraft,
    "konachan": parse_booru,
    "yandere": parse_booru,
    "web": parse_web,
    "motionbgs": parse_motion,
    "wallhaven": parse_wallhaven,
}


def build_jobs(args):
    """Return [(parser, url, limit)] mirroring the old QML source mix."""
    prov, page, q, sort, nsfw = (args.provider, args.page,
                                 (args.query or "").strip(), args.sort,
                                 bool(args.nsfw))
    jobs = []
    if args.live or prov == "motionbgs":
        mq = q if q else ("anime girl" if nsfw else "")
        return [("motionbgs", motion_url(mq, page, sort), 0)]
    if prov in ("wh_4k", "wh_1080", "wallhaven"):
        atleast = "3840x2160" if prov == "wh_4k" else ("1920x1080" if prov == "wh_1080" else "1920x1080")
        cats = "010" if (nsfw and not q) else "111"
        jobs = [("wallhaven", wallhaven_url(q, page, sort, nsfw, atleast, cats), 0)]
        if nsfw:
            jobs.append(("yandere", booru_url("yandere", page, 16, True, q, sort), 12))
        return jobs
    if q:
        jobs = [
            ("wallhaven", wallhaven_url(q, page, sort, nsfw, "1920x1080"), 0),
            ("web", web_search_url(q, page, sort), 0),
            ("konachan", booru_url("konachan", page, 18, False, q, sort), 0),
            ("yandere", booru_url("yandere", page, 18, nsfw, q, sort), 0),
        ]
        return jobs
    if prov == "anime":
        pg1 = (page - 1) * 2 + 1
        jobs = [
            ("wallhaven", wallhaven_url("", page, sort, nsfw, "1920x1080", "010"), 14),
            ("anime", wcraft_url("anime", pg1, "", sort, True), 8),
            ("konachan", booru_url("konachan", page, 14, False, "", sort), 8),
        ]
        if nsfw:
            jobs.insert(0, ("yandere", booru_url("yandere", page, 18, True, "", sort), 14))
        return jobs
    if prov == "all":
        jobs = [
            ("wcraft", wcraft_url("all", page, "", sort), 8),
            ("dark", wcraft_url("dark", page, "", sort), 6),
            ("nature", wcraft_url("nature", page, "", sort), 6),
            ("anime", wcraft_url("anime", page, "", sort, True), 6),
            ("konachan", booru_url("konachan", page, 14, False, "", sort), 6),
        ]
        if nsfw:
            jobs.append(("yandere", booru_url("yandere", page, 10, True, "", sort), 6))
        return jobs
    if prov in ("konachan", "yandere"):
        jobs = [(prov, booru_url(prov, page, 24, nsfw, q, sort), 0)]
        if nsfw:
            jobs.append(("yandere", booru_url("yandere", page, 10, True, q, sort), 6))
        return jobs
    # wcraft categories / fantasy / space / dark / nature
    jobs = [(prov, wcraft_url(prov, page, q, sort), 0)]
    if nsfw:
        jobs.append(("yandere", booru_url("yandere", page, 10, True, q, sort), 6))
    return jobs


def fetch_and_parse(args):
    jobs = build_jobs(args)
    results = [None] * len(jobs)

    def run(i, job):
        parser, url, limit = job
        text = curl(url, args.timeout)
        try:
            items = PARSERS[parser](parser, text)
        except Exception:
            items = []
        if limit:
            items = items[:limit]
        results[i] = items

    workers = max(1, min(8, len(jobs)))
    with futures.ThreadPoolExecutor(max_workers=workers) as ex:
        list(ex.map(lambda ij: run(*ij), list(enumerate(jobs))))
    out, seen = [], set()
    for items in results:
        for it in items or []:
            if it["key"] in seen:
                continue
            seen.add(it["key"])
            out.append(it)
    return out


def thumb_file(thumb_dir, slug):
    return os.path.join(thumb_dir, slug + "_300x168.jpg")


def is_image(path):
    try:
        if os.path.getsize(path) < 512:
            return False
        with open(path, "rb") as f:
            head = f.read(3)
        return head[:2] == b"\xff\xd8" or head == b"\x89PN"
    except Exception:
        return False


def download_thumb(url, path, timeout):
    tmp = path + ".part"
    try:
        p = subprocess.run(
            ["curl", "-sSL", "-4", "--http1.1", "--max-time", str(timeout),
             "-A", UA, "-o", tmp, "--", url],
            capture_output=True, timeout=timeout + 4)
        if p.returncode == 0 and is_image(tmp):
            os.replace(tmp, path)
            return True
    except Exception:
        pass
    try:
        os.remove(tmp)
    except Exception:
        pass
    return False


def localise_thumbs(items, thumb_dir, wait_seconds, timeout):
    """Swap wcraft remote thumbnails for cached local files when available."""
    os.makedirs(thumb_dir, exist_ok=True)
    missing = {}
    for it in items:
        if it.get("source") not in ("wcraft", "dark", "nature", "anime",
                                    "fantasy", "space"):
            continue
        slug = it.get("id") or ""
        if not slug:
            continue
        path = thumb_file(thumb_dir, slug)
        if is_image(path):
            it["smallThumb"] = "file://" + path
        elif it["smallThumb"].startswith("http"):
            missing.setdefault(it["smallThumb"], path)

    if not missing:
        return

    done = set()
    if wait_seconds > 0:
        with futures.ThreadPoolExecutor(max_workers=24) as ex:
            futs = {ex.submit(download_thumb, url, path, timeout): (url, path)
                    for url, path in missing.items()}
            futures.wait(futs, timeout=wait_seconds)
            for f in futs:
                if f.done() and not f.cancelled() and f.exception() is None:
                    done.add(futs[f][0])

    for it in items:
        if it.get("source") in ("wcraft", "dark", "nature", "anime",
                                "fantasy", "space"):
            path = thumb_file(thumb_dir, it.get("id") or "")
            if is_image(path):
                it["smallThumb"] = "file://" + path

    remaining = [u for u in missing if u not in done]
    if remaining:
        # Keep filling the disk cache quietly after we answer the UI.
        try:
            subprocess.Popen(
                [sys.executable, os.path.abspath(__file__), "--download-thumbs",
                 thumb_dir, "--timeout", str(timeout), "--"] + remaining,
                stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL, start_new_session=True)
        except Exception:
            pass


def cache_path(cache_dir, args):
    key = "|".join([args.provider, str(args.page), (args.query or "").strip(),
                    args.sort, "1" if args.nsfw else "0",
                    "1" if args.live else "0"])
    digest = hashlib.sha1(key.encode("utf-8")).hexdigest()[:16]
    return os.path.join(cache_dir, "q-" + digest + ".json")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--provider", default="all")
    ap.add_argument("--page", type=int, default=1)
    ap.add_argument("--query", default="")
    ap.add_argument("--sort", default="toplist")
    ap.add_argument("--nsfw", type=int, default=0)
    ap.add_argument("--live", type=int, default=0)
    ap.add_argument("--cache-dir", default=os.path.expanduser(
        "~/.cache/serpantinum/wallhaven"))
    ap.add_argument("--thumb-dir", default="")
    ap.add_argument("--max-age", type=int, default=3600)
    ap.add_argument("--thumb-wait", type=float, default=6.0)
    ap.add_argument("--timeout", type=int, default=8)
    ap.add_argument("--download-thumbs", action="store_true")
    args, rest = ap.parse_known_args()

    thumb_dir = args.thumb_dir or os.path.join(args.cache_dir, "thumbs")
    os.makedirs(args.cache_dir, exist_ok=True)
    os.makedirs(thumb_dir, exist_ok=True)

    if args.download_thumbs:
        urls = [u for u in rest if u.startswith("http")]
        with futures.ThreadPoolExecutor(max_workers=16) as ex:
            list(ex.map(lambda u: download_thumb(
                u, os.path.join(thumb_dir, os.path.basename(u)), args.timeout),
                urls))
        return

    cpath = cache_path(args.cache_dir, args)
    items = None
    if args.sort != "random" and os.path.isfile(cpath):
        try:
            if time.time() - os.path.getmtime(cpath) < args.max_age:
                with open(cpath, "r", encoding="utf-8") as f:
                    items = json.load(f)
        except Exception:
            items = None

    if items is None:
        items = fetch_and_parse(args)
        localise_thumbs(items, thumb_dir, args.thumb_wait, args.timeout)
        try:
            tmp = cpath + ".tmp"
            with open(tmp, "w", encoding="utf-8") as f:
                json.dump(items, f, ensure_ascii=False)
            os.replace(tmp, cpath)
        except Exception:
            pass
    else:
        # Refresh local thumb paths (a background prefetch may have finished).
        localise_thumbs(items, thumb_dir, 0, args.timeout)

    sys.stdout.write(json.dumps(items, ensure_ascii=False))


if __name__ == "__main__":
    main()
