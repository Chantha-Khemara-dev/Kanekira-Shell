#!/usr/bin/env python3
"""Niri-style dynamic workspace compactor for Hyprland.

Whenever a window closes or moves and leaves an empty workspace gap (e.g. 1, 2, 3, 5),
automatically shifts higher occupied workspaces down (5 -> 4) so workspaces stay
contiguous 1..N with at most 1 trailing empty workspace, just like Niri.
"""
import json
import os
import socket
import subprocess
import sys
import time


def hyprctl_json(cmd):
    try:
        out = subprocess.check_output(["hyprctl", cmd, "-j"], text=True, stderr=subprocess.DEVNULL, timeout=2)
        return json.loads(out)
    except Exception:
        return None


def compact_workspaces():
    workspaces = hyprctl_json("workspaces")
    clients = hyprctl_json("clients")
    active = hyprctl_json("activeworkspace")
    if not isinstance(workspaces, list) or not isinstance(clients, list):
        return

    active_id = active.get("id", 1) if isinstance(active, dict) else 1

    # Collect occupied regular workspaces (1..9), sorted ascending
    occupied = sorted({
        int(c["workspace"]["id"])
        for c in clients
        if isinstance(c.get("workspace"), dict)
        and isinstance(c["workspace"].get("id"), int)
        and 1 <= c["workspace"]["id"] <= 9
    })

    if not occupied:
        return

    # Build mapping old_id -> new_id (1, 2, 3, ...)
    mapping = {}
    for idx, old_id in enumerate(occupied, start=1):
        if old_id != idx:
            mapping[old_id] = idx

    if not mapping:
        return

    # Move windows in ascending order of old_id so target workspaces are already free
    cmds = []
    for old_id in sorted(mapping.keys()):
        new_id = mapping[old_id]
        for c in clients:
            ws = c.get("workspace")
            if isinstance(ws, dict) and ws.get("id") == old_id:
                addr = c.get("address")
                if addr:
                    cmds.append(f'hl.dsp.window.move({{ workspace = {new_id}, silent = true, window = "address:{addr}" }})')

    if not cmds:
        return

    # Determine where focus should remain after shifting:
    # - If the user was on a shifted workspace, follow it to its new index.
    # - If the user was past the new trailing empty workspace, clamp to len(occupied) + 1.
    # - Otherwise (e.g. closed the last app on workspace 4 while 5..N shifted down),
    #   keep focus right on workspace 4 (don't let hl.dsp.window.move pull focus to the last ws!).
    if active_id in mapping:
        final_focus = mapping[active_id]
    elif active_id > len(occupied) + 1 and active_id <= 9:
        final_focus = len(occupied) + 1
    else:
        final_focus = active_id

    cmds.append(f"hl.dsp.focus({{ workspace = {final_focus} }})")

    for cmd in cmds:
        try:
            subprocess.run(
                ["hyprctl", "dispatch", cmd],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=2,
            )
        except Exception:
            pass


def main():
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    xdg = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    if not sig:
        hypr_dir = os.path.join(xdg, "hypr")
        if os.path.isdir(hypr_dir):
            entries = sorted(
                (os.path.join(hypr_dir, e) for e in os.listdir(hypr_dir)),
                key=os.path.getmtime,
                reverse=True,
            )
            if entries:
                sig = os.path.basename(entries[0])
                os.environ["HYPRLAND_INSTANCE_SIGNATURE"] = sig

    if not sig:
        sys.exit(1)

    sock_path = os.path.join(xdg, "hypr", sig, ".socket2.sock")
    if not os.path.exists(sock_path):
        sys.exit(1)

    # Compact once at startup
    compact_workspaces()

    triggers = ("closewindow>>", "movewindow>>", "movewindowv2>>", "destroyworkspace>>")

    with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
        s.connect(sock_path)
        buf = ""
        last_run = 0.0
        while True:
            data = s.recv(4096)
            if not data:
                break
            buf += data.decode("utf-8", errors="ignore")
            should_compact = False
            while "\n" in buf:
                line, buf = buf.split("\n", 1)
                if line.startswith(triggers):
                    should_compact = True
            if should_compact:
                now = time.monotonic()
                if now - last_run >= 0.15:
                    time.sleep(0.12)
                    compact_workspaces()
                    last_run = time.monotonic()


if __name__ == "__main__":
    main()
