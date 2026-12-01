#!/usr/bin/env python3
"""Generate cached lightweight JPEG thumbnails for large static wallpapers."""

import hashlib
import json
import os
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".bmp"}
MIN_BYTES_FOR_THUMB = 250 * 1024  # 250 KB


def make_thumb(task):
    src_path, dst_path, tool = task
    if os.path.isfile(dst_path) and os.path.getsize(dst_path) > 0:
        return src_path, dst_path
    tmp_path = f"{dst_path}.tmp.{os.getpid()}"
    try:
        if tool == "magick":
            cmd = [
                "nice", "-n", "15",
                "magick", f"{src_path}[0]",
                "-auto-orient",
                "-thumbnail", "400x240^",
                "-gravity", "center",
                "-extent", "400x240",
                "-strip",
                "-quality", "82",
                tmp_path,
            ]
        else:
            cmd = [
                "nice", "-n", "15",
                "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
                "-i", src_path,
                "-vf", "scale=400:240:force_original_aspect_ratio=increase,crop=400:240",
                "-frames:v", "1",
                "-q:v", "4",
                tmp_path,
            ]
        res = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
        if res.returncode == 0 and os.path.isfile(tmp_path) and os.path.getsize(tmp_path) > 0:
            os.replace(tmp_path, dst_path)
            return src_path, dst_path
    except Exception:
        pass
    try:
        if os.path.exists(tmp_path):
            os.remove(tmp_path)
    except Exception:
        pass
    return src_path, ""


def main():
    if len(sys.argv) < 3:
        sys.exit(1)
    src_dir = os.path.abspath(sys.argv[1])
    cache_dir = os.path.abspath(sys.argv[2])
    thumbs_dir = os.path.join(cache_dir, "thumbs")
    map_file = os.path.join(cache_dir, "thumbs_map.json")

    if not os.path.isdir(src_dir):
        print("{}")
        return

    tool = "magick" if shutil.which("magick") else ("ffmpeg" if shutil.which("ffmpeg") else "")
    if not tool:
        print("{}")
        return

    os.makedirs(thumbs_dir, exist_ok=True)
    tasks = []
    mapping = {}

    try:
        entries = sorted(os.scandir(src_dir), key=lambda e: e.name)
    except Exception:
        print("{}")
        return

    for entry in entries:
        if not entry.is_file():
            continue
        ext = os.path.splitext(entry.name)[1].lower()
        if ext not in IMAGE_EXTS:
            continue
        try:
            st = entry.stat()
        except Exception:
            continue
        if st.st_size < MIN_BYTES_FOR_THUMB:
            continue
        key = hashlib.md5(f"{entry.path}:{st.st_mtime_ns}:{st.st_size}".encode("utf-8")).hexdigest()[:16]
        dst = os.path.join(thumbs_dir, f"{key}.jpg")
        if os.path.isfile(dst) and os.path.getsize(dst) > 0:
            mapping[entry.path] = "file://" + dst
        else:
            tasks.append((entry.path, dst, tool))

    if tasks:
        workers = min(4, max(1, (os.cpu_count() or 2) // 2))
        with ThreadPoolExecutor(max_workers=workers) as pool:
            for src_path, dst_path in pool.map(make_thumb, tasks):
                if dst_path:
                    mapping[src_path] = "file://" + dst_path

    tmp_map = f"{map_file}.tmp.{os.getpid()}"
    try:
        with open(tmp_map, "w", encoding="utf-8") as f:
            json.dump(mapping, f, ensure_ascii=False)
        os.replace(tmp_map, map_file)
    except Exception:
        pass

    print(json.dumps(mapping, ensure_ascii=False))


if __name__ == "__main__":
    main()
