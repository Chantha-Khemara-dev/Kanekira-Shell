pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: controller

    property bool isVisible: false
    property bool isHovered: false
    property var screen: null
    property bool initialized: false

    property bool connected: false
    property string deviceName: "AirPods"
    property string modelSlug: "pro"
    property string listeningMode: "off"

    property bool hasAnc: true
    property bool hasTransparency: true
    property bool hasAdaptive: false
    property bool hasCaseBattery: true

    property int leftBattery: -1
    property int rightBattery: -1
    property int caseBattery: -1
    property bool leftCharging: false
    property bool rightCharging: false
    property bool caseCharging: false
    property bool caseLidOpen: false

    function normalizeMode(m) {
        if (!m) return "off";
        let s = String(m).toLowerCase();
        if (s === "noise_cancellation" || s === "anc") return "anc";
        if (s === "transparency") return "transparency";
        if (s === "adaptive") return "adaptive";
        return "off";
    }

    function applyState(d) {
        if (!d) return;
        if (d.connected !== undefined) controller.connected = Boolean(d.connected);
        if (d.name) controller.deviceName = String(d.name);
        if (d.case_lid_open !== undefined) controller.caseLidOpen = Boolean(d.case_lid_open);

        if (d.capabilities) {
            let cap = d.capabilities;
            if (cap.model) controller.modelSlug = String(cap.model);
            if (cap.has_anc !== undefined) controller.hasAnc = Boolean(cap.has_anc);
            if (cap.has_transparency !== undefined) controller.hasTransparency = Boolean(cap.has_transparency);
            if (cap.has_adaptive !== undefined) controller.hasAdaptive = Boolean(cap.has_adaptive);
            if (cap.has_case_battery !== undefined) controller.hasCaseBattery = Boolean(cap.has_case_battery);
        }

        if (d.battery) {
            let b = d.battery;
            controller.leftBattery = (b.left !== undefined && b.left !== null) ? Number(b.left) : -1;
            controller.rightBattery = (b.right !== undefined && b.right !== null) ? Number(b.right) : -1;
            controller.caseBattery = (b.case !== undefined && b.case !== null) ? Number(b.case) : -1;
            controller.leftCharging = Boolean(b.left_charging);
            controller.rightCharging = Boolean(b.right_charging);
            controller.caseCharging = Boolean(b.case_charging);
        }

        if (d.settings && d.settings.mode !== undefined) {
            controller.listeningMode = controller.normalizeMode(d.settings.mode);
        }
        controller.initialized = true;
    }

    function handleWatchLine(line) {
        let trimmed = (line || "").trim();
        if (trimmed === "") return;
        let obj;
        try {
            obj = JSON.parse(trimmed);
        } catch (e) {
            return;
        }
        if (!obj) return;

        if (obj.kind === "state" && obj.data) {
            controller.applyState(obj.data);
            return;
        }

        if (obj.kind === "event" && obj.data) {
            let d = obj.data;
            let ev = String(d.event || "").toLowerCase();
            if (ev === "show_popup") {
                controller.refreshStatus();
                controller.showPopup();
            } else if (ev === "connected") {
                controller.connected = true;
                if (d.name) controller.deviceName = String(d.name);
                controller.refreshStatus();
                controller.showPopup();
            } else if (ev === "disconnected") {
                controller.connected = false;
                controller.hidePopup();
            } else if (ev === "case_lid") {
                let open = (d.open !== undefined) ? Boolean(d.open)
                    : ((d.lid_open !== undefined) ? Boolean(d.lid_open) : Boolean(d.case_lid_open));
                controller.caseLidOpen = open;
                if (open) {
                    controller.refreshStatus();
                    controller.showPopup();
                }
            } else if (ev === "mode") {
                if (d.mode !== undefined) controller.listeningMode = controller.normalizeMode(d.mode);
                controller.showPopup();
            } else if (ev === "battery") {
                if (d.left !== undefined) controller.leftBattery = d.left === null ? -1 : Number(d.left);
                if (d.right !== undefined) controller.rightBattery = d.right === null ? -1 : Number(d.right);
                if (d.case !== undefined) controller.caseBattery = d.case === null ? -1 : Number(d.case);
                if (d.left_charging !== undefined) controller.leftCharging = Boolean(d.left_charging);
                if (d.right_charging !== undefined) controller.rightCharging = Boolean(d.right_charging);
                if (d.case_charging !== undefined) controller.caseCharging = Boolean(d.case_charging);
            } else if (ev === "settings_changed" || ev === "in_ear" || ev === "conv_awareness") {
                controller.refreshStatus();
            }
        }
    }

    function refreshStatus() {
        if (!statusProc.running) {
            statusProc.running = true;
        }
    }

    function showPopup() {
        if (typeof OsdController !== "undefined" && OsdController.screen) {
            controller.screen = OsdController.screen;
        }
        controller.isHovered = false;
        controller.isVisible = true;
        hideTimer.restart();
    }

    function hidePopup() {
        hideTimer.stop();
        controller.isHovered = false;
        controller.isVisible = false;
    }

    function cancelHide() {
        hideTimer.stop();
    }

    function requestHide() {
        if (!controller.isHovered && controller.isVisible) {
            hideTimer.restart();
        }
    }

    function setMode(modeSlug) {
        let m = controller.normalizeMode(modeSlug);
        controller.listeningMode = m;
        Quickshell.execDetached(["podctl", "mode", m]);
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        interval: 6500
        repeat: false
        onTriggered: {
            if (!controller.isHovered) {
                controller.isVisible = false;
            }
        }
    }

    Timer {
        id: watchRetryTimer
        interval: 3000
        repeat: false
        onTriggered: {
            if (!watchProc.running) watchProc.running = true;
        }
    }

    Process {
        id: watchProc
        running: true
        command: ["podctl", "watch", "--json"]
        stdout: SplitParser {
            onRead: line => controller.handleWatchLine(line)
        }
        onExited: watchRetryTimer.restart()
    }

    Process {
        id: statusProc
        command: ["podctl", "status", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                let raw = this.text.trim();
                if (raw === "") return;
                try {
                    let obj = JSON.parse(raw);
                    if (obj && obj.data) controller.applyState(obj.data);
                } catch (e) {}
            }
        }
    }

    IpcHandler {
        target: "airpods"

        function show(): void {
            controller.refreshStatus();
            controller.showPopup();
        }

        function hide(): void {
            controller.hidePopup();
        }

        function toggle(): void {
            if (controller.isVisible) controller.hidePopup();
            else {
                controller.refreshStatus();
                controller.showPopup();
            }
        }
    }
}
