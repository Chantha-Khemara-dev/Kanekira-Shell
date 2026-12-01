pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.shared.overlay

// Win+G tool: verify every input of a game controller without leaving the game.
StyledOverlayWidget {
    id: root
    resizable: false
    title: "Controller test"
    fact: root.connected ? root.deviceName : "No controller"
    factColor: root.connected ? OverlayLook.colSuccess : OverlayLook.colSubtext
    titlebarActionSymbol: root.connected ? "vibration" : ""
    titlebarActionTooltip: "Test rumble"
    onTitlebarActionClicked: {
        rumbleProc.running = false;
        rumbleProc.running = true;
    }

    property bool connected: false
    property string deviceName: "No controller detected"
    property string devicePath: "/dev/input/js*"
    property string testMode: "overview"
    property string lastEvent: "Press a button or move a stick"
    property string rumbleStatus: ""
    property real lx: 0.0
    property real ly: 0.0
    property real rx: 0.0
    property real ry: 0.0
    property real l2: 0.0
    property real r2: 0.0
    property int hatX: 0
    property int hatY: 0
    property var buttons: ({})
    property var testedKeys: ({})
    property var keyHitCounts: ({})

    readonly property var testAllItems: [
        { id: "btn_0",  label: "A" }, { id: "btn_1",  label: "B" },
        { id: "btn_2",  label: "X" }, { id: "btn_3",  label: "Y" },
        { id: "btn_4",  label: "L1" }, { id: "btn_5",  label: "R1" },
        { id: "ax_l2",  label: "L2" }, { id: "ax_r2",  label: "R2" },
        { id: "hat_up", label: "D-Up" }, { id: "hat_dn", label: "D-Down" },
        { id: "hat_lt", label: "D-Left" }, { id: "hat_rt", label: "D-Right" },
        { id: "btn_6",  label: "SEL" }, { id: "btn_7",  label: "STA" },
        { id: "btn_9",  label: "L3" }, { id: "btn_10", label: "R3" },
        { id: "ax_ls",  label: "LS move" }, { id: "ax_rs", label: "RS move" }
    ]
    readonly property int testedCount: {
        let c = 0;
        for (const item of root.testAllItems) if (root.testedKeys[item.id]) c++;
        return c;
    }
    readonly property var activePressedLabels: {
        const map = { "0": "A", "1": "B", "2": "X", "3": "Y", "4": "L1", "5": "R1",
            "6": "SEL", "7": "STA", "8": "HOME", "9": "L3", "10": "R3",
            "11": "D-Up", "12": "D-Down", "13": "D-Left", "14": "D-Right" };
        let list = [];
        for (const k in root.buttons) if (root.buttons[k]) list.push(map[k] || ("Btn " + k));
        if (root.hatY < 0 && !root.buttons["11"]) list.push("D-Up");
        if (root.hatY > 0 && !root.buttons["12"]) list.push("D-Down");
        if (root.hatX < 0 && !root.buttons["13"]) list.push("D-Left");
        if (root.hatX > 0 && !root.buttons["14"]) list.push("D-Right");
        if (root.l2 > 0.25) list.push("L2 " + Math.round(root.l2 * 100) + "%");
        if (root.r2 > 0.25) list.push("R2 " + Math.round(root.r2 * 100) + "%");
        return list;
    }

    function markTested(id: string, countHit: bool): void {
        if (!root.testedKeys[id]) {
            const next = Object.assign({}, root.testedKeys);
            next[id] = true;
            root.testedKeys = next;
        }
        if (countHit) {
            const counts = Object.assign({}, root.keyHitCounts);
            counts[id] = (counts[id] || 0) + 1;
            root.keyHitCounts = counts;
        }
    }
    function resetTestStats(): void {
        root.testedKeys = ({});
        root.keyHitCounts = ({});
        root.lastEvent = "Checklist reset";
    }

    Process {
        id: rumbleProc
        running: false
        command: ["python3", "-c", `
import glob, os, struct, fcntl, time
EVIOCSFF = 0x40304580
EV_FF = 0x15
FF_RUMBLE = 0x50
done = False
for ev in sorted(glob.glob("/dev/input/event*")):
    try:
        fd = os.open(ev, os.O_RDWR)
        effect = struct.pack("HhHHHHHHIHH28x", FF_RUMBLE, -1, 0, 0, 0, 350, 0, 0, 0, 0x9000, 0x9000)
        res = bytearray(effect)
        fcntl.ioctl(fd, EVIOCSFF, res)
        eff_id = struct.unpack("Hh", res[:4])[1]
        os.write(fd, struct.pack("llHHi", 0, 0, EV_FF, eff_id, 1))
        time.sleep(0.35)
        os.write(fd, struct.pack("llHHi", 0, 0, EV_FF, eff_id, 0))
        os.close(fd)
        done = True
        break
    except Exception:
        pass
print("OK" if done else "UNSUPPORTED")
`]
        stdout: SplitParser {
            onRead: line => {
                root.rumbleStatus = line.trim() === "OK" ? "Rumble sent!" : "No rumble motor";
                rumbleClearTimer.restart();
            }
        }
    }
    Timer {
        id: rumbleClearTimer
        interval: 2200
        onTriggered: root.rumbleStatus = ""
    }

    Process {
        id: jsReader
        running: true
        command: ["python3", "-u", "-c", `
import os, glob, struct, json, time, fcntl
JS_BUTTON = 0x01
JS_AXIS = 0x02
JS_INIT = 0x80
JSIOCGNAME = 0x80806a13
while True:
    devs = sorted(glob.glob("/dev/input/js*"))
    if not devs:
        print(json.dumps({"connected": False}), flush=True)
        time.sleep(0.8)
        continue
    dev = devs[0]
    try:
        fd = os.open(dev, os.O_RDONLY)
        buf = bytearray(128)
        fcntl.ioctl(fd, JSIOCGNAME, buf)
        name = buf.split(b"\\x00", 1)[0].decode("utf-8", "ignore") or "Controller"
        axes = [0.0] * 8
        btns = {}
        print(json.dumps({"connected": True, "dev": dev, "name": name, "axes": axes, "btns": btns, "ev": "Connected"}), flush=True)
        while True:
            raw = os.read(fd, 8)
            if len(raw) < 8:
                break
            _, val, etype, num = struct.unpack("IhBB", raw)
            is_init = bool(etype & JS_INIT)
            etype &= ~JS_INIT
            ev = ""
            if etype == JS_AXIS and num < 8:
                axes[num] = round(val / 32767.0, 3)
                if not is_init:
                    ev = "Axis %d: %+.2f" % (num, axes[num])
            elif etype == JS_BUTTON:
                btns[str(num)] = (val == 1)
                if not is_init:
                    ev = "Button %d %s" % (num, "DOWN" if val == 1 else "UP")
            print(json.dumps({"connected": True, "dev": dev, "name": name, "axes": axes, "btns": btns, "ev": ev}), flush=True)
    except Exception:
        print(json.dumps({"connected": False}), flush=True)
        time.sleep(0.8)
`]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const d = JSON.parse(line);
                    root.connected = d.connected === true;
                    if (!root.connected) {
                        root.deviceName = "No controller detected";
                        root.devicePath = "/dev/input/js*";
                        root.lx = 0; root.ly = 0; root.rx = 0; root.ry = 0;
                        root.l2 = 0; root.r2 = 0; root.hatX = 0; root.hatY = 0;
                        root.buttons = ({});
                        root.lastEvent = "Connect via USB or Bluetooth";
                        return;
                    }
                    const prevBtns = root.buttons;
                    const prevHatX = root.hatX, prevHatY = root.hatY;
                    const prevL2 = root.l2, prevR2 = root.r2;
                    root.deviceName = d.name || "Controller";
                    root.devicePath = d.dev || "/dev/input/js0";
                    const a = d.axes || [];
                    root.lx = a[0] ?? 0; root.ly = a[1] ?? 0;
                    root.l2 = Math.max(0, Math.min(1, ((a[2] ?? -1) + 1) / 2));
                    root.rx = a[3] ?? 0; root.ry = a[4] ?? 0;
                    root.r2 = Math.max(0, Math.min(1, ((a[5] ?? -1) + 1) / 2));
                    root.hatX = Math.round(a[6] ?? 0); root.hatY = Math.round(a[7] ?? 0);
                    root.buttons = d.btns || ({});
                    if (d.ev && d.ev.length > 0) root.lastEvent = d.ev;

                    for (const k in root.buttons)
                        if (root.buttons[k]) root.markTested("btn_" + k, !prevBtns[k]);
                    if (root.l2 > 0.35) root.markTested("ax_l2", prevL2 <= 0.35);
                    if (root.r2 > 0.35) root.markTested("ax_r2", prevR2 <= 0.35);
                    if (root.hatY < 0 || root.buttons["11"]) root.markTested("hat_up", prevHatY >= 0 && !prevBtns["11"]);
                    if (root.hatY > 0 || root.buttons["12"]) root.markTested("hat_dn", prevHatY <= 0 && !prevBtns["12"]);
                    if (root.hatX < 0 || root.buttons["13"]) root.markTested("hat_lt", prevHatX >= 0 && !prevBtns["13"]);
                    if (root.hatX > 0 || root.buttons["14"]) root.markTested("hat_rt", prevHatX <= 0 && !prevBtns["14"]);
                    if (Math.hypot(root.lx, root.ly) > 0.45) root.markTested("ax_ls", false);
                    if (Math.hypot(root.rx, root.ry) > 0.45) root.markTested("ax_rs", false);
                } catch (e) {}
            }
        }
    }

    component Card: Rectangle {
        id: card
        radius: 10
        color: Qt.alpha(OverlayLook.colLayer2, 0.55)
        border.width: 1
        border.color: OverlayLook.colHairline
    }

    component PadButton: Rectangle {
        id: pad
        property string label: ""
        property bool active: false
        property color tint: OverlayLook.colPrimary
        property int bw: 30
        property int bh: 24
        implicitWidth: bw
        implicitHeight: bh
        radius: 8
        color: pad.active ? pad.tint : Qt.alpha(OverlayLook.colLayer2Hover, 0.6)
        border.width: 1
        border.color: pad.active ? pad.tint : OverlayLook.colHairline
        Behavior on color { ColorAnimation { duration: 90 } }
        Text {
            anchors.centerIn: parent
            text: pad.label
            font.family: OverlayLook.fontMain
            font.pixelSize: 10
            font.bold: true
            color: pad.active ? OverlayLook.colOnPrimary : OverlayLook.colOnLayer1
        }
    }

    component Stick: Card {
        id: stick
        property string label: "Left"
        property real axisX: 0
        property real axisY: 0
        property bool clicked: false
        Layout.fillWidth: true
        implicitHeight: Math.round(126 * root.d)
        Item {
            anchors.fill: parent
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(84 * root.d); height: width; radius: width / 2
                color: Qt.alpha(OverlayLook.colRecessed, 0.8)
                border.width: 1
                border.color: stick.clicked ? OverlayLook.colSuccess : OverlayLook.colPrimary
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.round(70 * root.d); height: 1
                color: Qt.alpha(OverlayLook.colOnLayer1, 0.16)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 1; height: Math.round(70 * root.d)
                color: Qt.alpha(OverlayLook.colOnLayer1, 0.16)
            }
            Rectangle {
                width: 14; height: 14; radius: 7
                color: stick.clicked ? OverlayLook.colSuccess
                    : (Math.abs(stick.axisX) > 0.08 || Math.abs(stick.axisY) > 0.08) ? OverlayLook.colPrimary : OverlayLook.colSubtext
                x: parent.width / 2 - width / 2 + stick.axisX * (Math.round(84 * root.d) / 2 - 8)
                y: parent.height / 2 - height / 2 + stick.axisY * (Math.round(84 * root.d) / 2 - 8)
            }
            Column {
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    text: stick.label
                    font.family: OverlayLook.fontMain
                    font.pixelSize: 10
                    font.bold: true
                    color: OverlayLook.colOnLayer1
                }
                Text {
                    text: stick.axisX.toFixed(2) + ", " + stick.axisY.toFixed(2)
                    font.family: OverlayLook.fontNumbers
                    font.pixelSize: 9
                    color: OverlayLook.colSubtext
                }
                Text {
                    text: "Drift " + (Math.hypot(stick.axisX, stick.axisY) * 100).toFixed(1) + "%"
                    font.family: OverlayLook.fontNumbers
                    font.pixelSize: 9
                    color: Math.hypot(stick.axisX, stick.axisY) > 0.12 ? OverlayLook.colError : OverlayLook.colFaint
                }
            }
        }
    }

    contentItem: Item {
        implicitWidth: Math.round(420 * root.d)
        implicitHeight: Math.round(410 * root.d)

        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            // Mode switcher
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { id: "overview", label: "Overview" },
                        { id: "testAll", label: "Test all (" + root.testedCount + "/" + root.testAllItems.length + ")" },
                        { id: "groups", label: "Group keys" }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: root.testMode === modelData.id
                        Layout.fillWidth: true
                        height: 28
                        radius: 8
                        color: selected ? Qt.alpha(OverlayLook.colPrimary, 0.22) : Qt.alpha(OverlayLook.colLayer2Hover, 0.5)
                        border.width: 1
                        border.color: selected ? OverlayLook.colPrimary : OverlayLook.colHairline
                        Text {
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: OverlayLook.fontMain
                            font.pixelSize: 10
                            font.bold: selected
                            color: selected ? OverlayLook.colPrimary : OverlayLook.colOnLayer1
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.testMode = modelData.id
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.rumbleStatus !== "" ? root.rumbleStatus : root.lastEvent
                font.family: OverlayLook.fontNumbers
                font.pixelSize: 9
                color: root.rumbleStatus !== "" ? OverlayLook.colPrimary : OverlayLook.colFaint
            }

            // Overview
            ColumnLayout {
                visible: root.testMode === "overview"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Card {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(58 * root.d)
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 10
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                PadButton { label: "L1"; bh: 20; active: !!root.buttons["4"] }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "L2 " + Math.round(root.l2 * 100) + "%"
                                    font.family: OverlayLook.fontNumbers
                                    font.pixelSize: 10
                                    color: OverlayLook.colSubtext
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3
                                color: OverlayLook.colRecessed
                                Rectangle {
                                    width: parent.width * root.l2; height: parent.height; radius: 3
                                    color: OverlayLook.colPrimary
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "R2 " + Math.round(root.r2 * 100) + "%"
                                    font.family: OverlayLook.fontNumbers
                                    font.pixelSize: 10
                                    color: OverlayLook.colSubtext
                                }
                                Item { Layout.fillWidth: true }
                                PadButton { label: "R1"; bh: 20; active: !!root.buttons["5"] }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 6; radius: 3
                                color: OverlayLook.colRecessed
                                Rectangle {
                                    width: parent.width * root.r2; height: parent.height; radius: 3
                                    color: OverlayLook.colPrimary
                                }
                            }
                        }
                    }
                }

                Card {
                    Layout.fillWidth: true
                    implicitHeight: Math.round(104 * root.d)
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8
                        Grid {
                            columns: 3; rowSpacing: 2; columnSpacing: 2
                            Item { width: 26; height: 22 }
                            PadButton { label: "▲"; bw: 26; bh: 22; tint: OverlayLook.colSuccess; active: root.hatY < 0 || !!root.buttons["11"] }
                            Item { width: 26; height: 22 }
                            PadButton { label: "◀"; bw: 26; bh: 22; tint: OverlayLook.colSuccess; active: root.hatX < 0 || !!root.buttons["13"] }
                            PadButton { label: "•"; bw: 26; bh: 22 }
                            PadButton { label: "▶"; bw: 26; bh: 22; tint: OverlayLook.colSuccess; active: root.hatX > 0 || !!root.buttons["14"] }
                            Item { width: 26; height: 22 }
                            PadButton { label: "▼"; bw: 26; bh: 22; tint: OverlayLook.colSuccess; active: root.hatY > 0 || !!root.buttons["12"] }
                            Item { width: 26; height: 22 }
                        }
                        Item { Layout.fillWidth: true }
                        ColumnLayout {
                            spacing: 4
                            Row {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 4
                                PadButton { label: "SEL"; bw: 32; bh: 20; active: !!root.buttons["6"] }
                                PadButton { label: "STA"; bw: 32; bh: 20; active: !!root.buttons["7"] }
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: root.activePressedLabels.length > 0 ? root.activePressedLabels.join(" + ") : "Idle"
                                font.family: OverlayLook.fontNumbers
                                font.pixelSize: 10
                                color: root.activePressedLabels.length > 0 ? OverlayLook.colSuccess : OverlayLook.colFaint
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Grid {
                            columns: 3; rowSpacing: 2; columnSpacing: 2
                            Item { width: 28; height: 22 }
                            PadButton { label: "Y"; bw: 28; bh: 22; active: !!root.buttons["3"] }
                            Item { width: 28; height: 22 }
                            PadButton { label: "X"; bw: 28; bh: 22; active: !!root.buttons["2"] }
                            Item { width: 28; height: 22 }
                            PadButton { label: "B"; bw: 28; bh: 22; active: !!root.buttons["1"] }
                            Item { width: 28; height: 22 }
                            PadButton { label: "A"; bw: 28; bh: 22; active: !!root.buttons["0"] }
                            Item { width: 28; height: 22 }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Stick { label: "Left stick"; axisX: root.lx; axisY: root.ly; clicked: !!root.buttons["9"] }
                    Stick { label: "Right stick"; axisX: root.rx; axisY: root.ry; clicked: !!root.buttons["10"] }
                }
            }

            // Test all
            Card {
                visible: root.testMode === "testAll"
                Layout.fillWidth: true
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.testedCount === root.testAllItems.length ? "All inputs verified!" : "Press & move every control"
                            font.family: OverlayLook.fontMain
                            font.pixelSize: 11
                            font.bold: true
                            color: root.testedCount === root.testAllItems.length ? OverlayLook.colSuccess : OverlayLook.colOnLayer1
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: Math.round(root.testedCount / root.testAllItems.length * 100) + "%"
                            font.family: OverlayLook.fontNumbers
                            font.pixelSize: 11
                            font.bold: true
                            color: OverlayLook.colPrimary
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true; height: 7; radius: 4
                        color: OverlayLook.colRecessed
                        Rectangle {
                            width: parent.width * root.testedCount / root.testAllItems.length
                            height: parent.height; radius: 4
                            color: root.testedCount === root.testAllItems.length ? OverlayLook.colSuccess : OverlayLook.colPrimary
                            Behavior on width { NumberAnimation { duration: 150 } }
                        }
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 3
                        rowSpacing: 6
                        columnSpacing: 6
                        Repeater {
                            model: root.testAllItems
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool passed: !!root.testedKeys[modelData.id]
                                readonly property int hits: root.keyHitCounts[modelData.id] || 0
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 7
                                color: passed ? Qt.alpha(OverlayLook.colSuccess, 0.2) : Qt.alpha(OverlayLook.colLayer2Hover, 0.4)
                                border.width: 1
                                border.color: passed ? OverlayLook.colSuccess : OverlayLook.colHairline
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    Text {
                                        text: passed ? "✓" : "○"
                                        font.pixelSize: 11
                                        color: passed ? OverlayLook.colSuccess : OverlayLook.colFaint
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.label
                                        font.family: OverlayLook.fontMain
                                        font.pixelSize: 10
                                        color: OverlayLook.colOnLayer1
                                    }
                                    Text {
                                        visible: hits > 0
                                        text: hits + "×"
                                        font.family: OverlayLook.fontNumbers
                                        font.pixelSize: 9
                                        color: OverlayLook.colSuccess
                                    }
                                }
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 26
                        radius: 7
                        color: Qt.alpha(OverlayLook.colLayer2Hover, 0.5)
                        Text {
                            anchors.centerIn: parent
                            text: "Reset checklist"
                            font.family: OverlayLook.fontMain
                            font.pixelSize: 10
                            color: OverlayLook.colOnLayer1
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.resetTestStats()
                        }
                    }
                }
            }

            // Group keys
            ColumnLayout {
                visible: root.testMode === "groups"
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8
                Card {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        Text {
                            text: "Combo:"
                            font.family: OverlayLook.fontMain
                            font.pixelSize: 10
                            color: OverlayLook.colFaint
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.activePressedLabels.length > 0 ? root.activePressedLabels.join(" + ") : "None — press several keys"
                            font.family: OverlayLook.fontNumbers
                            font.pixelSize: 10
                            font.bold: true
                            color: root.activePressedLabels.length > 1 ? OverlayLook.colPrimary
                                : root.activePressedLabels.length === 1 ? OverlayLook.colSuccess : OverlayLook.colFaint
                        }
                    }
                }
                Repeater {
                    model: [
                        { title: "Face buttons", keys: [
                            { label: "A", active: !!root.buttons["0"], count: root.keyHitCounts["btn_0"] || 0 },
                            { label: "B", active: !!root.buttons["1"], count: root.keyHitCounts["btn_1"] || 0 },
                            { label: "X", active: !!root.buttons["2"], count: root.keyHitCounts["btn_2"] || 0 },
                            { label: "Y", active: !!root.buttons["3"], count: root.keyHitCounts["btn_3"] || 0 } ] },
                        { title: "Bumpers & triggers", keys: [
                            { label: "L1", active: !!root.buttons["4"], count: root.keyHitCounts["btn_4"] || 0 },
                            { label: "R1", active: !!root.buttons["5"], count: root.keyHitCounts["btn_5"] || 0 },
                            { label: "L2", active: root.l2 > 0.25, count: root.keyHitCounts["ax_l2"] || 0 },
                            { label: "R2", active: root.r2 > 0.25, count: root.keyHitCounts["ax_r2"] || 0 } ] },
                        { title: "Directional pad", keys: [
                            { label: "Up", active: root.hatY < 0 || !!root.buttons["11"], count: root.keyHitCounts["hat_up"] || 0 },
                            { label: "Down", active: root.hatY > 0 || !!root.buttons["12"], count: root.keyHitCounts["hat_dn"] || 0 },
                            { label: "Left", active: root.hatX < 0 || !!root.buttons["13"], count: root.keyHitCounts["hat_lt"] || 0 },
                            { label: "Right", active: root.hatX > 0 || !!root.buttons["14"], count: root.keyHitCounts["hat_rt"] || 0 } ] },
                        { title: "System & stick clicks", keys: [
                            { label: "SEL", active: !!root.buttons["6"], count: root.keyHitCounts["btn_6"] || 0 },
                            { label: "STA", active: !!root.buttons["7"], count: root.keyHitCounts["btn_7"] || 0 },
                            { label: "L3", active: !!root.buttons["9"], count: root.keyHitCounts["btn_9"] || 0 },
                            { label: "R3", active: !!root.buttons["10"], count: root.keyHitCounts["btn_10"] || 0 } ] }
                    ]
                    delegate: Card {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: Math.round(66 * root.d)
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4
                            Text {
                                text: modelData.title
                                font.family: OverlayLook.fontMain
                                font.pixelSize: 10
                                font.bold: true
                                color: OverlayLook.colSubtext
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5
                                Repeater {
                                    model: modelData.keys
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        height: 26
                                        radius: 7
                                        color: modelData.active ? OverlayLook.colPrimary : Qt.alpha(OverlayLook.colLayer2Hover, 0.5)
                                        border.width: 1
                                        border.color: OverlayLook.colHairline
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.count > 0 ? modelData.label + " · " + modelData.count : modelData.label
                                            font.family: OverlayLook.fontNumbers
                                            font.pixelSize: 9
                                            font.bold: modelData.active
                                            color: modelData.active ? OverlayLook.colOnPrimary : OverlayLook.colOnLayer1
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
