pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../../"

Item {
    id: controller

    property bool isVisible: false
    property string kind: "volume"
    property int briVal: 0
    property string stateVal: "off"
    property var screen: null
    property bool isHovered: false
    property bool isFullscreen: false

    readonly property PwNode activeSink: Audio.defaultSink || (Audio.outputs && Audio.outputs.length > 0 ? Audio.outputs[0] : null)
    readonly property real sysVolume: activeSink && activeSink.audio ? Math.round(activeSink.audio.volume * 100) : 0
    readonly property bool sysMuted: activeSink && activeSink.audio ? activeSink.audio.muted : false

    readonly property PwNode activeSource: Audio.defaultSource || (Audio.inputs && Audio.inputs.length > 0 ? Audio.inputs[0] : null)
    readonly property real sysMicVolume: activeSource && activeSource.audio ? Math.round(activeSource.audio.volume * 100) : 0
    readonly property bool sysMicMuted: activeSource && activeSource.audio ? activeSource.audio.muted : false

    readonly property bool wifiRadioEnabled: Networking.wifiEnabled
    readonly property bool btRadioEnabled: Boolean(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled)
    readonly property bool sysAirplane: !wifiRadioEnabled && !btRadioEnabled

    property int sysBrightness: 0

    property real lastVolume: -1
    property bool lastMuted: false
    property real lastMicVolume: -1
    property bool lastMicMuted: false
    property bool lastAirplane: false
    property int lastCapsLock: -1
    property int lastNumLock: -1
    property int lastBrightness: -1
    property bool brightnessInitialized: false
    property string brightnessBackend: ""
    property bool kbInitialized: false
    property bool isInitialized: false
    property bool sinkInitialized: false
    property bool sourceInitialized: false

    // Device switches (headset plugged in / Bluetooth connect + reconnect) make
    // PipeWire recreate the sink/source and restore its volume. That used to
    // flash the volume/mic OSD on every reconnect. Suppress OSD for a short
    // window around device changes instead.
    property bool deviceOsdSuppressed: false

    function syncAudioBaseline() {
        if (controller.activeSink && controller.activeSink.audio) {
            controller.lastVolume = controller.sysVolume;
            controller.lastMuted = controller.sysMuted;
            controller.sinkInitialized = true;
        }
        if (controller.activeSource && controller.activeSource.audio) {
            controller.lastMicVolume = controller.sysMicVolume;
            controller.lastMicMuted = controller.sysMicMuted;
            controller.sourceInitialized = true;
        }
    }

    function beginDeviceSwitch() {
        controller.deviceOsdSuppressed = true;
        deviceOsdGuard.restart();
        controller.syncAudioBaseline();
        // If a device reconnect is already showing the volume/mic OSD, drop it
        // instead of leaving it stuck on screen while the link flaps.
        if (controller.isVisible && (controller.kind === "volume" || controller.kind === "mic")) {
            controller.hide();
        }
    }

    Timer {
        id: deviceOsdGuard
        interval: 5000
        repeat: false
        onTriggered: {
            controller.deviceOsdSuppressed = false;
            controller.syncAudioBaseline();
        }
    }

    function getDurationMs() {
        let osd = (typeof Config !== "undefined")
            ? ((Config.rawSettings && Config.rawSettings.osd) ? Config.rawSettings.osd : (typeof Config.getSetting === "function" ? Config.getSetting("osd", null) : null))
            : null;
        let sec = (osd && Number(osd.duration) > 0) ? Number(osd.duration) : 1.8;
        return Math.max(200, Math.min(15000, Math.round(sec * 1000)));
    }

    Timer {
        id: hideTimer
        interval: 1800
        repeat: false
        onTriggered: {
            if (!controller.isHovered) {
                controller.isVisible = false;
            }
        }
    }

    Timer {
        id: initTimer
        interval: 2000
        running: true
        repeat: false
        onTriggered: {
            if (controller.activeSink && controller.activeSink.audio) {
                controller.lastVolume = controller.sysVolume;
                controller.lastMuted = controller.sysMuted;
                controller.sinkInitialized = true;
            }
            if (controller.activeSource && controller.activeSource.audio) {
                controller.lastMicVolume = controller.sysMicVolume;
                controller.lastMicMuted = controller.sysMicMuted;
                controller.sourceInitialized = true;
            }
            controller.lastAirplane = controller.sysAirplane;
            controller.lastBrightness = controller.sysBrightness;
            controller.isInitialized = true;
        }
    }

    onActiveSinkChanged: {
        controller.beginDeviceSwitch();
        if (!(controller.activeSink && controller.activeSink.audio)) {
            controller.sinkInitialized = false;
        }
    }

    onActiveSourceChanged: {
        controller.beginDeviceSwitch();
        if (!(controller.activeSource && controller.activeSource.audio)) {
            controller.sourceInitialized = false;
        }
    }

    // Catch devices that are added/removed without the default node wrapper
    // changing (e.g. Bluetooth transport re-negotiation). Audio.outputs/inputs
    // only change when the device list changes, not on volume changes.
    readonly property var deviceOutputs: Audio.outputs
    readonly property var deviceInputs: Audio.inputs

    onDeviceOutputsChanged: controller.beginDeviceSwitch()
    onDeviceInputsChanged: controller.beginDeviceSwitch()

    onSysVolumeChanged: {
        if (!controller.isInitialized) return;
        if (controller.deviceOsdSuppressed) {
            controller.syncAudioBaseline();
            return;
        }
        if (!controller.activeSink || !controller.activeSink.audio) return;
        if (!controller.sinkInitialized) {
            controller.lastVolume = controller.sysVolume;
            controller.lastMuted = controller.sysMuted;
            controller.sinkInitialized = true;
            return;
        }
        if (controller.lastVolume !== controller.sysVolume) {
            controller.lastVolume = controller.sysVolume;
            controller.show("volume");
        }
    }

    onSysMutedChanged: {
        if (!controller.isInitialized) return;
        if (controller.deviceOsdSuppressed) {
            controller.syncAudioBaseline();
            return;
        }
        if (!controller.activeSink || !controller.activeSink.audio) return;
        if (!controller.sinkInitialized) {
            controller.lastVolume = controller.sysVolume;
            controller.lastMuted = controller.sysMuted;
            controller.sinkInitialized = true;
            return;
        }
        if (controller.lastMuted !== controller.sysMuted) {
            controller.lastMuted = controller.sysMuted;
            controller.show("volume");
        }
    }

    onSysMicVolumeChanged: {
        if (!controller.isInitialized) return;
        if (controller.deviceOsdSuppressed) {
            controller.syncAudioBaseline();
            return;
        }
        if (!controller.activeSource || !controller.activeSource.audio) return;
        if (!controller.sourceInitialized) {
            controller.lastMicVolume = controller.sysMicVolume;
            controller.lastMicMuted = controller.sysMicMuted;
            controller.sourceInitialized = true;
            return;
        }
        if (controller.lastMicVolume !== controller.sysMicVolume) {
            controller.lastMicVolume = controller.sysMicVolume;
            controller.show("mic");
        }
    }

    onSysMicMutedChanged: {
        if (!controller.isInitialized) return;
        if (controller.deviceOsdSuppressed) {
            controller.syncAudioBaseline();
            return;
        }
        if (!controller.activeSource || !controller.activeSource.audio) return;
        if (!controller.sourceInitialized) {
            controller.lastMicVolume = controller.sysMicVolume;
            controller.lastMicMuted = controller.sysMicMuted;
            controller.sourceInitialized = true;
            return;
        }
        if (controller.lastMicMuted !== controller.sysMicMuted) {
            controller.lastMicMuted = controller.sysMicMuted;
            controller.show("mic");
        }
    }

    onSysAirplaneChanged: {
        if (!controller.isInitialized) return;
        if (controller.lastAirplane !== controller.sysAirplane) {
            controller.lastAirplane = controller.sysAirplane;
            controller.show("airplane", controller.sysAirplane ? "on" : "off");
        }
    }

    onSysBrightnessChanged: {
        if (!controller.isInitialized) return;
        if (controller.lastBrightness !== controller.sysBrightness) {
            controller.lastBrightness = controller.sysBrightness;
            controller.show("brightness");
        }
    }

    Process {
        id: kbWatcher
        running: true
        command: ["serpantinum-core", "watch", "locks"]
        stdout: SplitParser {
            onRead: data => {
                let locks;
                try {
                    locks = JSON.parse(data);
                } catch (e) {
                    return;
                }
                let caps = locks.capsLock ? 1 : 0;
                let num = locks.numLock ? 1 : 0;
                if (!controller.kbInitialized) {
                    controller.lastCapsLock = caps;
                    controller.lastNumLock = num;
                    controller.kbInitialized = true;
                    return;
                }
                if (caps !== controller.lastCapsLock) {
                    controller.lastCapsLock = caps;
                    controller.show("capslock", caps === 1 ? "on" : "off");
                }
                if (num !== controller.lastNumLock) {
                    controller.lastNumLock = num;
                    controller.show("numlock", num === 1 ? "on" : "off");
                }
            }
        }
    }

    Process {
        id: briWatcher
        running: true
        command: ["serpantinum-core", "watch", "brightness"]
        stdout: SplitParser {
            onRead: data => {
                let state;
                try {
                    state = JSON.parse(data);
                } catch (e) {
                    return;
                }
                controller.brightnessBackend = state.backend || "";
                let val = state.percent;
                if (typeof val !== "number" || val < 0) return;
                if (!controller.brightnessInitialized) {
                    controller.lastBrightness = val;
                    controller.brightnessInitialized = true;
                }
                controller.sysBrightness = val;
                controller.briVal = val;
            }
        }
    }

    function show(k, v, scr) {
        // Never pop the volume/mic OSD while an audio device is (re)connecting.
        if (controller.deviceOsdSuppressed && (k === "volume" || k === "mic")) {
            return;
        }
        controller.kind = k || "volume";
        if (controller.kind === "brightness" && v !== undefined) {
            controller.briVal = parseInt(v) || 0;
        } else if (v !== undefined) {
            controller.stateVal = v.toString();
        }
        if (scr !== undefined && scr !== null) {
            controller.screen = scr;
        }
        controller.isHovered = false;
        controller.isVisible = true;
        hideTimer.interval = controller.getDurationMs();
        hideTimer.restart();
    }

    function display(k, v, scr) {
        show(k, v, scr);
    }

    IpcHandler {
        target: "osd"

        function show(kind: string): void {
            controller.show(kind);
        }

        function display(kind: string): void {
            controller.show(kind);
        }
    }

    function hide() {
        hideTimer.stop();
        controller.isHovered = false;
        controller.isVisible = false;
    }

    function requestHide() {
        if (!controller.isHovered) {
            hideTimer.interval = controller.getDurationMs();
            hideTimer.restart();
        }
    }

    function cancelHide() {
        hideTimer.stop();
    }

    function restartTimer() {
        if (controller.isVisible) {
            hideTimer.interval = controller.getDurationMs();
            hideTimer.restart();
        }
    }

    function toggle(k, v, scr) {
        if (controller.isVisible && controller.kind === k) {
            hide();
        } else {
            show(k, v, scr);
        }
    }
}
