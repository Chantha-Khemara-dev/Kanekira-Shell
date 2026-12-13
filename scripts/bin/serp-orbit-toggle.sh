#!/usr/bin/env bash
export PATH="$HOME/.local/bin:/usr/local/bin:$PATH"

QS_BIN="$(command -v quickshell || echo /usr/bin/quickshell)"
ORBIT_QML="$HOME/.config/quickshell/serpantinum/modes/win11/orbit-standalone.qml"
SERP_QML="$HOME/.config/quickshell/serpantinum/src/quickshell/Shell.qml"

# Suppress Niri "Screenshot captured" toast spam in Serpantinum during preview capture
if pgrep -f "[s]erpantinum/src/quickshell/Shell\.qml" >/dev/null 2>&1; then
    "$QS_BIN" -p "$SERP_QML" ipc call orbitNotif suppress 5000 >/dev/null 2>&1 || true
fi

if pgrep -f "[s]erpantinum/modes/win11/orbit-standalone\.qml" >/dev/null 2>&1; then
    "$QS_BIN" -p "$ORBIT_QML" ipc call orbitStandalone toggle >/dev/null 2>&1 && exit 0
fi

export MALLOC_ARENA_MAX="${MALLOC_ARENA_MAX:-1}"
export QT_IMAGEIO_MAXALLOC="${QT_IMAGEIO_MAXALLOC:-128}"
export QSG_RENDER_LOOP="${QSG_RENDER_LOOP:-basic}"
export QSG_ATLAS_WIDTH="${QSG_ATLAS_WIDTH:-1024}"
export QSG_ATLAS_HEIGHT="${QSG_ATLAS_HEIGHT:-1024}"
export QSG_TRANSIENT_IMAGES="${QSG_TRANSIENT_IMAGES:-1}"
export CUDA_VISIBLE_DEVICES="${CUDA_VISIBLE_DEVICES-}"
export QT_FFMPEG_DISABLE_ENCODER_PROBE="1"
export QT_FFMPEG_ENCODING_HW_DEVICE_TYPES="none"

setsid -f "$QS_BIN" -p "$ORBIT_QML" </dev/null >/tmp/serp-orbit-standalone.log 2>&1
for _ in $(seq 1 30); do
    if "$QS_BIN" -p "$ORBIT_QML" ipc call orbitStandalone open >/dev/null 2>&1; then
        exit 0
    fi
    sleep 0.1
done
