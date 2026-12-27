#!/usr/bin/env python3
"""
Live settings backend for Niri (used by Serpantinum Settings -> System -> Niri).
Writes a validated KDL override file at ~/.config/niri/config.d/95-serpantinum-live.kdl,
syncs toggle-only flags in 10-input-and-cursor.kdl, ensures config.kdl includes it,
and triggers live Niri reload.
"""

import json
import os
import re
import subprocess
import sys

_ENV_NIRI_CFG = os.environ.get("NIRI_CONFIG", "").strip()
NIRI_DIR = (
    os.path.dirname(os.path.expanduser(_ENV_NIRI_CFG))
    if _ENV_NIRI_CFG
    else os.path.expanduser("~/.config/niri")
)
CONFIG_KDL = os.path.join(NIRI_DIR, "config.kdl")
INPUT_KDL = os.path.join(NIRI_DIR, "config.d", "10-input-and-cursor.kdl")
LIVE_KDL = os.path.join(NIRI_DIR, "config.d", "95-serpantinum-live.kdl")
STATE_JSON = os.path.expanduser("~/.config/serpantinum/niri-live.json")
INCLUDE_LINE = 'include optional=true "config.d/95-serpantinum-live.kdl"'

CURVES = {
    "fluent": (0.05, 0.90, 0.10, 1.05, 0.85, 760),
    "bouncy": (0.18, 1.22, 0.22, 1.00, 0.62, 820),
    "snappy": (0.15, 0.00, 0.10, 1.00, 0.96, 1150),
    "quint":  (0.22, 1.00, 0.36, 1.00, 0.90, 560),
    "expo":   (0.16, 1.00, 0.30, 1.00, 0.92, 620),
    "linear": (0.00, 0.00, 1.00, 1.00, 1.00, 650),
}

DEFAULTS = {
    "animEnabled": True,
    "winOpenStyle": "popin 80%",
    "winCloseStyle": "popin 80%",
    "winMoveStyle": "slide",
    "wsStyle": "slide",
    "curveId": "fluent",
    "animSpeed": 5,
    "gapsIn": 10,
    "gapsOut": 0,
    "borderSize": 0,
    "rounding": 16,
    "blurEnabled": True,
    "blurSize": 8,
    "blurPasses": 4,
    "shadowEnabled": True,
    "activeOpacity": 1.0,
    "inactiveOpacity": 1.0,
    "dimInactive": False,
    "naturalScroll": False,
    "followMouse": False,
    "accelProfile": "flat",
}


def read_text(path):
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.read()
    except OSError:
        return ""


def parse_defaults_from_niri():
    cfg = dict(DEFAULTS)

    layout_txt = read_text(os.path.join(NIRI_DIR, "config.d", "20-layout-and-overview.kdl"))
    m = re.search(r"^\s*gaps\s+(\d+)", layout_txt, re.M)
    if m:
        cfg["gapsIn"] = int(m.group(1))
    m_border = re.search(r"border\s*\{([^}]*)\}", layout_txt, re.S)
    if m_border:
        blk = m_border.group(1)
        if re.search(r"^\s*off\b", blk, re.M):
            cfg["borderSize"] = 0
        else:
            mw = re.search(r"^\s*width\s+(\d+)", blk, re.M)
            if mw:
                cfg["borderSize"] = int(mw.group(1))
    m_shadow = re.search(r"shadow\s*\{([^}]*)\}", layout_txt, re.S)
    if m_shadow:
        cfg["shadowEnabled"] = not bool(re.search(r"^\s*off\b", m_shadow.group(1), re.M))

    rules_txt = read_text(os.path.join(NIRI_DIR, "config.d", "30-window-rules.kdl"))
    mr = re.search(r"^\s*geometry-corner-radius\s+(\d+)", rules_txt, re.M)
    if mr:
        cfg["rounding"] = int(mr.group(1))

    layer_txt = read_text(os.path.join(NIRI_DIR, "config.d", "80-layer-rules.kdl"))
    mb = re.search(r"blur\s*\{([^}]*)\}", layer_txt, re.S)
    if mb:
        blk = mb.group(1)
        cfg["blurEnabled"] = not bool(re.search(r"^\s*off\b", blk, re.M))
        mp = re.search(r"^\s*passes\s+(\d+)", blk, re.M)
        if mp:
            cfg["blurPasses"] = max(1, min(6, int(mp.group(1))))
        mo = re.search(r"^\s*offset\s+([0-9.]+)", blk, re.M)
        if mo:
            cfg["blurSize"] = max(1, min(20, int(round(float(mo.group(1)) / 0.65))))

    input_txt = read_text(INPUT_KDL)
    cfg["naturalScroll"] = bool(re.search(r"^\s*natural-scroll\b", input_txt, re.M))
    cfg["followMouse"] = bool(re.search(r"^\s*focus-follows-mouse\b", input_txt, re.M))
    ma = re.search(r'^\s*accel-profile\s+"([^"]+)"', input_txt, re.M)
    if ma:
        cfg["accelProfile"] = "adaptive" if ma.group(1) == "adaptive" else "flat"

    anim_txt = read_text(os.path.join(NIRI_DIR, "config.d", "60-animations.kdl"))
    cfg["animEnabled"] = not bool(re.search(r"^\s*off\b", anim_txt, re.M))

    return cfg


