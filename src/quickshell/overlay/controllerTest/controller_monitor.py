#!/usr/bin/env python3
"""Live Linux evdev Gamepad + IMU (Gyro/Accel) + Rumble monitor for Serpantinum Overlay."""

import glob
import json
import math
import os
import select
import sys
import threading
import time

try:
    import evdev
    from evdev import ecodes, ff
except ImportError:
    print(json.dumps({"connected": False, "error": "python-evdev not installed"}), flush=True)
    sys.exit(1)

BTN_MAP = {
    ecodes.BTN_SOUTH: "south",
    ecodes.BTN_EAST: "east",
    ecodes.BTN_NORTH: "north",
    ecodes.BTN_WEST: "west",
    ecodes.BTN_C: "c",
    ecodes.BTN_Z: "capture",
    ecodes.BTN_TL: "l1",
    ecodes.BTN_TR: "r1",
    ecodes.BTN_TL2: "l2",
    ecodes.BTN_TR2: "r2",
    ecodes.BTN_SELECT: "select",
    ecodes.BTN_START: "start",
    ecodes.BTN_MODE: "mode",
    ecodes.BTN_THUMBL: "l3",
    ecodes.BTN_THUMBR: "r3",
    ecodes.BTN_DPAD_UP: "dpad_up",
    ecodes.BTN_DPAD_DOWN: "dpad_down",
    ecodes.BTN_DPAD_LEFT: "dpad_left",
    ecodes.BTN_DPAD_RIGHT: "dpad_right",
}

GAMEPAD_BTN_CODES = {
    ecodes.BTN_SOUTH, ecodes.BTN_EAST, ecodes.BTN_NORTH, ecodes.BTN_WEST,
    ecodes.BTN_GAMEPAD, ecodes.BTN_TRIGGER,
}


def is_imu_device(dev):
    name = (dev.name or "").lower()
    if any(k in name for k in ("imu", "motion sensor", "accelerometer", "gyro")):
        return True
    try:
        props = dev.input_props()
        if ecodes.INPUT_PROP_ACCELEROMETER in props:
            return True
    except Exception:
        pass
    return False


EXCLUDED_NAME_SUBSTRINGS = (
    "ydotool", "keyboard", "touchpad", "trackpad", "mouse", "pen", "stylus",
    "power button", "lid switch", "video bus", "pc speaker", "avrcp",
    "consumer control", "system control", "headset", "audio",
)


def is_gamepad_device(dev):
    if is_imu_device(dev):
        return False
    name_low = (dev.name or "").lower()
    if any(bad in name_low for bad in EXCLUDED_NAME_SUBSTRINGS):
        return False
    try:
        caps = dev.capabilities()
    except Exception:
        return False
    keys = set(caps.get(ecodes.EV_KEY, []))
    abs_codes = {c for c, _ in caps.get(ecodes.EV_ABS, [])}
    # Real gamepads have EV_ABS axes (sticks or dpad hat) AND gamepad buttons
    has_axes = (ecodes.ABS_X in abs_codes and ecodes.ABS_Y in abs_codes) or (
        ecodes.ABS_HAT0X in abs_codes and ecodes.ABS_HAT0Y in abs_codes
    )
    if not has_axes:
        return False
    if keys & GAMEPAD_BTN_CODES:
        return True
    if ecodes.BTN_TL in keys or ecodes.BTN_START in keys:
        return True
    return False


def _gamepad_priority(dev):
    # Lower tuple = higher priority: physical/bluetooth controllers before virtual pads
    has_uniq = 0 if dev.uniq else 1
    has_phys = 0 if dev.phys else 1
    is_virtual = 1 if ("virtual" in (dev.name or "").lower() or not dev.phys) else 0
    return (is_virtual, has_uniq, has_phys, dev.path)


def discover_devices():
    gamepads = []
    imus = []
    for path in sorted(evdev.list_devices()):
        try:
            d = evdev.InputDevice(path)
        except Exception:
            continue
        if is_imu_device(d):
            imus.append(d)
        elif is_gamepad_device(d):
            gamepads.append(d)
        else:
            d.close()
    gamepads.sort(key=_gamepad_priority)
    return gamepads, imus


def find_matching_imu(gp, imus):
    for imu in imus:
        if gp.uniq and imu.uniq and gp.uniq == imu.uniq:
            return imu
    for imu in imus:
        if gp.phys and imu.phys and gp.phys.split("/")[0] == imu.phys.split("/")[0]:
            return imu
    gp_base = (gp.name or "").lower().strip()
    for imu in imus:
        if gp_base and gp_base in (imu.name or "").lower():
            return imu
    return imus[0] if imus else None


