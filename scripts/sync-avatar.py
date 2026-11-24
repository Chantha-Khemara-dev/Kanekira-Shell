#!/usr/bin/env python3
"""Keep the SDDM/AccountsService avatar in sync with the profile picture.

The Settings UI stores the chosen picture in settings.json (general.avatarPath)
but SDDM reads /var/lib/AccountsService/icons/$USER. This helper detects a new
or changed profile picture and pushes it to AccountsService over D-Bus (no root
needed, polkit allows changing your own avatar).
"""

import hashlib
import json
import os
import subprocess
import sys
import time

HOME = os.environ.get("HOME") or os.path.expanduser("~")
SETTINGS = HOME + "/.config/serpantinum/settings.json"
SET_AVATAR = HOME + "/.config/quickshell/inir/scripts/accounts/set-avatar.sh"
STATE = HOME + "/.local/state/serpantinum/avatar-sync.txt"


def signature(path):
    st = os.stat(path)
    # mtime + size + a small content hash so a re-export at the same path is
    # still detected.
    h = hashlib.sha1()
    try:
        with open(path, "rb") as f:
            while True:
                chunk = f.read(1 << 20)
                if not chunk:
                    break
                h.update(chunk)
    except Exception:
        return ""
    return f"{path}|{st.st_mtime_ns}|{st.st_size}|{h.hexdigest()}"


def main():
    try:
        data = json.load(open(SETTINGS, encoding="utf-8"))
    except Exception:
        return
    path = str((data.get("general") or {}).get("avatarPath") or "").strip()
    if not path or not os.path.isfile(path) or not os.access(SET_AVATAR, os.X_OK):
        return

    sig = signature(path)
    if not sig:
        return
    try:
        old = open(STATE, encoding="utf-8").read().strip()
    except Exception:
        old = ""
    if old == sig:
        return

    # Small debounce: wait for the file to finish being written/copied.
    time.sleep(0.4)
    sig2 = signature(path)
    if sig2 != sig:
        sig = sig2
        if not sig:
            return

    p = subprocess.run([SET_AVATAR, path], capture_output=True, timeout=90)
    if p.returncode != 0:
        sys.stderr.write(p.stderr.decode("utf-8", "replace"))
        return

    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    tmp = STATE + ".tmp"
    with open(tmp, "w", encoding="utf-8") as f:
        f.write(sig)
    os.replace(tmp, STATE)


if __name__ == "__main__":
    main()
