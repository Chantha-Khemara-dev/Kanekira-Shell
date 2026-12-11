import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../"
import "../../reusables/"

// Clean controller tester shown from Settings → Test → Controller.
// Reads /dev/input/js* directly, so it needs no extra packages.
Rectangle {
    id: root

    property bool connected: false
    property string deviceName: "No controller detected"
    property string devicePath: "/dev/input/js*"
    property real lx: 0.0
    property real ly: 0.0
    property real rx: 0.0
    property real ry: 0.0
    property real l2: 0.0
    property real r2: 0.0
    property int hatX: 0
    property int hatY: 0
    property var buttons: ({})
    property string lastEvent: "Press a button or move a stick"

    readonly property real panelRadius: Math.max(16, ThemeBackend.clampedBorderRadius)
    readonly property bool brutalUi: ThemeBackend.brutalUi
    readonly property real cardRadius: Math.max(12, Math.min(20, ThemeBackend.clampedBorderRadius))

    radius: panelRadius
    color: root.brutalUi ? ThemeBackend.brutalCream : Qt.alpha(ThemeBackend.base, Math.max(0.75, ThemeBackend.elementOpacity))
    border.width: root.brutalUi ? ThemeBackend.brutalBorderWidth : 1
    border.color: root.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.subtleBorder(0.14)
    clip: true

    WallpaperBlur {
        id: panelBlur
        z: -1
        surfaceEnabled: root.visible
    }

    MouseArea { anchors.fill: parent; z: -1 }

    Process {
        id: jsReader
        running: root.visible
        command: ["python3", "-u", "-c", `
import os, glob, struct, json, time, fcntl

JS_BUTTON = 0x01
JS_AXIS   = 0x02
JS_INIT   = 0x80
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
                        root.lastEvent = "Connect a controller via USB or Bluetooth";
                        return;
                    }
                    root.deviceName = d.name || "Controller";
                    root.devicePath = d.dev || "/dev/input/js0";
                    const a = d.axes || [];
                    root.lx = a[0] ?? 0;
                    root.ly = a[1] ?? 0;
                    root.l2 = Math.max(0, Math.min(1, ((a[2] ?? -1) + 1) / 2));
                    root.rx = a[3] ?? 0;
                    root.ry = a[4] ?? 0;
                    root.r2 = Math.max(0, Math.min(1, ((a[5] ?? -1) + 1) / 2));
                    root.hatX = Math.round(a[6] ?? 0);
                    root.hatY = Math.round(a[7] ?? 0);
                    root.buttons = d.btns || ({});
                    if (d.ev && d.ev.length > 0) root.lastEvent = d.ev;
                } catch (e) {}
            }
        }
    }

    component GlassCard: Rectangle {
        id: card
        radius: root.cardRadius
        color: glass.active ? "transparent" : (root.brutalUi ? ThemeBackend.brutalCreamAlt : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06)))
        border.width: root.brutalUi ? ThemeBackend.brutalBorderWidth : 1
        border.color: root.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.subtleBorder(0.08)
        clip: true

        GlassFill {
            id: glass
            anchors.fill: parent
            radius: card.radius
            backdropOverride: panelBlur
            allowed: !root.brutalUi
            tintColor: ThemeBackend.surface0
            tintAmount: 0.3
        }
    }

    component PadButton: Rectangle {
        id: pad
        property string label: ""
        property bool active: false
        property color activeTint: ThemeBackend.green
        property int btnWidth: 32
        property int btnHeight: 26
        property real btnRadius: 8

        implicitWidth: btnWidth
        implicitHeight: btnHeight
        radius: btnRadius
        color: pad.active ? pad.activeTint : (root.brutalUi ? ThemeBackend.brutalCreamAlt : Qt.alpha(ThemeBackend.surface1, 0.55))
        border.width: root.brutalUi ? ThemeBackend.brutalBorderWidth : 1
        border.color: root.brutalUi ? ThemeBackend.brutalInk : (pad.active ? pad.activeTint : ThemeBackend.subtleBorder(0.12))
        Behavior on color { ColorAnimation { duration: 90 } }

        Text {
            anchors.centerIn: parent
            text: pad.label
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 11
            font.bold: true
            color: root.brutalUi ? (pad.active ? (((0.2126 * pad.activeTint.r + 0.7152 * pad.activeTint.g + 0.0722 * pad.activeTint.b) > 0.45) ? ThemeBackend.brutalInk : ThemeBackend.brutalCream) : ThemeBackend.brutalInk) : (pad.active ? ThemeBackend.onColor(pad.activeTint) : ThemeBackend.text)
        }
    }

    component StickVisualizer: GlassCard {
        id: stick
        property string title: "Left Stick"
        property real axisX: 0
        property real axisY: 0
        property bool clicked: false

        Layout.fillWidth: true
        implicitHeight: 150

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: stick.title
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                    color: ThemeBackend.subtext1
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: stick.clicked ? "L3 / R3" : stick.axisX.toFixed(2) + ", " + stick.axisY.toFixed(2)
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 10
                    color: stick.clicked ? ThemeBackend.green : ThemeBackend.subtext0
                }
            }

            Item {
                Layout.alignment: Qt.AlignHCenter
                width: 104
                height: 104

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Qt.alpha(ThemeBackend.crust, 0.5)
                    border.width: 1.5
                    border.color: stick.clicked ? ThemeBackend.green : Qt.alpha(ThemeBackend.mauve, 0.45)
                }
                Rectangle { anchors.centerIn: parent; width: parent.width - 14; height: 1; color: Qt.alpha(ThemeBackend.text, 0.14) }
                Rectangle { anchors.centerIn: parent; width: 1; height: parent.height - 14; color: Qt.alpha(ThemeBackend.text, 0.14) }
                Rectangle {
                    width: 16; height: 16; radius: 8
                    color: stick.clicked ? ThemeBackend.green
                        : (Math.abs(stick.axisX) > 0.08 || Math.abs(stick.axisY) > 0.08) ? ThemeBackend.mauve : ThemeBackend.blue
                    border.width: 2
                    border.color: ThemeBackend.text
                    x: (parent.width - width) / 2 + stick.axisX * ((parent.width - width) / 2 - 4)
                    y: (parent.height - height) / 2 + stick.axisY * ((parent.height - height) / 2 - 4)
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // Header
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 34; height: 34; radius: 10
                color: Qt.alpha(ThemeBackend.mauve, 0.18)
                Text {
                    anchors.centerIn: parent
                    text: "󰊴"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: 17
                    color: ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                RowLayout {
                    spacing: 6
                    Rectangle {
                        width: 8; height: 8; radius: 4
                        color: root.connected ? ThemeBackend.green : ThemeBackend.red
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: root.deviceName
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: 13
                        font.bold: true
                        color: ThemeBackend.text
                    }
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: root.connected ? root.devicePath + "  •  " + root.lastEvent : root.lastEvent
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: 11
                    color: ThemeBackend.subtext0
                }
            }

            Rectangle {
                width: 28; height: 28; radius: 8
                color: closeMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.22) : Qt.alpha(ThemeBackend.surface1, 0.45)
                Text {
                    anchors.centerIn: parent
                    text: "󰅖"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: 13
                    color: closeMa.containsMouse ? ThemeBackend.red : ThemeBackend.text
                }
                MouseArea {
                    id: closeMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsTestController.close()
                }
            }
        }

        // Shoulders + analog triggers
        GlassCard {
            Layout.fillWidth: true
            implicitHeight: 66
            RowLayout {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        PadButton { label: "L1"; btnWidth: 40; btnHeight: 22; active: !!root.buttons["4"]; activeTint: ThemeBackend.blue }
                        Item { Layout.fillWidth: true }
                        Text { text: "L2  " + Math.round(root.l2 * 100) + "%"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: ThemeBackend.subtext1 }
                    }
                    Rectangle {
                        Layout.fillWidth: true; height: 8; radius: 4
                        color: Qt.alpha(ThemeBackend.crust, 0.55)
                        Rectangle { width: parent.width * root.l2; height: parent.height; radius: 4; color: ThemeBackend.sapphire }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "R2  " + Math.round(root.r2 * 100) + "%"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 11; color: ThemeBackend.subtext1 }
                        Item { Layout.fillWidth: true }
                        PadButton { label: "R1"; btnWidth: 40; btnHeight: 22; active: !!root.buttons["5"]; activeTint: ThemeBackend.blue }
                    }
                    Rectangle {
                        Layout.fillWidth: true; height: 8; radius: 4
                        color: Qt.alpha(ThemeBackend.crust, 0.55)
                        Rectangle { width: parent.width * root.r2; height: parent.height; radius: 4; color: ThemeBackend.sapphire }
                    }
                }
            }
        }

        // D-Pad + Select/Guide/Start + face buttons
        GlassCard {
            Layout.fillWidth: true
            implicitHeight: 116
            RowLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Grid {
                    columns: 3; rowSpacing: 3; columnSpacing: 3
                    Item { width: 28; height: 24 }
                    PadButton { label: "▲"; btnWidth: 28; btnHeight: 24; active: root.hatY < 0 || !!root.buttons["11"]; activeTint: ThemeBackend.peach }
                    Item { width: 28; height: 24 }
                    PadButton { label: "◀"; btnWidth: 28; btnHeight: 24; active: root.hatX < 0 || !!root.buttons["13"]; activeTint: ThemeBackend.peach }
                    PadButton { label: "•"; btnWidth: 28; btnHeight: 24 }
                    PadButton { label: "▶"; btnWidth: 28; btnHeight: 24; active: root.hatX > 0 || !!root.buttons["14"]; activeTint: ThemeBackend.peach }
                    Item { width: 28; height: 24 }
                    PadButton { label: "▼"; btnWidth: 28; btnHeight: 24; active: root.hatY > 0 || !!root.buttons["12"]; activeTint: ThemeBackend.peach }
                    Item { width: 28; height: 24 }
                }

                Item { Layout.fillWidth: true }

                Row {
                    spacing: 5
                    PadButton { label: "SEL"; btnWidth: 36; btnHeight: 24; active: !!root.buttons["6"]; activeTint: ThemeBackend.yellow }
                    PadButton { label: "󰊴"; btnWidth: 28; btnHeight: 24; active: !!root.buttons["8"]; activeTint: ThemeBackend.mauve }
                    PadButton { label: "STA"; btnWidth: 36; btnHeight: 24; active: !!root.buttons["7"]; activeTint: ThemeBackend.yellow }
                }

                Item { Layout.fillWidth: true }

                Grid {
                    columns: 3; rowSpacing: 3; columnSpacing: 3
                    Item { width: 30; height: 24 }
                    PadButton { label: "Y"; btnWidth: 30; btnHeight: 24; btnRadius: 12; active: !!root.buttons["3"]; activeTint: ThemeBackend.yellow }
                    Item { width: 30; height: 24 }
                    PadButton { label: "X"; btnWidth: 30; btnHeight: 24; btnRadius: 12; active: !!root.buttons["2"]; activeTint: ThemeBackend.blue }
                    Item { width: 30; height: 24 }
                    PadButton { label: "B"; btnWidth: 30; btnHeight: 24; btnRadius: 12; active: !!root.buttons["1"]; activeTint: ThemeBackend.red }
                    Item { width: 30; height: 24 }
                    PadButton { label: "A"; btnWidth: 30; btnHeight: 24; btnRadius: 12; active: !!root.buttons["0"]; activeTint: ThemeBackend.green }
                    Item { width: 30; height: 24 }
                }
            }
        }

        // Dual sticks
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            StickVisualizer {
                title: "Left Stick (L3)"
                axisX: root.lx; axisY: root.ly
                clicked: !!root.buttons["9"]
            }
            StickVisualizer {
                title: "Right Stick (R3)"
                axisX: root.rx; axisY: root.ry
                clicked: !!root.buttons["10"]
            }
        }
    }
}