def load_state():
    base = parse_defaults_from_niri()
    try:
        with open(STATE_JSON, "r", encoding="utf-8") as f:
            saved = json.load(f)
        if isinstance(saved, dict):
            base.update(saved)
    except (OSError, json.JSONDecodeError):
        pass
    return base


def ensure_include():
    if not os.path.isfile(CONFIG_KDL):
        return
    txt = read_text(CONFIG_KDL)
    if "95-serpantinum-live.kdl" in txt:
        return
    sep = "" if txt.endswith("\n") else "\n"
    with open(CONFIG_KDL, "a", encoding="utf-8") as f:
        f.write(f"{sep}\n// Managed live settings from Serpantinum Settings\n{INCLUDE_LINE}\n")


def sync_input_flags(cfg):
    """Toggle flag-only options in 10-input-and-cursor.kdl so disabling works cleanly."""
    txt = read_text(INPUT_KDL)
    if not txt:
        return

    follow = bool(cfg.get("followMouse", False))
    nat = bool(cfg.get("naturalScroll", False))

    if follow:
        # Enable active focus-follows-mouse only if none active
        if not re.search(r"^\s*focus-follows-mouse\b", txt, re.M):
            txt = re.sub(
                r'^([ \t]*)//\s*(focus-follows-mouse\b.*)$',
                r'\1\2',
                txt,
                count=1,
                flags=re.M,
            )
    else:
        txt = re.sub(
            r'^([ \t]*)(focus-follows-mouse\b.*)$',
            r'\1// \2',
            txt,
            flags=re.M,
        )

    if nat:
        if not re.search(r"^\s*natural-scroll\b", txt, re.M):
            txt = re.sub(
                r'^([ \t]*)//\s*(natural-scroll\b.*)$',
                r'\1\2',
                txt,
                count=1,
                flags=re.M,
            )
    else:
        txt = re.sub(
            r'^([ \t]*)(natural-scroll\b.*)$',
            r'\1// \2',
            txt,
            flags=re.M,
        )

    if txt != read_text(INPUT_KDL):
        tmp = INPUT_KDL + ".tmp"
        with open(tmp, "w", encoding="utf-8") as f:
            f.write(txt)
        os.replace(tmp, INPUT_KDL)


def build_window_shader(kind, style):
    """Build valid Niri 26.04 GLSL open_color / close_color shader for any window animation style."""
    fn_name = "open_color" if kind == "open" else "close_color"
    prog = "float p = clamp(niri_progress, 0.0, 1.35);\n    float alpha = niri_clamped_progress;" if kind == "open" else "float p = clamp(1.0 - niri_progress, 0.0, 1.0);\n    float alpha = 1.0 - niri_clamped_progress;"
    s = str(style or "popin 80%").strip().lower()

    if s == "popin 60%":
        transform = "float sc = mix(0.60, 1.0, p);\n    vec2 uv = (coords_geo.xy - 0.5) / max(0.05, sc) + 0.5;"
    elif s == "popin 90%":
        transform = "float sc = mix(0.90, 1.0, p);\n    vec2 uv = (coords_geo.xy - 0.5) / max(0.05, sc) + 0.5;"
    elif s == "gnomed":
        transform = "float sc = mix(0.74, 1.0, p);\n    vec2 uv = (coords_geo.xy - 0.5) / max(0.05, sc) + 0.5;"
    elif s in ("slide", "slide bottom"):
        transform = "float dy = (1.0 - p) * 0.16;\n    vec2 uv = vec2(coords_geo.x, coords_geo.y - dy);"
    elif s == "slide top":
        transform = "float dy = (1.0 - p) * 0.16;\n    vec2 uv = vec2(coords_geo.x, coords_geo.y + dy);"
    elif s == "slide left":
        transform = "float dx = (1.0 - p) * 0.18;\n    vec2 uv = vec2(coords_geo.x + dx, coords_geo.y);"
    elif s == "slide right":
        transform = "float dx = (1.0 - p) * 0.18;\n    vec2 uv = vec2(coords_geo.x - dx, coords_geo.y);"
    else:  # "popin 80%"
        transform = "float sc = mix(0.80, 1.0, p);\n    vec2 uv = (coords_geo.xy - 0.5) / max(0.05, sc) + 0.5;"

    return f"""        custom-shader r#"
vec4 {fn_name}(vec3 coords_geo, vec3 size_geo) {{
    {prog}
    {transform}
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {{
        return vec4(0.0);
    }}
    vec3 coords_tex = niri_geo_to_tex * vec3(uv, 1.0);
    return texture2D(niri_tex, coords_tex.st) * alpha;
}}
"#"""