def read_battery(gp_name, gp_uniq):
    uniq_clean = (gp_uniq or "").lower().replace(":", "")
    candidates = []
    for ps in sorted(glob.glob("/sys/class/power_supply/*")):
        base = os.path.basename(ps).lower()
        if base.startswith(("bat", "adp", "ac", "ucsi", "usb")):
            continue
        if any(k in base for k in ("controller", "gamepad", "nintendo", "sony", "ps-", "xbox", "hid", "joy", "dual")):
            candidates.append(ps)
    chosen = None
    if uniq_clean:
        for ps in candidates:
            if uniq_clean in os.path.basename(ps).lower().replace(":", ""):
                chosen = ps
                break
    if not chosen and candidates:
        chosen = candidates[0]
    if not chosen:
        return {"present": False, "level": "", "percent": -1, "status": ""}
    def _read(fn):
        try:
            with open(os.path.join(chosen, fn), "r", encoding="utf-8") as f:
                return f.read().strip()
        except Exception:
            return ""
    pct_str = _read("capacity")
    level = _read("capacity_level")
    status = _read("status")
    pct = int(pct_str) if pct_str.isdigit() else -1
    if pct < 0 and level:
        pct_map = {"Full": 100, "High": 80, "Normal": 55, "Low": 20, "Critical": 5}
        pct = pct_map.get(level, -1)
    return {"present": True, "level": level, "percent": pct, "status": status}


def detect_layout(name):
    low = (name or "").lower()
    if any(k in low for k in ("nintendo", "pro controller", "joy-con", "switch")):
        return "nintendo"
    if any(k in low for k in ("sony", "dualsense", "dualshock", "playstation", "wireless controller")):
        return "playstation"
    return "xbox"


