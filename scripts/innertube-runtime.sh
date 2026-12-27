#!/usr/bin/env bash
# YouTube Music browsing runs in inir-accel; cookie extraction is the Rust ytmusic_auth binary,
# reached through the ytmusic_auth.py exec shim (inir-accel spawns python3 on this path).

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export INIR_YTMUSIC_AUTH="$SCRIPT_DIR/ytmusic_auth.py"
export INIR_YTMUSIC_COOKIE_OUTPUT="${XDG_CONFIG_HOME:-$HOME/.config}/serpantinum/yt-cookies.txt"
exec "$SCRIPT_DIR/lib/accel-run" innertube "$@"