def render_kdl(cfg):
    lines = [
        "// Auto-generated by Serpantinum Settings (live Niri overrides).",
        "// Click Reload in Settings -> System -> Niri to reset to config.d defaults.",
        "",
    ]

    # ── Animations ──
    speed = max(1, min(12, int(round(float(cfg.get("animSpeed", 5))))))
    curve_id = str(cfg.get("curveId", "fluent"))
    p1x, p1y, p2x, p2y, damp, stiff = CURVES.get(curve_id, CURVES["fluent"])
    slowdown = round(max(0.35, min(2.4, speed / 5.0)), 2)
    open_ms = int(round(160 + speed * 30))
    close_ms = int(round(130 + speed * 22))
    ws_ms = int(round(180 + speed * 28))

    win_open_style = str(cfg.get("winOpenStyle", "popin 80%"))
    win_close_style = str(cfg.get("winCloseStyle", "popin 80%"))
    win_move_style = str(cfg.get("winMoveStyle", "slide"))
    ws_style = str(cfg.get("wsStyle", "slide"))

    move_damp = damp
    move_stiff = stiff + 80
    if win_move_style == "popin 80%":
        move_damp = round(max(0.55, damp - 0.12), 2)
        move_stiff = int(round(stiff * 1.18))
    elif win_move_style == "default":
        move_damp = 1.0
        move_stiff = stiff

    if not cfg.get("animEnabled", True):
        lines += [
            "animations {",
            "    off",
            "}",
            "",
        ]
    else:
        lines += [
            "animations {",
            f"    slowdown {slowdown}",
            "    window-open {",
            f"        duration-ms {open_ms}",
            f'        curve "cubic-bezier" {p1x} {p1y} {p2x} {p2y}',
            build_window_shader("open", win_open_style),
            "    }",
            "    window-close {",
            f"        duration-ms {close_ms}",
            f'        curve "cubic-bezier" {p1x} {p1y} {p2x} {p2y}',
            build_window_shader("close", win_close_style),
            "    }",
        ]
        if ws_style in ("fade", "slidefade 20%"):
            lines += [
                "    workspace-switch {",
                f"        duration-ms {ws_ms}",
                f'        curve "cubic-bezier" {p1x} {p1y} {p2x} {p2y}',
                "    }",
                "    horizontal-view-movement {",
                f"        duration-ms {ws_ms}",
                f'        curve "cubic-bezier" {p1x} {p1y} {p2x} {p2y}',
                "    }",
            ]
        else:
            ws_damp = round(max(0.58, damp - (0.04 if "vert" in ws_style else 0.0)), 2)
            lines += [
                "    workspace-switch {",
                f"        spring damping-ratio={ws_damp} stiffness={stiff} epsilon=0.0001",
                "    }",
                "    horizontal-view-movement {",
                f"        spring damping-ratio={damp} stiffness={stiff} epsilon=0.0001",
                "    }",
            ]
        lines += [
            "    window-movement {",
            f"        spring damping-ratio={move_damp} stiffness={move_stiff} epsilon=0.0001",
            "    }",
            "    window-resize {",
            f"        spring damping-ratio={move_damp} stiffness={stiff} epsilon=0.0001",
            "    }",
            "    overview-open-close {",
            f"        spring damping-ratio={damp} stiffness={stiff} epsilon=0.0001",
            "    }",
            "}",
            "",
        ]

    # ── Blur ──
    blur_enabled = bool(cfg.get("blurEnabled", True))
    blur_size = max(1, min(20, int(round(float(cfg.get("blurSize", 8))))))
    blur_passes = max(1, min(6, int(round(float(cfg.get("blurPasses", 2))))))
    blur_offset = round(max(0.5, blur_size * 0.65), 2)

    if blur_enabled:
        lines += [
            "blur {",
            f"    passes {blur_passes}",
            f"    offset {blur_offset}",
            "}",
            "",
        ]
    else:
        lines += [
            "blur {",
            "    off",
            "}",
            "",
        ]

    # ── Layout (gaps, struts, border, shadow) ──
    gaps_in = max(0, min(32, int(round(float(cfg.get("gapsIn", 10))))))
    gaps_out = max(0, min(48, int(round(float(cfg.get("gapsOut", 0))))))
    border_size = max(0, min(8, int(round(float(cfg.get("borderSize", 0))))))
    shadow_enabled = bool(cfg.get("shadowEnabled", True))

    lines += [
        "layout {",
        f"    gaps {gaps_in}",
        "    struts {",
        f"        left {gaps_out}",
        f"        right {gaps_out}",
        f"        top {gaps_out}",
        f"        bottom {gaps_out}",
        "    }",
    ]
    if border_size > 0:
        lines += [
            "    border {",
            "        on",
            f"        width {border_size}",
            '        active-color "#cba6f7"',
            '        inactive-color "#45475a"',
            "    }",
        ]
    else:
        lines += [
            "    border {",
            "        off",
            "    }",
        ]
    if shadow_enabled:
        lines += [
            "    shadow {",
            "        on",
            "        softness 30",
            "        spread 5",
            "        offset x=0 y=5",
            '        color "#0007"',
            "    }",
        ]
    else:
        lines += [
            "    shadow {",
            "        off",
            "    }",
        ]
    lines += ["}", ""]

    # ── Window rules (rounding, opacity, blur behind translucent windows) ──
    rounding = max(0, min(32, int(round(float(cfg.get("rounding", 16))))))
    active_op = round(max(0.5, min(1.0, float(cfg.get("activeOpacity", 1.0)))), 2)
    inactive_op = round(max(0.4, min(1.0, float(cfg.get("inactiveOpacity", 1.0)))), 2)
    dim_inactive = bool(cfg.get("dimInactive", False))
    eff_inactive = min(inactive_op, 0.85) if dim_inactive else inactive_op

    lines += [
        "window-rule {",
        f"    geometry-corner-radius {rounding}",
        "    clip-to-geometry true",
        "}",
        "",
    ]
    if active_op < 1.0:
        lines += [
            "window-rule {",
            "    match is-focused=true",
            f"    opacity {active_op}",
            *(["    background-effect {", "        blur true", "        xray true", "    }"] if blur_enabled else []),
            "}",
            "",
        ]
    if eff_inactive < 1.0:
        lines += [
            "window-rule {",
            "    match is-focused=false",
            f"    opacity {eff_inactive}",
            *(["    background-effect {", "        blur true", "        xray true", "    }"] if blur_enabled else []),
            "}",
            "",
        ]
    lines += [
        "window-rule {",
        '    match app-id=r#"^org\\.quickshell$"#',
        "    open-floating true",
        "    open-focused true",
        "    default-column-width { fixed 1160; }",
        "    default-window-height { fixed 740; }",
        "    background-effect {",
        "        xray false",
        "    }",
        "}",
        "",
    ]

    # ── Input ──
    accel = "adaptive" if str(cfg.get("accelProfile", "flat")) == "adaptive" else "flat"
    lines += [
        "input {",
        "    mouse {",
        f'        accel-profile "{accel}"',
        "    }",
        "}",
        "",
    ]

    return "\n".join(lines)