class ControllerMonitor:
    def __init__(self):
        self.selected_path = ""
        self.gp = None
        self.imu = None
        self.all_gamepads = []
        self.lock = threading.Lock()

        # State
        self.buttons = {}
        self.swap_nw = False
        self.axes_raw = {}
        self.axes_info = {}
        self.lx = 0.0
        self.ly = 0.0
        self.rx = 0.0
        self.ry = 0.0
        self.lt = 0.0
        self.rt = 0.0
        self.hat_x = 0
        self.hat_y = 0
        self.has_analog_triggers = False
        self.has_rumble = False
        self.supported_keys = []
        self.last_event = ""

        # IMU state
        self.imu_info = {}
        self.ax = 0.0
        self.ay = 0.0
        self.az = 1.0
        self.gx = 0.0
        self.gy = 0.0
        self.gz = 0.0
        self.gx_bias = 0.0
        self.gy_bias = 0.0
        self.gz_bias = 0.0
        self.pitch = 0.0
        self.roll = 0.0
        self.yaw = 0.0
        self.last_imu_t = 0.0
        self.calibrating = False
        self.cal_samples = []

        # Polling rate
        self.syn_times = []
        self.hz = 0
        self.battery = {"present": False, "level": "", "percent": -1, "status": ""}
        self.last_bat_t = 0.0

    def close_devices(self):
        for d in (self.gp, self.imu):
            if d is not None:
                try:
                    d.close()
                except Exception:
                    pass
        self.gp = None
        self.imu = None

    def open_controller(self):
        self.close_devices()
        gps, imus = discover_devices()
        self.all_gamepads = [{"path": d.path, "name": d.name} for d in gps]
        if not gps:
            for d in imus:
                d.close()
            return False

        chosen = None
        if self.selected_path:
            for d in gps:
                if d.path == self.selected_path:
                    chosen = d
                    break
        if chosen is None:
            chosen = gps[0]
            self.selected_path = chosen.path

        for d in gps:
            if d is not chosen:
                d.close()

        matched_imu = find_matching_imu(chosen, imus)
        for d in imus:
            if d is not matched_imu:
                d.close()

        self.gp = chosen
        self.imu = matched_imu
        # Linux xpad/XInput emits BTN_X (307) for physical West and BTN_Y (308) for physical North.
        self.swap_nw = detect_layout(chosen.name) == "xbox"

        caps = chosen.capabilities()
        self.axes_info = {}
        self.axes_raw = {}
        for code, info in caps.get(ecodes.EV_ABS, []):
            self.axes_info[code] = info
            self.axes_raw[code] = info.value

        self.has_analog_triggers = (ecodes.ABS_Z in self.axes_info) or (ecodes.ABS_RZ in self.axes_info)
        ff_caps = caps.get(ecodes.EV_FF, [])
        self.has_rumble = ecodes.FF_RUMBLE in ff_caps

        self.buttons = {}
        self.supported_keys = []
        for code in caps.get(ecodes.EV_KEY, []):
            k = self._map_btn(code)
            if k:
                self.buttons[k] = False
                if k not in self.supported_keys:
                    self.supported_keys.append(k)
        # Always include dpad keys if HAT0 is present
        if ecodes.ABS_HAT0X in self.axes_info or ecodes.ABS_HAT0Y in self.axes_info:
            for dk in ("dpad_up", "dpad_down", "dpad_left", "dpad_right"):
                self.buttons.setdefault(dk, False)
                if dk not in self.supported_keys:
                    self.supported_keys.append(dk)

        self.update_axes_from_raw()

        self.imu_info = {}
        if self.imu is not None:
            icaps = self.imu.capabilities()
            for code, info in icaps.get(ecodes.EV_ABS, []):
                self.imu_info[code] = info
            self.ax = self._scale_accel(ecodes.ABS_X, self.imu_info.get(ecodes.ABS_X).value if ecodes.ABS_X in self.imu_info else 0)
            self.ay = self._scale_accel(ecodes.ABS_Y, self.imu_info.get(ecodes.ABS_Y).value if ecodes.ABS_Y in self.imu_info else 0)
            self.az = self._scale_accel(ecodes.ABS_Z, self.imu_info.get(ecodes.ABS_Z).value if ecodes.ABS_Z in self.imu_info else 4096)
            self.pitch = math.degrees(math.atan2(self.ay, math.sqrt(self.ax * self.ax + self.az * self.az)))
            self.roll = math.degrees(math.atan2(-self.ax, self.az))
            self.yaw = 0.0
            self.last_imu_t = time.monotonic()

        self.syn_times = []
        self.hz = 0
        self.battery = read_battery(self.gp.name, self.gp.uniq)
        self.last_bat_t = time.monotonic()
        self.last_event = f"Connected: {self.gp.name}"
        return True

    def _norm_stick(self, code):
        info = self.axes_info.get(code)
        if not info:
            return 0.0
        val = self.axes_raw.get(code, 0)
        lo, hi = info.min, info.max
        if hi == lo:
            return 0.0
        center = (hi + lo) / 2.0
        half = (hi - lo) / 2.0
        v = (val - center) / half
        return max(-1.0, min(1.0, round(v, 4)))

    def _norm_trigger(self, code, btn_key):
        if code in self.axes_info:
            info = self.axes_info[code]
            val = self.axes_raw.get(code, info.min)
            span = max(1, info.max - info.min)
            return max(0.0, min(1.0, round((val - info.min) / span, 3)))
        return 1.0 if self.buttons.get(btn_key, False) else 0.0

    def update_axes_from_raw(self):
        self.lx = self._norm_stick(ecodes.ABS_X)
        self.ly = self._norm_stick(ecodes.ABS_Y)
        self.rx = self._norm_stick(ecodes.ABS_RX)
        self.ry = self._norm_stick(ecodes.ABS_RY)
        self.lt = self._norm_trigger(ecodes.ABS_Z, "l2")
        self.rt = self._norm_trigger(ecodes.ABS_RZ, "r2")
        hx = int(self.axes_raw.get(ecodes.ABS_HAT0X, 0))
        hy = int(self.axes_raw.get(ecodes.ABS_HAT0Y, 0))
        self.hat_x = max(-1, min(1, hx))
        self.hat_y = max(-1, min(1, hy))
        if ecodes.ABS_HAT0X in self.axes_info:
            self.buttons["dpad_left"] = self.hat_x < 0
            self.buttons["dpad_right"] = self.hat_x > 0
        if ecodes.ABS_HAT0Y in self.axes_info:
            self.buttons["dpad_up"] = self.hat_y < 0
            self.buttons["dpad_down"] = self.hat_y > 0

    def _scale_accel(self, code, raw):
        info = self.imu_info.get(code)
        res = info.resolution if (info and info.resolution > 0) else 4096.0
        return raw / float(res)

    def _scale_gyro(self, code, raw):
        info = self.imu_info.get(code)
        res = info.resolution if (info and info.resolution > 0) else 14247.0
        return raw / float(res)

    def _map_btn(self, code):
        """Map evdev button code to physical position, swapping X/Y for Xbox/xpad drivers."""
        if self.swap_nw:
            if code == ecodes.BTN_X:
                return "west"
            if code == ecodes.BTN_Y:
                return "north"
        return BTN_MAP.get(code)

    def handle_gp_event(self, ev):
        urgent = False
        if ev.type == ecodes.EV_KEY:
            k = self._map_btn(ev.code)
            if k:
                pressed = ev.value != 0
                self.buttons[k] = pressed
                if k == "l2" and ecodes.ABS_Z not in self.axes_info:
                    self.lt = 1.0 if pressed else 0.0
                elif k == "r2" and ecodes.ABS_RZ not in self.axes_info:
                    self.rt = 1.0 if pressed else 0.0
                self.last_event = f"{k.upper()} {'DOWN' if pressed else 'UP'}"
                urgent = True
        elif ev.type == ecodes.EV_ABS:
            self.axes_raw[ev.code] = ev.value
            if ev.code in (ecodes.ABS_HAT0X, ecodes.ABS_HAT0Y):
                urgent = True
            self.update_axes_from_raw()
        elif ev.type == ecodes.EV_SYN and ev.code == ecodes.SYN_REPORT:
            now = time.monotonic()
            self.syn_times.append(now)
            cutoff = now - 1.0
            while self.syn_times and self.syn_times[0] < cutoff:
                self.syn_times.pop(0)
            self.hz = len(self.syn_times)
        return urgent

    def handle_imu_event(self, ev):
        if ev.type == ecodes.EV_ABS:
            if ev.code == ecodes.ABS_X:
                self.ax = self._scale_accel(ev.code, ev.value)
            elif ev.code == ecodes.ABS_Y:
                self.ay = self._scale_accel(ev.code, ev.value)
            elif ev.code == ecodes.ABS_Z:
                self.az = self._scale_accel(ev.code, ev.value)
            elif ev.code == ecodes.ABS_RX:
                self.gx = self._scale_gyro(ev.code, ev.value)
            elif ev.code == ecodes.ABS_RY:
                self.gy = self._scale_gyro(ev.code, ev.value)
            elif ev.code == ecodes.ABS_RZ:
                self.gz = self._scale_gyro(ev.code, ev.value)
        elif ev.type == ecodes.EV_SYN and ev.code == ecodes.SYN_REPORT:
            now = time.monotonic()
            dt = min(0.05, max(0.0, now - self.last_imu_t)) if self.last_imu_t > 0 else 0.01
            self.last_imu_t = now
            if self.calibrating:
                self.cal_samples.append((self.gx, self.gy, self.gz))
                if len(self.cal_samples) >= 35:
                    n = len(self.cal_samples)
                    self.gx_bias = sum(s[0] for s in self.cal_samples) / n
                    self.gy_bias = sum(s[1] for s in self.cal_samples) / n
                    self.gz_bias = sum(s[2] for s in self.cal_samples) / n
                    self.calibrating = False
                    self.cal_samples = []
                    self.yaw = 0.0
                    self.last_event = "Gyro calibrated"
            gx = self.gx - self.gx_bias
            gy = self.gy - self.gy_bias
            gz = self.gz - self.gz_bias
            accel_pitch = math.degrees(math.atan2(self.ay, math.sqrt(self.ax * self.ax + self.az * self.az)))
            accel_roll = math.degrees(math.atan2(-self.ax, self.az if abs(self.az) > 1e-4 else 1e-4))
            alpha = 0.94
            self.pitch = alpha * (self.pitch + gx * dt) + (1.0 - alpha) * accel_pitch
            self.roll = alpha * (self.roll + gy * dt) + (1.0 - alpha) * accel_roll
            if abs(gz) > 0.35:
                self.yaw = (self.yaw + gz * dt) % 360.0
                if self.yaw > 180.0:
                    self.yaw -= 360.0

    def trigger_rumble(self, strong=0.6, weak=0.6, duration_ms=350):
        if self.gp is None or not self.has_rumble:
            return
        try:
            rumble = ff.Rumble(
                strong_magnitude=max(0, min(0xFFFF, int(strong * 0xFFFF))),
                weak_magnitude=max(0, min(0xFFFF, int(weak * 0xFFFF))),
            )
            effect = ff.Effect(
                ecodes.FF_RUMBLE,
                -1,
                0,
                ff.Trigger(0, 0),
                ff.Replay(max(50, min(3000, int(duration_ms))), 0),
                ff.EffectType(ff_rumble_effect=rumble),
            )
            eid = self.gp.upload_effect(effect)
            self.gp.write(ecodes.EV_FF, eid, 1)
            self.last_event = f"Rumble {int(strong*100)}%/{int(weak*100)}% ({duration_ms}ms)"

            def _cleanup(dev, effect_id, wait_s):
                time.sleep(wait_s)
                try:
                    dev.erase_effect(effect_id)
                except Exception:
                    pass

            threading.Thread(
                target=_cleanup,
                args=(self.gp, eid, duration_ms / 1000.0 + 0.15),
                daemon=True,
            ).start()
        except Exception as e:
            self.last_event = f"Rumble err: {e}"

    def handle_command(self, line):
        try:
            cmd = json.loads(line)
        except Exception:
            return
        action = cmd.get("cmd", "")
        if action == "rumble":
            self.trigger_rumble(
                float(cmd.get("strong", 0.6)),
                float(cmd.get("weak", 0.6)),
                int(cmd.get("ms", 350)),
            )
        elif action == "recenter_gyro":
            self.yaw = 0.0
            self.calibrating = True
            self.cal_samples = []
            self.last_event = "Calibrating gyro..."
        elif action == "select":
            path = str(cmd.get("path", ""))
            if path and path != self.selected_path:
                self.selected_path = path
                self.open_controller()
        elif action == "rescan":
            self.open_controller()

    def snapshot(self):
        if self.gp is None:
            return {
                "connected": False,
                "devices": self.all_gamepads,
            }
        now = time.monotonic()
        if now - self.last_bat_t > 15.0:
            self.battery = read_battery(self.gp.name, self.gp.uniq)
            self.last_bat_t = now
        # Decay Hz if no recent reports
        cutoff = now - 1.0
        while self.syn_times and self.syn_times[0] < cutoff:
            self.syn_times.pop(0)
        self.hz = len(self.syn_times)

        return {
            "connected": True,
            "name": self.gp.name,
            "path": self.gp.path,
            "imuPath": self.imu.path if self.imu else "",
            "hasImu": self.imu is not None,
            "hasRumble": self.has_rumble,
            "hasAnalogTriggers": self.has_analog_triggers,
            "layout": detect_layout(self.gp.name),
            "devices": self.all_gamepads,
            "supportedKeys": self.supported_keys,
            "buttons": self.buttons,
            "lx": self.lx,
            "ly": self.ly,
            "rx": self.rx,
            "ry": self.ry,
            "lt": self.lt,
            "rt": self.rt,
            "hatX": self.hat_x,
            "hatY": self.hat_y,
            "hz": self.hz,
            "battery": self.battery,
            "imu": {
                "ax": round(self.ax, 3),
                "ay": round(self.ay, 3),
                "az": round(self.az, 3),
                "gx": round(self.gx - self.gx_bias, 1),
                "gy": round(self.gy - self.gy_bias, 1),
                "gz": round(self.gz - self.gz_bias, 1),
                "pitch": round(self.pitch, 1),
                "roll": round(self.roll, 1),
                "yaw": round(self.yaw, 1),
                "calibrating": self.calibrating,
            },
            "ev": self.last_event,
        }

    def run(self):
        last_emit = 0.0
        emit_interval = 1.0 / 50.0  # 50 Hz UI updates
        stdin_fd = sys.stdin.fileno()

        while True:
            if self.gp is None:
                if not self.open_controller():
                    print(json.dumps(self.snapshot()), flush=True)
                    r, _, _ = select.select([stdin_fd], [], [], 1.0)
                    if r:
                        line = sys.stdin.readline()
                        if not line:
                            break
                        self.handle_command(line)
                    continue
                print(json.dumps(self.snapshot()), flush=True)
                last_emit = time.monotonic()

            fds = [stdin_fd, self.gp.fd]
            if self.imu is not None:
                fds.append(self.imu.fd)

            try:
                r, _, _ = select.select(fds, [], [], 0.25)
            except (OSError, ValueError):
                self.close_devices()
                continue

            dirty = False
            urgent = False

            if stdin_fd in r:
                line = sys.stdin.readline()
                if not line:
                    break
                self.handle_command(line)
                urgent = True

            if self.gp is not None and self.gp.fd in r:
                try:
                    for ev in self.gp.read():
                        if self.handle_gp_event(ev):
                            urgent = True
                        dirty = True
                except OSError:
                    self.close_devices()
                    print(json.dumps({"connected": False, "devices": []}), flush=True)
                    continue

            if self.imu is not None and self.imu.fd in r:
                try:
                    for ev in self.imu.read():
                        self.handle_imu_event(ev)
                        dirty = True
                except OSError:
                    try:
                        self.imu.close()
                    except Exception:
                        pass
                    self.imu = None
                    dirty = True

            now = time.monotonic()
            if urgent or (dirty and now - last_emit >= emit_interval) or (now - last_emit >= 0.5):
                print(json.dumps(self.snapshot()), flush=True)
                last_emit = now


if __name__ == "__main__":
    ControllerMonitor().run()
