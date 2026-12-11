import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false

    property real minWidth: 200
    property real minHeight: 72
    property real maxWidth: 900
    property real maxHeight: 600
    property real minAspect: 0.4
    property real maxAspect: 8.0
    property bool isRound: false
    // Bare face: host draws the theme plate when Background = Shared.
    readonly property bool wantsSharedPlate: true

    function s(val) { return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val; }

    SubscriptionGate {
        target: SysData
        wanted: root.visible && !root.previewMode
    }

    readonly property real rawCpu: previewMode ? 0.32 : (isNaN(SysData.cpu) ? 0.0 : Math.max(0.0, Math.min(1.0, SysData.cpu / 100.0)))
    readonly property real rawRam: previewMode ? 0.54 : (isNaN(SysData.ramPercent) ? 0.0 : Math.max(0.0, Math.min(1.0, SysData.ramPercent / 100.0)))
    readonly property real rawTemp: previewMode ? 0.48 : (isNaN(SysData.temp) ? 0.0 : Math.max(0.0, Math.min(1.0, SysData.temp / 100.0)))
    readonly property real rawDisk: previewMode ? 0.68 : (isNaN(SysData.diskPercent) ? 0.0 : Math.max(0.0, Math.min(1.0, SysData.diskPercent / 100.0)))

    readonly property bool hasBattery: previewMode ? true : (UPower.displayDevice.ready ? UPower.displayDevice.isLaptopBattery : !SystemInfo.isDesktop)
    readonly property int batPct: previewMode ? 85 : ((UPower.displayDevice.ready && hasBattery) ? Math.round(UPower.displayDevice.percentage * 100) : 0)
    readonly property bool isCharging: previewMode ? false : (hasBattery && UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged))
    readonly property real rawBat: Math.max(0.0, Math.min(1.0, batPct / 100.0))

    property real cpuVal: rawCpu
    property real ramVal: rawRam
    property real tempVal: rawTemp
    property real diskVal: rawDisk
    property real batVal: rawBat

    property real rawGpu0: previewMode ? 0.18 : 0.0
    property int gpu0Mhz: previewMode ? 240 : 0
    property real rawGpu1: previewMode ? 0.24 : 0.0
    property int gpu1Temp: previewMode ? 55 : 0
    property real gpu0Val: rawGpu0
    property real gpu1Val: rawGpu1

    Behavior on cpuVal { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
    Behavior on ramVal { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
    Behavior on tempVal { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
    Behavior on diskVal { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
    Behavior on batVal { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
    Behavior on gpu0Val { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }
    Behavior on gpu1Val { enabled: root.visible; NumberAnimation { duration: 700; easing.type: Easing.OutQuint } }

    Process {
        id: gpuProc
        property string buf: ""
        command: [
            "bash", "-c",
            "act=$(cat /sys/class/drm/card*/gt_act_freq_mhz 2>/dev/null | head -n1); " +
            "mx=$(cat /sys/class/drm/card*/gt_max_freq_mhz 2>/dev/null | head -n1); " +
            "nv=$(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1); " +
            "echo \"${act:-0}|${mx:-1300}|${nv:-0,0}\""
        ]
        stdout: SplitParser {
            splitMarker: ""
            onRead: d => { gpuProc.buf += d; }
        }
        onExited: {
            let parts = gpuProc.buf.trim().split("|");
            gpuProc.buf = "";
            if (parts.length >= 2) {
                let act = Number(parts[0]) || 0;
                let mx = Math.max(1, Number(parts[1]) || 1300);
                root.gpu0Mhz = Math.round(act);
                root.rawGpu0 = Math.max(0.0, Math.min(1.0, act / mx));
            }
            if (parts.length >= 3 && parts[2]) {
                let nv = parts[2].split(",");
                let u = Number(nv[0]) || 0;
                let t = Number(nv[1]) || 0;
                root.rawGpu1 = Math.max(0.0, Math.min(1.0, u / 100.0));
                root.gpu1Temp = Math.round(t);
            }
        }
    }

    Timer {
        interval: 2500
        repeat: true
        running: root.visible && !root.previewMode
        triggeredOnStart: true
        onTriggered: {
            if (!gpuProc.running) {
                gpuProc.buf = "";
                gpuProc.running = true;
            }
        }
    }

    readonly property int tempC: previewMode ? 48 : (isNaN(SysData.temp) ? 0 : Math.round(SysData.temp))
    readonly property string ramSub: previewMode ? "8.2G" : (isNaN(SysData.ramGb) ? "" : (SysData.ramGb.toFixed(1) + "G"))
    readonly property string diskSub: previewMode ? "252G" : (SysData.diskGb > 0 ? (Math.round(SysData.diskGb) + "G") : "")

    readonly property var metrics: [
        {
            id: "cpu",
            label: "CPU",
            icon: String.fromCodePoint(0xF035B),
            ratio: cpuVal,
            valueText: Math.round(cpuVal * 100) + "%",
            subText: "",
            color: ThemeBackend.blue
        },
        {
            id: "ram",
            label: "RAM",
            icon: String.fromCodePoint(0xF035C),
            ratio: ramVal,
            valueText: Math.round(ramVal * 100) + "%",
            subText: ramSub,
            color: ThemeBackend.green
        },
        {
            id: "temp",
            label: "TEMP",
            icon: String.fromCodePoint(0xF050F),
            ratio: tempVal,
            valueText: tempC + "°",
            subText: "°C",
            color: ThemeBackend.peach
        },
        {
            id: "disk",
            label: "DISK",
            icon: String.fromCodePoint(0xF02CA),
            ratio: diskVal,
            valueText: Math.round(diskVal * 100) + "%",
            subText: diskSub,
            color: ThemeBackend.mauve
        },
        {
            id: "bat",
            label: "BAT",
            icon: isCharging ? String.fromCodePoint(0xF0084) : String.fromCodePoint(0xF0079),
            ratio: batVal,
            valueText: hasBattery ? (batPct + "%") : "AC",
            subText: isCharging ? "CHG" : "",
            color: ThemeBackend.teal
        },
        {
            id: "gpu0",
            label: "GPU 0",
            icon: String.fromCodePoint(0xF061A),
            ratio: gpu0Val,
            valueText: Math.round(gpu0Val * 100) + "%",
            subText: gpu0Mhz > 0 ? (gpu0Mhz + "MHz") : "UHD",
            color: ThemeBackend.sapphire
        },
        {
            id: "gpu1",
            label: "GPU 1",
            icon: String.fromCodePoint(0xF061A),
            ratio: gpu1Val,
            valueText: Math.round(gpu1Val * 100) + "%",
            subText: gpu1Temp > 0 ? ("3050 · " + gpu1Temp + "°") : "3050",
            color: Qt.lighter(ThemeBackend.mauve, 1.25)
        }
    ]
}