def write_and_validate(kdl_content):
    os.makedirs(os.path.dirname(LIVE_KDL), exist_ok=True)
    ensure_include()
    tmp_path = LIVE_KDL + ".tmp"
    with open(tmp_path, "w", encoding="utf-8") as f:
        f.write(kdl_content)

    # Validate candidate full config with tmp_path substituted for LIVE_KDL
    test_cfg = "/tmp/serpantinum-niri-validate.kdl"
    with open(test_cfg, "w", encoding="utf-8") as f:
        f.write(f'include "{CONFIG_KDL}"\ninclude "{tmp_path}"\n')

    res = subprocess.run(
        ["niri", "validate", "-c", test_cfg],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    try:
        os.remove(test_cfg)
    except OSError:
        pass

    if res.returncode != 0:
        try:
            os.remove(tmp_path)
        except OSError:
            pass
        sys.stderr.write(res.stderr or "niri validate failed\n")
        return False

    os.replace(tmp_path, LIVE_KDL)
    # Trigger immediate live config reload in Niri
    subprocess.run(
        ["niri", "msg", "action", "load-config-file"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return True


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "get"

    if cmd == "get":
        print(json.dumps(load_state()))
        return 0

    if cmd == "reset":
        try:
            if os.path.exists(STATE_JSON):
                os.remove(STATE_JSON)
        except OSError:
            pass
        write_and_validate("// Serpantinum live Niri overrides cleared.\n")
        print(json.dumps(parse_defaults_from_niri()))
        return 0

    if cmd == "set":
        patch_raw = sys.argv[2] if len(sys.argv) > 2 else "{}"
        patch = json.loads(patch_raw)
        cfg = load_state()
        cfg.update(patch)
        sync_input_flags(cfg)
        os.makedirs(os.path.dirname(STATE_JSON), exist_ok=True)
        if write_and_validate(render_kdl(cfg)):
            with open(STATE_JSON, "w", encoding="utf-8") as f:
                json.dump(cfg, f, indent=2)
            print(json.dumps(cfg))
            return 0
        return 1

    return 2


if __name__ == "__main__":
    sys.exit(main())
