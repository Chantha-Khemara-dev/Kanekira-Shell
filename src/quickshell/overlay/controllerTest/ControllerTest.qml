pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../"
import "../"

StyledOverlayWidget {
    id: root
    resizable: false

    readonly property int tab: Math.max(0, Math.min(2, Number(root.persistentStateEntry?.tabIndex ?? 0)))
    function setTab(next: int): void {
        OverlayContext.setEntryProp(root.identifier, "tabIndex", next);
    }

    // Controller live state
    property bool connected: false
    property string deviceName: "No controller"
    property string devicePath: ""
    property string imuPath: ""
    property bool hasImu: false
    property bool hasRumble: false
    property bool hasAnalogTriggers: false
    property string detectedLayout: "xbox"
    property string layoutOverride: "auto" // auto | nintendo | xbox | playstation
    readonly property string activeLayout: root.layoutOverride === "auto" ? root.detectedLayout : root.layoutOverride

    property var devices: []
    property var supportedKeys: []
    property var buttons: ({})
    property var testedKeys: ({})

    property real lx: 0
    property real ly: 0
    property real rx: 0
    property real ry: 0
    property real lt: 0
    property real rt: 0
    property int hatX: 0
    property int hatY: 0
    property int hz: 0

    // Battery
    property bool batPresent: false
    property int batPercent: -1
    property string batStatus: ""
    property string batLevel: ""

    // IMU / Gyro
    property real ax: 0
    property real ay: 0
    property real az: 1
    property real gx: 0
    property real gy: 0
    property real gz: 0
    property real pitch: 0
    property real roll: 0
    property real yaw: 0
    property bool calibrating: false

    // Stick circularity & drift tracking (36 angular sectors, 10 deg each)
    property var lSectors: ({})
    property var rSectors: ({})
    property real lMaxMag: 0
    property real rMaxMag: 0
    property string lastEvent: "Press any button or move sticks"

    readonly property int testedCount: {
        let count = 0;
        for (const k of root.supportedKeys) {
            if (root.testedKeys[k]) count++;
        }
        return count;
    }
    readonly property int totalKeys: root.supportedKeys.length
    readonly property bool allKeysTested: root.totalKeys > 0 && root.testedCount >= root.totalKeys

    readonly property real lAvgErr: root.calcCircularityError(root.lSectors)
    readonly property real rAvgErr: root.calcCircularityError(root.rSectors)

    fact: {
        if (!root.connected) return "Disconnected";
        const parts = [root.deviceName];
        if (root.batPresent && root.batPercent >= 0) parts.push(root.batPercent + "%");
        else if (root.batPresent && root.batLevel) parts.push(root.batLevel);
        return parts.join(" · ");
    }
    factColor: root.connected ? (root.allKeysTested ? OverlayLook.colSuccess : OverlayLook.colSubtext) : OverlayLook.colFaint
    titlebarActionSymbol: "refresh"
    titlebarActionTooltip: "Rescan controllers"
    onTitlebarActionClicked: root.sendCmd({ cmd: "rescan" })

    function sendCmd(obj: var): void {
        if (monitorProc.running) {
            monitorProc.write(JSON.stringify(obj) + "\n");
        }
    }

    function resetTests(): void {
        root.testedKeys = ({});
        root.lSectors = ({});
        root.rSectors = ({});
        root.lMaxMag = 0;
        root.rMaxMag = 0;
        root.lastEvent = "Test reset";
        lStickViz.requestPaint();
        rStickViz.requestPaint();
    }

    function clearTrails(): void {
        root.lSectors = ({});
        root.rSectors = ({});
        root.lMaxMag = 0;
        root.rMaxMag = 0;
        lStickViz.requestPaint();
        rStickViz.requestPaint();
    }

    function cycleLayout(): void {
        const order = ["auto", "nintendo", "xbox", "playstation"];
        const idx = order.indexOf(root.layoutOverride);
        root.layoutOverride = order[(idx + 1) % order.length];
    }

    function layoutLabel(): string {
        if (root.layoutOverride === "auto") return "Auto";
        if (root.layoutOverride === "nintendo") return "Switch";
        if (root.layoutOverride === "playstation") return "PS";
        return "Xbox";
    }

    function keyLabel(key: string): string {
        const lay = root.activeLayout;
        if (lay === "nintendo") {
            const m = { south: "B", east: "A", north: "X", west: "Y", l1: "L", r1: "R", l2: "ZL", r2: "ZR", select: "−", start: "+", mode: "⌂", capture: "◎", l3: "L3", r3: "R3" };
            return m[key] ?? key.toUpperCase();
        }
        if (lay === "playstation") {
            const m = { south: "✕", east: "○", north: "△", west: "□", l1: "L1", r1: "R1", l2: "L2", r2: "R2", select: "Create", start: "Opt", mode: "PS", capture: "Pad", l3: "L3", r3: "R3" };
            return m[key] ?? key.toUpperCase();
        }
        const m = { south: "A", east: "B", north: "Y", west: "X", l1: "LB", r1: "RB", l2: "LT", r2: "RT", select: "View", start: "Menu", mode: "Guide", capture: "Share", l3: "L3", r3: "R3" };
        return m[key] ?? key.toUpperCase();
    }

    function faceTint(key: string): color {
        if (root.activeLayout === "playstation") {
            if (key === "south") return "#60a5fa";
            if (key === "east") return "#f87171";
            if (key === "north") return "#4ade80";
            if (key === "west") return "#e879f9";
        }
        if (key === "south") return OverlayLook.colSuccess;
        if (key === "east") return OverlayLook.colError;
        if (key === "north") return OverlayLook.colWarning;
        if (key === "west") return OverlayLook.colPrimary;
        return OverlayLook.colPrimary;
    }

    function recordStickSample(isLeft: bool, x: real, y: real): void {
        const mag = Math.sqrt(x * x + y * y);
        if (mag < 0.25) return;
        const angle = (Math.atan2(y, x) * 180 / Math.PI + 360) % 360;
        const sector = Math.floor(angle / 10);
        const map = isLeft ? root.lSectors : root.rSectors;
        const prev = map[sector] ?? 0;
        if (mag > prev) {
            const next = Object.assign({}, map);
            next[sector] = Math.min(1.42, mag);
            if (isLeft) {
                root.lSectors = next;
                if (mag > root.lMaxMag) root.lMaxMag = mag;
            } else {
                root.rSectors = next;
                if (mag > root.rMaxMag) root.rMaxMag = mag;
            }
        }
    }

    function calcCircularityError(sectors: var): real {
        const vals = Object.values(sectors);
        if (vals.length < 6) return -1;
        let sum = 0;
        for (const v of vals) {
            sum += Math.abs(v - 1.0);
        }
        return (sum / vals.length) * 100.0;
    }

    function isPressed(key: string): bool {
        return root.buttons[key] === true;
    }

    function isTested(key: string): bool {
        return root.testedKeys[key] === true;
    }

    readonly property string scriptPath: (Quickshell.env("XDG_CONFIG_HOME") || ((Quickshell.env("HOME") || "") + "/.config")) + "/quickshell/serpantinum/src/quickshell/overlay/controllerTest/controller_monitor.py"

    Process {
        id: monitorProc
        running: root.visible && !root.dismissing
        stdinEnabled: true
        command: ["python3", "-u", root.scriptPath]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const d = JSON.parse(line);
                    root.devices = d.devices || [];
                    root.connected = d.connected === true;
                    if (!root.connected) {
                        root.deviceName = "No controller";
                        root.devicePath = "";
                        root.imuPath = "";
                        root.hasImu = false;
                        root.hasRumble = false;
                        root.buttons = ({});
                        root.supportedKeys = [];
                        root.lx = 0; root.ly = 0; root.rx = 0; root.ry = 0;
                        root.lt = 0; root.rt = 0; root.hatX = 0; root.hatY = 0;
                        root.hz = 0;
                        root.batPresent = false;
                        root.lastEvent = "Connect a controller via Bluetooth or USB";
                        return;
                    }
                    const prevPath = root.devicePath;
                    root.deviceName = d.name || "Controller";
                    root.devicePath = d.path || "";
                    root.imuPath = d.imuPath || "";
                    root.hasImu = d.hasImu === true;
                    root.hasRumble = d.hasRumble === true;
                    root.hasAnalogTriggers = d.hasAnalogTriggers === true;
                    root.detectedLayout = d.layout || "xbox";
                    root.supportedKeys = d.supportedKeys || [];

                    if (prevPath !== "" && prevPath !== root.devicePath) {
                        root.testedKeys = ({});
                        root.lSectors = ({});
                        root.rSectors = ({});
                    }

                    const btns = d.buttons || ({});
                    root.buttons = btns;
                    let testedChanged = false;
                    let nextTested = null;
                    for (const k of Object.keys(btns)) {
                        if (btns[k] === true && !root.testedKeys[k]) {
                            if (!nextTested) nextTested = Object.assign({}, root.testedKeys);
                            nextTested[k] = true;
                            testedChanged = true;
                        }
                    }
                    if (testedChanged) root.testedKeys = nextTested;

                    root.lx = Number(d.lx ?? 0);
                    root.ly = Number(d.ly ?? 0);
                    root.rx = Number(d.rx ?? 0);
                    root.ry = Number(d.ry ?? 0);
                    root.lt = Number(d.lt ?? 0);
                    root.rt = Number(d.rt ?? 0);
                    root.hatX = Number(d.hatX ?? 0);
                    root.hatY = Number(d.hatY ?? 0);
                    root.hz = Number(d.hz ?? 0);

                    root.recordStickSample(true, root.lx, root.ly);
                    root.recordStickSample(false, root.rx, root.ry);

                    const bat = d.battery || ({});
                    root.batPresent = bat.present === true;
                    root.batPercent = Number(bat.percent ?? -1);
                    root.batStatus = String(bat.status ?? "");
                    root.batLevel = String(bat.level ?? "");

                    const imu = d.imu || ({});
                    root.ax = Number(imu.ax ?? 0);
                    root.ay = Number(imu.ay ?? 0);
                    root.az = Number(imu.az ?? 1);
                    root.gx = Number(imu.gx ?? 0);
                    root.gy = Number(imu.gy ?? 0);
                    root.gz = Number(imu.gz ?? 0);
                    root.pitch = Number(imu.pitch ?? 0);
                    root.roll = Number(imu.roll ?? 0);
                    root.yaw = Number(imu.yaw ?? 0);
                    root.calibrating = imu.calibrating === true;

                    if (d.ev) root.lastEvent = String(d.ev);

                    if (root.tab === 0) {
                        lStickViz.requestPaint();
                        rStickViz.requestPaint();
                    } else if (root.tab === 1) {
                        gyroCanvas.requestPaint();
                    }
                } catch (e) {}
            }
        }
    }

    // Reusable Key Cap
    component KeyCap: Rectangle {
        id: cap
        property string keyId: ""
        property string label: ""
        property bool pressed: false
        property bool tested: false
        property color accent: OverlayLook.colPrimary
        property bool circular: false
        property real fillRatio: -1 // >=0 for analog trigger fill

        radius: cap.circular ? width / 2 : OverlayLook.roundingSmall
        color: cap.pressed
            ? cap.accent
            : cap.tested
                ? OverlayLook.alpha(OverlayLook.colSuccess, 0.16)
                : OverlayLook.colRecessed
        border.width: 1
        border.color: cap.pressed
            ? cap.accent
            : cap.tested
                ? OverlayLook.alpha(OverlayLook.colSuccess, 0.45)
                : OverlayLook.colHairline
        scale: cap.pressed ? 0.94 : 1.0
        clip: true
        Behavior on color { ColorAnimation { duration: 70 } }
        Behavior on scale { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }

        // Analog fill bar for triggers
        Rectangle {
            visible: cap.fillRatio >= 0
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Math.max(0, Math.min(1, cap.fillRatio)) * parent.width
            color: OverlayLook.alpha(cap.accent, cap.pressed ? 0.9 : 0.45)
            radius: cap.radius
        }

        Text {
            anchors.centerIn: parent
            text: cap.label
            color: cap.pressed ? OverlayLook.colOnPrimary : (cap.tested ? OverlayLook.colOnLayer1 : OverlayLook.colSubtext)
            font.family: OverlayLook.fontMain
            font.pixelSize: cap.circular ? OverlayLook.typeBody : OverlayLook.typeMeta
            font.weight: Font.DemiBold
        }

        // Tiny green check dot when tested
        Rectangle {
            visible: cap.tested && !cap.pressed
            width: 5
            height: 5
            radius: 2.5
            color: OverlayLook.colSuccess
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: cap.circular ? 4 : 3
            anchors.rightMargin: cap.circular ? 4 : 3
        }
    }

    // Bidirectional sensor bar for Gyro / Accel
    component AxisBar: RowLayout {
        id: ab
        property string label: "X"
        property real value: 0
        property real maxRange: 250
        property string unit: "°/s"
        property color barColor: OverlayLook.colPrimary

        Layout.fillWidth: true
        spacing: Math.round(8 * root.d)

        Text {
            Layout.preferredWidth: Math.round(24 * root.d)
            text: ab.label
            color: OverlayLook.colSubtext
            font.family: OverlayLook.fontMain
            font.pixelSize: OverlayLook.typeFootnote
            font.weight: Font.DemiBold
        }

        Rectangle {
            Layout.fillWidth: true
            height: Math.round(8 * root.d)
            radius: height / 2
            color: OverlayLook.colRecessed
            clip: true

            // Center zero mark
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: OverlayLook.colHairline
            }

            // Fill from center
            Rectangle {
                readonly property real norm: Math.max(-1, Math.min(1, ab.value / Math.max(0.001, ab.maxRange)))
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                radius: height / 2
                color: ab.barColor
                x: norm >= 0 ? parent.width / 2 : parent.width / 2 + norm * (parent.width / 2)
                width: Math.max(2, Math.abs(norm) * (parent.width / 2))
            }
        }

        Text {
            Layout.preferredWidth: Math.round(62 * root.d)
            horizontalAlignment: Text.AlignRight
            text: (ab.value >= 0 ? "+" : "") + (ab.unit === "g" ? ab.value.toFixed(2) : ab.value.toFixed(1)) + " " + ab.unit
            color: OverlayLook.colOnLayer1
            font.family: OverlayLook.fontNumbers
            font.features: ({ "tnum": 1 })
            font.pixelSize: OverlayLook.typeFootnote
        }
    }

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(448 * root.d)
        implicitHeight: mainCol.implicitHeight

        ColumnLayout {
            id: mainCol
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Math.round(10 * root.d)

            // Tab Switcher
            OverlaySegments {
                Layout.fillWidth: true
                options: [
                    { value: 0, label: "All Keys", glyph: "sports_esports" },
                    { value: 1, label: "Gyro & IMU", glyph: "explore" },
                    { value: 2, label: "Tools", glyph: "tune" }
                ]
                current: root.tab
                onPicked: v => root.setTab(Number(v))
            }

            // Disconnected empty state
            Rectangle {
                visible: !root.connected
                Layout.fillWidth: true
                implicitHeight: Math.round(150 * root.d)
                radius: OverlayLook.roundingNormal
                color: OverlayLook.colRecessed
                border.width: 1
                border.color: OverlayLook.colHairline

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Math.round(8 * root.d)

                    MaterialIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "sports_esports"
                        iconSize: Math.round(34 * root.d)
                        color: OverlayLook.colFaint
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No controller detected"
                        color: OverlayLook.colOnLayer1
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeLabel
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Connect via Bluetooth or USB to test keys & gyro"
                        color: OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeFootnote
                    }
                }
            }

            // ══════════════════════════════════════════════════════════════════
            // TAB 0: ALL KEYS & ANALOG STICKS
            // ══════════════════════════════════════════════════════════════════
            ColumnLayout {
                visible: root.connected && root.tab === 0
                Layout.fillWidth: true
                spacing: Math.round(10 * root.d)

                // Top Shoulders & Triggers Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(6 * root.d)

                    KeyCap {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(28 * root.d)
                        label: root.keyLabel("l2") + (root.hasAnalogTriggers ? (" " + Math.round(root.lt * 100) + "%") : "")
                        pressed: root.isPressed("l2") || root.lt > 0.1
                        tested: root.isTested("l2")
                        fillRatio: root.lt
                    }
                    KeyCap {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(28 * root.d)
                        label: root.keyLabel("l1")
                        pressed: root.isPressed("l1")
                        tested: root.isTested("l1")
                    }
                    Item { Layout.preferredWidth: Math.round(22 * root.d) }
                    KeyCap {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(28 * root.d)
                        label: root.keyLabel("r1")
                        pressed: root.isPressed("r1")
                        tested: root.isTested("r1")
                    }
                    KeyCap {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(28 * root.d)
                        label: root.keyLabel("r2") + (root.hasAnalogTriggers ? (" " + Math.round(root.rt * 100) + "%") : "")
                        pressed: root.isPressed("r2") || root.rt > 0.1
                        tested: root.isTested("r2")
                        fillRatio: root.rt
                    }
                }

                // Main Visual Deck: Left (D-Pad + L-Stick) | Center (Sys + Progress) | Right (Face + R-Stick)
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(10 * root.d)

                    // LEFT COLUMN: D-Pad + Left Stick
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.d)

                        // D-Pad 3x3 cross
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: Math.round(92 * root.d)
                            height: Math.round(92 * root.d)

                            KeyCap {
                                x: Math.round(31 * root.d); y: 0
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                label: "▲"
                                pressed: root.isPressed("dpad_up")
                                tested: root.isTested("dpad_up")
                            }
                            KeyCap {
                                x: Math.round(31 * root.d); y: Math.round(62 * root.d)
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                label: "▼"
                                pressed: root.isPressed("dpad_down")
                                tested: root.isTested("dpad_down")
                            }
                            KeyCap {
                                x: 0; y: Math.round(31 * root.d)
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                label: "◀"
                                pressed: root.isPressed("dpad_left")
                                tested: root.isTested("dpad_left")
                            }
                            KeyCap {
                                x: Math.round(62 * root.d); y: Math.round(31 * root.d)
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                label: "▶"
                                pressed: root.isPressed("dpad_right")
                                tested: root.isTested("dpad_right")
                            }
                            Rectangle {
                                x: Math.round(34 * root.d); y: Math.round(34 * root.d)
                                width: Math.round(24 * root.d); height: Math.round(24 * root.d)
                                radius: 6
                                color: OverlayLook.colRecessed
                            }
                        }

                        // Left Stick Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(126 * root.d)
                            radius: OverlayLook.roundingNormal
                            color: OverlayLook.colRecessed
                            border.width: 1
                            border.color: root.isPressed("l3") ? OverlayLook.colSuccess : OverlayLook.colHairline

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(6 * root.d)
                                spacing: Math.round(4 * root.d)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: root.isPressed("l3") ? "L3 CLICK" : "L Stick"
                                        color: root.isPressed("l3") ? OverlayLook.colSuccess : OverlayLook.colSubtext
                                        font.family: OverlayLook.fontMain
                                        font.pixelSize: OverlayLook.typeFootnote
                                        font.weight: Font.DemiBold
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: root.lx.toFixed(2) + "," + root.ly.toFixed(2)
                                        color: OverlayLook.colFaint
                                        font.family: OverlayLook.fontNumbers
                                        font.features: ({ "tnum": 1 })
                                        font.pixelSize: 10
                                    }
                                }

                                Canvas {
                                    id: lStickViz
                                    Layout.alignment: Qt.AlignHCenter
                                    width: Math.round(92 * root.d)
                                    height: Math.round(92 * root.d)
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const cx = width / 2;
                                        const cy = height / 2;
                                        const r = width / 2 - 6;

                                        // Outer ring
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                        ctx.strokeStyle = root.isPressed("l3") ? String(OverlayLook.colSuccess) : "rgba(255,255,255,0.18)";
                                        ctx.lineWidth = 1.5;
                                        ctx.stroke();

                                        // Deadzone ring
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r * 0.15, 0, Math.PI * 2);
                                        ctx.strokeStyle = "rgba(255,255,255,0.1)";
                                        ctx.lineWidth = 1;
                                        ctx.stroke();

                                        // Crosshair
                                        ctx.beginPath();
                                        ctx.moveTo(cx - r, cy); ctx.lineTo(cx + r, cy);
                                        ctx.moveTo(cx, cy - r); ctx.lineTo(cx, cy + r);
                                        ctx.strokeStyle = "rgba(255,255,255,0.08)";
                                        ctx.stroke();

                                        // Circularity trace polygon
                                        const keys = Object.keys(root.lSectors);
                                        if (keys.length >= 2) {
                                            ctx.beginPath();
                                            let first = true;
                                            for (let s = 0; s < 36; s++) {
                                                const m = root.lSectors[s];
                                                if (m === undefined) continue;
                                                const ang = (s * 10 + 5) * Math.PI / 180;
                                                const px = cx + Math.cos(ang) * Math.min(1.15, m) * r;
                                                const py = cy + Math.sin(ang) * Math.min(1.15, m) * r;
                                                if (first) { ctx.moveTo(px, py); first = false; }
                                                else ctx.lineTo(px, py);
                                            }
                                            ctx.closePath();
                                            ctx.fillStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.18));
                                            ctx.fill();
                                            ctx.strokeStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.7));
                                            ctx.lineWidth = 1.2;
                                            ctx.stroke();
                                        }

                                        // Vector line & thumb dot
                                        const dx = Math.max(-1, Math.min(1, root.lx)) * r;
                                        const dy = Math.max(-1, Math.min(1, root.ly)) * r;
                                        ctx.beginPath();
                                        ctx.moveTo(cx, cy);
                                        ctx.lineTo(cx + dx, cy + dy);
                                        ctx.strokeStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.6));
                                        ctx.lineWidth = 1.5;
                                        ctx.stroke();

                                        ctx.beginPath();
                                        ctx.arc(cx + dx, cy + dy, 5.5, 0, Math.PI * 2);
                                        ctx.fillStyle = root.isPressed("l3") ? String(OverlayLook.colSuccess) : String(OverlayLook.colPrimary);
                                        ctx.fill();
                                        ctx.strokeStyle = "#ffffff";
                                        ctx.lineWidth = 1.5;
                                        ctx.stroke();
                                    }
                                }
                            }
                        }
                    }

                    // CENTER COLUMN: System Buttons + Key Progress + Polling Rate
                    ColumnLayout {
                        Layout.preferredWidth: Math.round(112 * root.d)
                        Layout.alignment: Qt.AlignVCenter
                        spacing: Math.round(8 * root.d)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * root.d)
                            KeyCap {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(26 * root.d)
                                label: root.keyLabel("select")
                                pressed: root.isPressed("select")
                                tested: root.isTested("select")
                            }
                            KeyCap {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(26 * root.d)
                                label: root.keyLabel("start")
                                pressed: root.isPressed("start")
                                tested: root.isTested("start")
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * root.d)
                            KeyCap {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(26 * root.d)
                                label: root.keyLabel("mode")
                                pressed: root.isPressed("mode")
                                tested: root.isTested("mode")
                            }
                            KeyCap {
                                visible: root.supportedKeys.includes("capture")
                                Layout.fillWidth: true
                                implicitHeight: Math.round(26 * root.d)
                                label: root.keyLabel("capture")
                                pressed: root.isPressed("capture")
                                tested: root.isTested("capture")
                            }
                        }

                        // All-Key Progress Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(66 * root.d)
                            radius: OverlayLook.roundingNormal
                            color: root.allKeysTested ? OverlayLook.alpha(OverlayLook.colSuccess, 0.16) : OverlayLook.colRecessed
                            border.width: 1
                            border.color: root.allKeysTested ? OverlayLook.alpha(OverlayLook.colSuccess, 0.5) : OverlayLook.colHairline

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.testedCount + " / " + root.totalKeys
                                    color: root.allKeysTested ? OverlayLook.colSuccess : OverlayLook.colOnLayer1
                                    font.family: OverlayLook.fontNumbers
                                    font.features: ({ "tnum": 1 })
                                    font.pixelSize: Math.round(18 * root.d)
                                    font.weight: Font.Bold
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.allKeysTested ? "ALL KEYS OK!" : "Keys Tested"
                                    color: root.allKeysTested ? OverlayLook.colSuccess : OverlayLook.colSubtext
                                    font.family: OverlayLook.fontMain
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        // Polling rate pill
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(44 * root.d)
                            radius: OverlayLook.roundingSmall
                            color: OverlayLook.colRecessed
                            border.width: 1
                            border.color: OverlayLook.colHairline

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.hz > 0 ? (root.hz + " Hz") : "Idle"
                                    color: root.hz > 0 ? OverlayLook.colPrimary : OverlayLook.colSubtext
                                    font.family: OverlayLook.fontNumbers
                                    font.features: ({ "tnum": 1 })
                                    font.pixelSize: OverlayLook.typeBody
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: root.hz > 0 ? ((1000 / root.hz).toFixed(1) + " ms") : "Polling"
                                    color: OverlayLook.colFaint
                                    font.family: OverlayLook.fontNumbers
                                    font.pixelSize: 10
                                }
                            }
                        }
                    }

                    // RIGHT COLUMN: Face Buttons + Right Stick
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(8 * root.d)

                        // Face Buttons Diamond
                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: Math.round(92 * root.d)
                            height: Math.round(92 * root.d)

                            KeyCap {
                                x: Math.round(31 * root.d); y: 0
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                circular: true
                                label: root.keyLabel("north")
                                accent: root.faceTint("north")
                                pressed: root.isPressed("north")
                                tested: root.isTested("north")
                            }
                            KeyCap {
                                x: Math.round(31 * root.d); y: Math.round(62 * root.d)
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                circular: true
                                label: root.keyLabel("south")
                                accent: root.faceTint("south")
                                pressed: root.isPressed("south")
                                tested: root.isTested("south")
                            }
                            KeyCap {
                                x: 0; y: Math.round(31 * root.d)
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                circular: true
                                label: root.keyLabel("west")
                                accent: root.faceTint("west")
                                pressed: root.isPressed("west")
                                tested: root.isTested("west")
                            }
                            KeyCap {
                                x: Math.round(62 * root.d); y: Math.round(31 * root.d)
                                width: Math.round(30 * root.d); height: Math.round(30 * root.d)
                                circular: true
                                label: root.keyLabel("east")
                                accent: root.faceTint("east")
                                pressed: root.isPressed("east")
                                tested: root.isTested("east")
                            }
                        }

                        // Right Stick Card
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(126 * root.d)
                            radius: OverlayLook.roundingNormal
                            color: OverlayLook.colRecessed
                            border.width: 1
                            border.color: root.isPressed("r3") ? OverlayLook.colSuccess : OverlayLook.colHairline

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Math.round(6 * root.d)
                                spacing: Math.round(4 * root.d)

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: root.isPressed("r3") ? "R3 CLICK" : "R Stick"
                                        color: root.isPressed("r3") ? OverlayLook.colSuccess : OverlayLook.colSubtext
                                        font.family: OverlayLook.fontMain
                                        font.pixelSize: OverlayLook.typeFootnote
                                        font.weight: Font.DemiBold
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: root.rx.toFixed(2) + "," + root.ry.toFixed(2)
                                        color: OverlayLook.colFaint
                                        font.family: OverlayLook.fontNumbers
                                        font.features: ({ "tnum": 1 })
                                        font.pixelSize: 10
                                    }
                                }

                                Canvas {
                                    id: rStickViz
                                    Layout.alignment: Qt.AlignHCenter
                                    width: Math.round(92 * root.d)
                                    height: Math.round(92 * root.d)
                                    onPaint: {
                                        const ctx = getContext("2d");
                                        ctx.clearRect(0, 0, width, height);
                                        const cx = width / 2;
                                        const cy = height / 2;
                                        const r = width / 2 - 6;

                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                        ctx.strokeStyle = root.isPressed("r3") ? String(OverlayLook.colSuccess) : "rgba(255,255,255,0.18)";
                                        ctx.lineWidth = 1.5;
                                        ctx.stroke();

                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r * 0.15, 0, Math.PI * 2);
                                        ctx.strokeStyle = "rgba(255,255,255,0.1)";
                                        ctx.lineWidth = 1;
                                        ctx.stroke();

                                        ctx.beginPath();
                                        ctx.moveTo(cx - r, cy); ctx.lineTo(cx + r, cy);
                                        ctx.moveTo(cx, cy - r); ctx.lineTo(cx, cy + r);
                                        ctx.strokeStyle = "rgba(255,255,255,0.08)";
                                        ctx.stroke();

                                        const keys = Object.keys(root.rSectors);
                                        if (keys.length >= 2) {
                                            ctx.beginPath();
                                            let first = true;
                                            for (let s = 0; s < 36; s++) {
                                                const m = root.rSectors[s];
                                                if (m === undefined) continue;
                                                const ang = (s * 10 + 5) * Math.PI / 180;
                                                const px = cx + Math.cos(ang) * Math.min(1.15, m) * r;
                                                const py = cy + Math.sin(ang) * Math.min(1.15, m) * r;
                                                if (first) { ctx.moveTo(px, py); first = false; }
                                                else ctx.lineTo(px, py);
                                            }
                                            ctx.closePath();
                                            ctx.fillStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.18));
                                            ctx.fill();
                                            ctx.strokeStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.7));
                                            ctx.lineWidth = 1.2;
                                            ctx.stroke();
                                        }

                                        const dx = Math.max(-1, Math.min(1, root.rx)) * r;
                                        const dy = Math.max(-1, Math.min(1, root.ry)) * r;
                                        ctx.beginPath();
                                        ctx.moveTo(cx, cy);
                                        ctx.lineTo(cx + dx, cy + dy);
                                        ctx.strokeStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.6));
                                        ctx.lineWidth = 1.5;
                                        ctx.stroke();

                                        ctx.beginPath();
                                        ctx.arc(cx + dx, cy + dy, 5.5, 0, Math.PI * 2);
                                        ctx.fillStyle = root.isPressed("r3") ? String(OverlayLook.colSuccess) : String(OverlayLook.colPrimary);
                                        ctx.fill();
                                        ctx.strokeStyle = "#ffffff";
                                        ctx.lineWidth = 1.5;
                                        ctx.stroke();
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Bar: Event + Layout + Reset
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(6 * root.d)

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(28 * root.d)
                        radius: OverlayLook.roundingSmall
                        color: OverlayLook.colRecessed

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(8 * root.d)
                            anchors.rightMargin: Math.round(8 * root.d)
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            text: root.lastEvent
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontNumbers
                            font.pixelSize: OverlayLook.typeFootnote
                        }
                    }

                    OverlayButton {
                        size: Math.round(28 * root.d)
                        filled: true
                        label: root.layoutLabel()
                        tip: "Switch button labels (Auto / Switch / Xbox / PS)"
                        onClicked: root.cycleLayout()
                    }

                    OverlayButton {
                        size: Math.round(28 * root.d)
                        filled: true
                        glyph: "restart_alt"
                        label: "Reset"
                        tip: "Reset tested keys & stick trails"
                        onClicked: root.resetTests()
                    }
                }
            }

            // ══════════════════════════════════════════════════════════════════
            // TAB 1: GYROSCOPE & ACCELEROMETER (IMU)
            // ══════════════════════════════════════════════════════════════════
            ColumnLayout {
                visible: root.connected && root.tab === 1
                Layout.fillWidth: true
                spacing: Math.round(10 * root.d)

                Rectangle {
                    visible: !root.hasImu
                    Layout.fillWidth: true
                    implicitHeight: Math.round(140 * root.d)
                    radius: OverlayLook.roundingNormal
                    color: OverlayLook.colRecessed
                    border.width: 1
                    border.color: OverlayLook.colHairline

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: Math.round(6 * root.d)
                        MaterialIcon {
                            Layout.alignment: Qt.AlignHCenter
                            text: "explore_off"
                            iconSize: Math.round(30 * root.d)
                            color: OverlayLook.colFaint
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "No Gyro / IMU sensor on this controller"
                            color: OverlayLook.colOnLayer1
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeBody
                            font.weight: Font.DemiBold
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Switch Pro, DualSense, or DualShock 4 provide IMU data"
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeFootnote
                        }
                    }
                }

                ColumnLayout {
                    visible: root.hasImu
                    Layout.fillWidth: true
                    spacing: Math.round(10 * root.d)

                    // 3D Attitude Box + Pitch/Roll/Yaw Readouts
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(10 * root.d)

                        Rectangle {
                            Layout.preferredWidth: Math.round(164 * root.d)
                            Layout.preferredHeight: Math.round(140 * root.d)
                            radius: OverlayLook.roundingNormal
                            color: OverlayLook.colRecessed
                            border.width: 1
                            border.color: OverlayLook.colHairline

                            Canvas {
                                id: gyroCanvas
                                anchors.fill: parent
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    const cx = width / 2;
                                    const cy = height / 2;

                                    // 3D wireframe controller slab rotated by pitch, roll, yaw
                                    const pr = root.pitch * Math.PI / 180;
                                    const rr = root.roll * Math.PI / 180;
                                    const yr = root.yaw * Math.PI / 180;

                                    const cosP = Math.cos(pr), sinP = Math.sin(pr);
                                    const cosR = Math.cos(rr), sinR = Math.sin(rr);
                                    const cosY = Math.cos(yr), sinY = Math.sin(yr);

                                    function project(x, y, z) {
                                        // Yaw (Z), Pitch (X), Roll (Y)
                                        let x1 = x * cosY - y * sinY;
                                        let y1 = x * sinY + y * cosY;
                                        let z1 = z;

                                        let y2 = y1 * cosP - z1 * sinP;
                                        let z2 = y1 * sinP + z1 * cosP;
                                        let x2 = x1;

                                        let x3 = x2 * cosR + z2 * sinR;
                                        let z3 = -x2 * sinR + z2 * cosR;
                                        let y3 = y2;

                                        const fov = 220;
                                        const scale = fov / (fov + z3 + 110);
                                        return [cx + x3 * scale, cy + y3 * scale, z3];
                                    }

                                    // Reference horizon ring
                                    ctx.beginPath();
                                    ctx.arc(cx, cy, Math.min(cx, cy) - 10, 0, Math.PI * 2);
                                    ctx.strokeStyle = "rgba(255,255,255,0.1)";
                                    ctx.lineWidth = 1;
                                    ctx.stroke();

                                    // 3D box representing controller body (wide X, flat Y/Z)
                                    const w = 52, h = 34, t = 10;
                                    const verts = [
                                        [-w, -h, -t], [w, -h, -t], [w, h, -t], [-w, h, -t],
                                        [-w, -h,  t], [w, -h,  t], [w, h,  t], [-w, h,  t]
                                    ].map(v => project(v[0], v[1], v[2]));

                                    const edges = [
                                        [0,1],[1,2],[2,3],[3,0],
                                        [4,5],[5,6],[6,7],[7,4],
                                        [0,4],[1,5],[2,6],[3,7]
                                    ];

                                    // Top face fill
                                    ctx.beginPath();
                                    ctx.moveTo(verts[4][0], verts[4][1]);
                                    ctx.lineTo(verts[5][0], verts[5][1]);
                                    ctx.lineTo(verts[6][0], verts[6][1]);
                                    ctx.lineTo(verts[7][0], verts[7][1]);
                                    ctx.closePath();
                                    ctx.fillStyle = String(OverlayLook.alpha(OverlayLook.colPrimary, 0.22));
                                    ctx.fill();

                                    // Wireframe edges
                                    ctx.strokeStyle = String(OverlayLook.colPrimary);
                                    ctx.lineWidth = 1.6;
                                    for (const e of edges) {
                                        ctx.beginPath();
                                        ctx.moveTo(verts[e[0]][0], verts[e[0]][1]);
                                        ctx.lineTo(verts[e[1]][0], verts[e[1]][1]);
                                        ctx.stroke();
                                    }

                                    // Forward arrow on top face (pointing to -Y)
                                    const f0 = project(0, 0, t);
                                    const f1 = project(0, -h * 0.9, t);
                                    ctx.beginPath();
                                    ctx.moveTo(f0[0], f0[1]);
                                    ctx.lineTo(f1[0], f1[1]);
                                    ctx.strokeStyle = String(OverlayLook.colSuccess);
                                    ctx.lineWidth = 2.4;
                                    ctx.stroke();

                                    ctx.beginPath();
                                    ctx.arc(f1[0], f1[1], 3.2, 0, Math.PI * 2);
                                    ctx.fillStyle = String(OverlayLook.colSuccess);
                                    ctx.fill();
                                }
                            }
                        }

                        // Orientation Angles + Calibrate Button
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * root.d)

                            Repeater {
                                model: [
                                    { label: "Pitch", val: root.pitch, col: OverlayLook.colPrimary },
                                    { label: "Roll", val: root.roll, col: OverlayLook.colSuccess },
                                    { label: "Yaw", val: root.yaw, col: OverlayLook.colWarning }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Math.round(30 * root.d)
                                    radius: OverlayLook.roundingSmall
                                    color: OverlayLook.colRecessed

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Math.round(10 * root.d)
                                        anchors.rightMargin: Math.round(10 * root.d)
                                        Text {
                                            text: parent.parent.modelData.label
                                            color: OverlayLook.colSubtext
                                            font.family: OverlayLook.fontMain
                                            font.pixelSize: OverlayLook.typeMeta
                                        }
                                        Item { Layout.fillWidth: true }
                                        Text {
                                            readonly property real v: parent.parent.modelData.val
                                            text: (v >= 0 ? "+" : "") + v.toFixed(1) + "°"
                                            color: parent.parent.modelData.col
                                            font.family: OverlayLook.fontNumbers
                                            font.features: ({ "tnum": 1 })
                                            font.pixelSize: OverlayLook.typeBody
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }
                            }

                            OverlayButton {
                                Layout.fillWidth: true
                                size: Math.round(30 * root.d)
                                strong: root.calibrating
                                filled: !root.calibrating
                                glyph: "my_location"
                                label: root.calibrating ? "Calibrating..." : "Recenter / Calibrate"
                                onClicked: root.sendCmd({ cmd: "recenter_gyro" })
                            }
                        }
                    }

                    // Gyroscope Bars (°/s)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: gyroCol.implicitHeight + Math.round(16 * root.d)
                        radius: OverlayLook.roundingNormal
                        color: OverlayLook.colRecessed
                        border.width: 1
                        border.color: OverlayLook.colHairline

                        ColumnLayout {
                            id: gyroCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: Math.round(10 * root.d)
                            spacing: Math.round(5 * root.d)

                            Text {
                                text: "Gyroscope (Angular Velocity)"
                                color: OverlayLook.colOnLayer1
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeMeta
                                font.weight: Font.DemiBold
                            }
                            AxisBar { label: "GX"; value: root.gx; maxRange: 250; unit: "°/s"; barColor: OverlayLook.colPrimary }
                            AxisBar { label: "GY"; value: root.gy; maxRange: 250; unit: "°/s"; barColor: OverlayLook.colSuccess }
                            AxisBar { label: "GZ"; value: root.gz; maxRange: 250; unit: "°/s"; barColor: OverlayLook.colWarning }
                        }
                    }

                    // Accelerometer Bars (g)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: accelCol.implicitHeight + Math.round(16 * root.d)
                        radius: OverlayLook.roundingNormal
                        color: OverlayLook.colRecessed
                        border.width: 1
                        border.color: OverlayLook.colHairline

                        ColumnLayout {
                            id: accelCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.margins: Math.round(10 * root.d)
                            spacing: Math.round(5 * root.d)

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Accelerometer"
                                    color: OverlayLook.colOnLayer1
                                    font.family: OverlayLook.fontMain
                                    font.pixelSize: OverlayLook.typeMeta
                                    font.weight: Font.DemiBold
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    readonly property real gMag: Math.sqrt(root.ax * root.ax + root.ay * root.ay + root.az * root.az)
                                    text: "|G| " + gMag.toFixed(2) + " g"
                                    color: OverlayLook.colSubtext
                                    font.family: OverlayLook.fontNumbers
                                    font.features: ({ "tnum": 1 })
                                    font.pixelSize: OverlayLook.typeFootnote
                                }
                            }
                            AxisBar { label: "AX"; value: root.ax; maxRange: 2.0; unit: "g"; barColor: OverlayLook.colPrimary }
                            AxisBar { label: "AY"; value: root.ay; maxRange: 2.0; unit: "g"; barColor: OverlayLook.colSuccess }
                            AxisBar { label: "AZ"; value: root.az; maxRange: 2.0; unit: "g"; barColor: OverlayLook.colWarning }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════════════════════════
            // TAB 2: TOOLS (RUMBLE, DRIFT/CIRCULARITY, DEVICE INFO)
            // ══════════════════════════════════════════════════════════════════
            ColumnLayout {
                visible: root.connected && root.tab === 2
                Layout.fillWidth: true
                spacing: Math.round(10 * root.d)

                // Rumble / Vibration Test
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: rumbleCol.implicitHeight + Math.round(16 * root.d)
                    radius: OverlayLook.roundingNormal
                    color: OverlayLook.colRecessed
                    border.width: 1
                    border.color: OverlayLook.colHairline

                    ColumnLayout {
                        id: rumbleCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Math.round(10 * root.d)
                        spacing: Math.round(8 * root.d)

                        RowLayout {
                            Layout.fillWidth: true
                            MaterialIcon { text: "vibration"; iconSize: 16; color: OverlayLook.colPrimary }
                            Text {
                                text: "Rumble / Vibration Test"
                                color: OverlayLook.colOnLayer1
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeMeta
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.hasRumble ? "Supported" : "Unavailable"
                                color: root.hasRumble ? OverlayLook.colSuccess : OverlayLook.colFaint
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeFootnote
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(6 * root.d)

                            OverlayButton {
                                Layout.fillWidth: true
                                size: Math.round(30 * root.d)
                                filled: true
                                enabled: root.hasRumble
                                label: "Light"
                                onClicked: root.sendCmd({ cmd: "rumble", strong: 0.2, weak: 0.55, ms: 300 })
                            }
                            OverlayButton {
                                Layout.fillWidth: true
                                size: Math.round(30 * root.d)
                                filled: true
                                enabled: root.hasRumble
                                label: "Strong"
                                onClicked: root.sendCmd({ cmd: "rumble", strong: 0.95, weak: 0.2, ms: 400 })
                            }
                            OverlayButton {
                                Layout.fillWidth: true
                                size: Math.round(30 * root.d)
                                filled: true
                                enabled: root.hasRumble
                                label: "Dual Max"
                                onClicked: root.sendCmd({ cmd: "rumble", strong: 1.0, weak: 1.0, ms: 600 })
                            }
                        }
                    }
                }

                // Stick Drift & Circularity Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: driftCol.implicitHeight + Math.round(16 * root.d)
                    radius: OverlayLook.roundingNormal
                    color: OverlayLook.colRecessed
                    border.width: 1
                    border.color: OverlayLook.colHairline

                    ColumnLayout {
                        id: driftCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Math.round(10 * root.d)
                        spacing: Math.round(8 * root.d)

                        RowLayout {
                            Layout.fillWidth: true
                            MaterialIcon { text: "adjust"; iconSize: 16; color: OverlayLook.colPrimary }
                            Text {
                                text: "Stick Drift & Circularity"
                                color: OverlayLook.colOnLayer1
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeMeta
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            OverlayButton {
                                size: Math.round(24 * root.d)
                                filled: true
                                label: "Clear"
                                onClicked: root.clearTrails()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Math.round(8 * root.d)

                            // Left Stick Stats
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(62 * root.d)
                                radius: OverlayLook.roundingSmall
                                color: OverlayLook.alpha(OverlayLook.colMantle, 0.5)
                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(8 * root.d)
                                    spacing: 2
                                    Text {
                                        text: "Left Stick"
                                        color: OverlayLook.colSubtext
                                        font.family: OverlayLook.fontMain
                                        font.pixelSize: OverlayLook.typeFootnote
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        readonly property real dMag: Math.sqrt(root.lx * root.lx + root.ly * root.ly)
                                        text: "Offset: " + (dMag * 100).toFixed(1) + "%"
                                        color: dMag > 0.12 ? OverlayLook.colWarning : OverlayLook.colSuccess
                                        font.family: OverlayLook.fontNumbers
                                        font.pixelSize: OverlayLook.typeFootnote
                                    }
                                    Text {
                                        text: root.lAvgErr >= 0 ? ("Avg Err: " + root.lAvgErr.toFixed(1) + "%") : "Spin full circle"
                                        color: OverlayLook.colOnLayer1
                                        font.family: OverlayLook.fontNumbers
                                        font.pixelSize: OverlayLook.typeFootnote
                                    }
                                }
                            }

                            // Right Stick Stats
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(62 * root.d)
                                radius: OverlayLook.roundingSmall
                                color: OverlayLook.alpha(OverlayLook.colMantle, 0.5)
                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: Math.round(8 * root.d)
                                    spacing: 2
                                    Text {
                                        text: "Right Stick"
                                        color: OverlayLook.colSubtext
                                        font.family: OverlayLook.fontMain
                                        font.pixelSize: OverlayLook.typeFootnote
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        readonly property real dMag: Math.sqrt(root.rx * root.rx + root.ry * root.ry)
                                        text: "Offset: " + (dMag * 100).toFixed(1) + "%"
                                        color: dMag > 0.12 ? OverlayLook.colWarning : OverlayLook.colSuccess
                                        font.family: OverlayLook.fontNumbers
                                        font.pixelSize: OverlayLook.typeFootnote
                                    }
                                    Text {
                                        text: root.rAvgErr >= 0 ? ("Avg Err: " + root.rAvgErr.toFixed(1) + "%") : "Spin full circle"
                                        color: OverlayLook.colOnLayer1
                                        font.family: OverlayLook.fontNumbers
                                        font.pixelSize: OverlayLook.typeFootnote
                                    }
                                }
                            }
                        }
                    }
                }

                // Device Selector & Hardware Info
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: infoCol.implicitHeight + Math.round(16 * root.d)
                    radius: OverlayLook.roundingNormal
                    color: OverlayLook.colRecessed
                    border.width: 1
                    border.color: OverlayLook.colHairline

                    ColumnLayout {
                        id: infoCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: Math.round(10 * root.d)
                        spacing: Math.round(6 * root.d)

                        RowLayout {
                            Layout.fillWidth: true
                            MaterialIcon { text: "memory"; iconSize: 16; color: OverlayLook.colPrimary }
                            Text {
                                text: "Connected Controller"
                                color: OverlayLook.colOnLayer1
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeMeta
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.devices.length + " found"
                                color: OverlayLook.colFaint
                                font.family: OverlayLook.fontMain
                                font.pixelSize: OverlayLook.typeFootnote
                            }
                        }

                        // Switchable device pills
                        Repeater {
                            model: root.devices
                            delegate: OverlayButton {
                                required property var modelData
                                Layout.fillWidth: true
                                size: Math.round(28 * root.d)
                                toggled: modelData.path === root.devicePath
                                filled: modelData.path !== root.devicePath
                                glyph: "sports_esports"
                                label: modelData.name + " (" + modelData.path.replace("/dev/input/", "") + ")"
                                onClicked: root.sendCmd({ cmd: "select", path: modelData.path })
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: "IMU: " + (root.hasImu ? root.imuPath.replace("/dev/input/", "") : "None")
                                + "  ·  Keys: " + root.totalKeys
                                + "  ·  Triggers: " + (root.hasAnalogTriggers ? "Analog" : "Digital")
                                + (root.batPresent ? ("  ·  Battery: " + (root.batPercent >= 0 ? root.batPercent + "%" : root.batLevel) + (root.batStatus ? " (" + root.batStatus + ")" : "")) : "")
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontNumbers
                            font.pixelSize: OverlayLook.typeFootnote
                        }
                    }
                }
            }
        }
    }
}
