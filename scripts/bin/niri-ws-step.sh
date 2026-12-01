#!/usr/bin/env bash
# Clamp Niri workspace-down scrolling/moving to max workspace 9.
ACTION="${1:-down}"
MAX_WS=9

if command -v jq >/dev/null 2>&1; then
    CUR_IDX="$(niri msg -j workspaces 2>/dev/null | jq -r '.[] | select(.is_focused == true) | .idx' | head -n 1)"
else
    CUR_IDX="$(niri msg -j workspaces 2>/dev/null | python3 -c 'import sys,json; ws=json.load(sys.stdin); print(next((w["idx"] for w in ws if w.get("is_focused")), 1))' 2>/dev/null)"
fi

CUR_IDX="${CUR_IDX:-1}"
if (( CUR_IDX >= MAX_WS )); then
    exit 0
fi

if [[ "$ACTION" == "move-down" ]]; then
    exec niri msg action move-column-to-workspace-down
else
    exec niri msg action focus-workspace-down
fi
