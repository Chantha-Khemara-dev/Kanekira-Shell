//@ pragma ShellId hypr-display-switcher
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QT_LOGGING_RULES=quickshell.dbus.properties=false;qt.qpa.wayland.textinput.warning=false

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io

ShellRoot {
    id: root

    // Theme tokens loaded dynamically from Serpantinum / Matugen settings
    property color colBase: "#181a24"
    property color colSurface0: "#222534"
    property color colSurface1: "#2b2f42"
    property color colSurface2: "#363b52"
    property color colText: "#eceff4"
    property color colSubtext: "#9aa5be"
    property color colAccent: "#7aa2f7"
    property color colGreen: "#a6e3a1"
    property color colYellow: "#f9e2af"
    property color colRed: "#f38ba8"
    property color colCrust: "#11131a"
    property string fontMain: "Adwaita Sans"

    FontLoader {
        id: nerdFont
        source: "file://" + Quickshell.env("HOME") + "/.config/quickshell/serpantinum/src/assets/fonts/SymbolsNerdFontMono-Regular.ttf"
    }
    readonly property string iconFont: (nerdFont.status === FontLoader.Ready && nerdFont.name !== "")
        ? nerdFont.name
        : "Symbols Nerd Font Mono"

    // Live monitor state from Hyprland + DRM
    property bool edpActive: true
    property int edpHz: 144
    property bool hdmiConnected: false
    property bool hdmiActive: false
    property string hdmiOutput: "HDMI-A-1"
    property int hdmiHz: 60

    property bool _open: false
    property bool _closing: false

    function closeAndQuit() {
        if (_closing) return
        _closing = true
        _open = false
        quitTimer.restart()
    }

    Timer {
        id: quitTimer
        interval: 150
        repeat: false
        onTriggered: Qt.quit()
    }

    function runShellAndClose(cmdStr, notifyMsg) {
        if (notifyMsg) {
            Quickshell.execDetached(["bash", "-c",
                cmdStr + " && notify-send -a 'Display & Project' -t 2200 'Display & Project' \"$1\" 2>/dev/null || true",
                "_", notifyMsg
            ])
        } else {
            Quickshell.execDetached(["bash", "-c", cmdStr])
        }
        closeAndQuit()
    }

    // Load active theme colors from ~/.config/serpantinum/settings.json
    FileView {
        id: themeReader
        path: Quickshell.env("HOME") + "/.config/serpantinum/settings.json"
        onLoaded: {
            try {
                let raw = (typeof text === "function" ? text() : text) || ""
                let cfg = JSON.parse(raw)
                let t = cfg && cfg.theme ? cfg.theme : null
                let c = t && t.colors ? t.colors : null
                if (c) {
                    if (c.base) root.colBase = c.base
                    if (c.crust) root.colCrust = c.crust
                    if (c.surface0) root.colSurface0 = c.surface0
                    if (c.surface1) root.colSurface1 = c.surface1
                    if (c.surface2) root.colSurface2 = c.surface2
                    if (c.text) root.colText = c.text
                    if (c.subtext0) root.colSubtext = c.subtext0
                    if (c.blue || c.mauve) root.colAccent = c.blue || c.mauve
                    if (c.green) root.colGreen = c.green
                    if (c.yellow) root.colYellow = c.yellow
                    if (c.red) root.colRed = c.red
                }
            } catch (e) {}
        }
    }

    // Detect real Hyprland monitors + DRM HDMI physical cable status
    Process {
        id: monProbe
        running: true
        command: ["bash", "-c",
            "python3 -c '" +
            "import json, subprocess, glob\n" +
            "out = {\"edpActive\": False, \"edpHz\": 144, \"hdmiConnected\": False, \"hdmiActive\": False, \"hdmiOutput\": \"HDMI-A-1\", \"hdmiHz\": 60}\n" +
            "for p in glob.glob(\"/sys/class/drm/card*-HDMI-*/status\"):\n" +
            "    try:\n" +
            "        if open(p).read().strip() == \"connected\":\n" +
            "            out[\"hdmiConnected\"] = True\n" +
            "            name = p.split(\"-\", 1)[1].rsplit(\"/\", 1)[0]\n" +
            "            out[\"hdmiOutput\"] = name\n" +
            "    except Exception: pass\n" +
            "try:\n" +
            "    ms = json.loads(subprocess.check_output([\"hyprctl\", \"monitors\", \"all\", \"-j\"]).decode())\n" +
            "    for m in ms:\n" +
            "        n = m.get(\"name\", \"\")\n" +
            "        disabled = bool(m.get(\"disabled\", False))\n" +
            "        hz = int(round(m.get(\"refreshRate\", 60) or 60))\n" +
            "        if n.startswith(\"eDP\"):\n" +
            "            out[\"edpActive\"] = not disabled\n" +
            "            if hz > 0: out[\"edpHz\"] = hz\n" +
            "        elif \"HDMI\" in n or \"DP-\" in n:\n" +
            "            out[\"hdmiOutput\"] = n\n" +
            "            out[\"hdmiConnected\"] = True\n" +
            "            out[\"hdmiActive\"] = not disabled\n" +
            "            if hz > 0: out[\"hdmiHz\"] = hz\n" +
            "except Exception: pass\n" +
            "print(json.dumps(out))\n" +
            "'"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let info = JSON.parse(this.text.trim())
                    root.edpActive = !!info.edpActive
                    root.edpHz = Number(info.edpHz) || 144
                    root.hdmiConnected = !!info.hdmiConnected
                    root.hdmiActive = !!info.hdmiActive
                    root.hdmiOutput = String(info.hdmiOutput || "HDMI-A-1")
                    root.hdmiHz = Number(info.hdmiHz) || 60
                } catch (e) {}
            }
        }
    }

    readonly property int activeDisplayMode: {
        if (edpActive && hdmiActive) return 0 // Extend both
        if (edpActive && !hdmiActive) return 1 // Laptop only
        if (!edpActive && hdmiActive) return 2 // HDMI only
        return -1
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens[0]

        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-floating-overlay"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Component.onCompleted: Qt.callLater(() => { root._open = true })

        // Subtle scrim + click outside to close
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, root._open ? 0.36 : 0.0)
            Behavior on color { ColorAnimation { duration: 150 } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.closeAndQuit()
            }
        }

        // Keyboard Escape handling
        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.closeAndQuit()
        }

        // Main Quickshell Card
        Rectangle {
            id: card
            width: Math.min(parent.width - 32, 540)
            height: Math.min(parent.height - 40, mainCol.implicitHeight + 36)
            anchors.centerIn: parent
            radius: 20
            color: Qt.alpha(root.colBase, 0.84)
            border.width: 1
            border.color: Qt.alpha(root.colText, 0.14)
            clip: true

            opacity: root._open ? 1.0 : 0.0
            scale: root._open ? 1.0 : 0.93
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            // Block click-through
            MouseArea {
                anchors.fill: parent
                onPressed: (mouse) => { mouse.accepted = true }
            }

            ColumnLayout {
                id: mainCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 12

                // Header Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 62
                    radius: 14
                    color: Qt.alpha(root.colSurface0, 0.72)
                    border.width: 1
                    border.color: Qt.alpha(root.colText, 0.08)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 12

                        Rectangle {
                            width: 38
                            height: 38
                            radius: 11
                            color: root.colAccent

                            Text {
                                anchors.centerIn: parent
                                text: "󰍺"
                                color: root.colCrust
                                font.family: root.iconFont
                                font.pixelSize: 19
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: "Display & Project"
                                color: root.colText
                                font.family: root.fontMain
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                            }

                            Text {
                                text: "ការគ្រប់គ្រងអេក្រង់ និងផ្ទាំងការងារ (Win + P)"
                                color: root.colSubtext
                                font.family: root.fontMain
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            color: closeMa.containsMouse ? Qt.alpha(root.colRed, 0.25) : Qt.alpha(root.colSurface1, 0.9)
                            border.width: 1
                            border.color: closeMa.containsMouse ? Qt.alpha(root.colRed, 0.5) : Qt.alpha(root.colText, 0.1)

                            Text {
                                anchors.centerIn: parent
                                text: "󰅖"
                                color: closeMa.containsMouse ? root.colRed : root.colSubtext
                                font.family: root.iconFont
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: closeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.closeAndQuit()
                            }
                        }
                    }
                }

                // Live Monitor Status Pills
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        height: 28
                        implicitWidth: edpPillRow.implicitWidth + 20
                        radius: 14
                        color: Qt.alpha(root.colSurface0, 0.85)
                        border.width: 1
                        border.color: root.edpActive ? Qt.alpha(root.colGreen, 0.45) : Qt.alpha(root.colText, 0.12)

                        RowLayout {
                            id: edpPillRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 7
                                height: 7
                                radius: 3.5
                                color: root.edpActive ? root.colGreen : root.colSubtext
                            }

                            Text {
                                text: "Laptop: " + root.edpHz + "Hz (" + (root.edpActive ? "ON" : "OFF") + ")"
                                color: root.edpActive ? root.colText : root.colSubtext
                                font.family: root.fontMain
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }

                    Rectangle {
                        height: 28
                        implicitWidth: hdmiPillRow.implicitWidth + 20
                        radius: 14
                        color: Qt.alpha(root.colSurface0, 0.85)
                        border.width: 1
                        border.color: root.hdmiActive
                            ? Qt.alpha(root.colAccent, 0.55)
                            : (root.hdmiConnected ? Qt.alpha(root.colYellow, 0.4) : Qt.alpha(root.colText, 0.12))

                        RowLayout {
                            id: hdmiPillRow
                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                width: 7
                                height: 7
                                radius: 3.5
                                color: root.hdmiActive ? root.colAccent : (root.hdmiConnected ? root.colYellow : root.colSubtext)
                            }

                            Text {
                                text: "HDMI: " + (root.hdmiActive ? (root.hdmiHz + "Hz (ON)") : (root.hdmiConnected ? "STANDBY" : "DISCONNECTED"))
                                color: root.hdmiActive ? root.colText : root.colSubtext
                                font.family: root.fontMain
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                // Section 1 Label: Display Modes
                Text {
                    text: "របៀបបង្ហាញអេក្រង់ (DISPLAY MODES)"
                    color: root.colAccent
                    font.family: root.fontMain
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    Layout.topMargin: 2
                }

                // 2x2 Display Mode Cards Grid
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            {
                                idx: 0,
                                icon: "󰍺",
                                title: "ពង្រីកអេក្រង់ទាំងពីរ",
                                sub: "Laptop + HDMI ដំណើរការទន្ទឹមគ្នា",
                                cmd: "hyprctl keyword monitor 'eDP-1,1920x1080@144,0x0,1'; hyprctl keyword monitor '" + root.hdmiOutput + ",preferred,auto,1'",
                                msg: "បានបើកអេក្រង់ទាំងពីរ (Laptop + HDMI)"
                            },
                            {
                                idx: 1,
                                icon: "󰌢",
                                title: "អេក្រង់ Laptop តែមួយ",
                                sub: "បិទអេក្រង់ HDMI ក្រៅ",
                                cmd: "hyprctl keyword monitor 'eDP-1,1920x1080@144,0x0,1'; hyprctl keyword monitor '" + root.hdmiOutput + ",disable'",
                                msg: "ប្រើតែអេក្រង់ Laptop (HDMI បានបិទ)"
                            },
                            {
                                idx: 2,
                                icon: "󰍹",
                                title: "អេក្រង់ HDMI តែមួយ",
                                sub: "បិទអេក្រង់កុំព្យូទ័រ Laptop",
                                cmd: "hyprctl keyword monitor '" + root.hdmiOutput + ",preferred,auto,1'; hyprctl keyword monitor 'eDP-1,disable'",
                                msg: "ប្រើតែអេក្រង់ HDMI (Laptop បានបិទ)"
                            },
                            {
                                idx: 3,
                                icon: "󰑓",
                                title: "បើក / បិទ HDMI",
                                sub: "ប្តូរស្ថានភាព On ឬ Off ភ្លាមៗ",
                                cmd: root.hdmiActive
                                    ? ("hyprctl keyword monitor 'eDP-1,1920x1080@144,0x0,1'; hyprctl keyword monitor '" + root.hdmiOutput + ",disable'")
                                    : ("hyprctl keyword monitor '" + root.hdmiOutput + ",preferred,auto,1'"),
                                msg: root.hdmiActive ? "បានបិទអេក្រង់ HDMI" : "បានបើកអេក្រង់ HDMI"
                            }
                        ]

                        delegate: Rectangle {
                            id: modeCard
                            required property var modelData
                            readonly property bool isActive: root.activeDisplayMode === modelData.idx

                            Layout.fillWidth: true
                            implicitHeight: 68
                            radius: 13
                            color: modeMa.pressed
                                ? Qt.alpha(root.colAccent, 0.22)
                                : (modeMa.containsMouse
                                    ? Qt.alpha(root.colSurface1, 0.92)
                                    : (isActive ? Qt.alpha(root.colAccent, 0.14) : Qt.alpha(root.colSurface0, 0.72)))
                            border.width: isActive ? 1.5 : 1
                            border.color: (modeMa.containsMouse || isActive)
                                ? Qt.alpha(root.colAccent, isActive ? 0.75 : 0.45)
                                : Qt.alpha(root.colText, 0.08)

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                spacing: 10

                                Rectangle {
                                    width: 34
                                    height: 34
                                    radius: 9
                                    color: modeCard.isActive ? Qt.alpha(root.colAccent, 0.25) : Qt.alpha(root.colSurface1, 0.85)
                                    border.width: 1
                                    border.color: modeCard.isActive ? Qt.alpha(root.colAccent, 0.5) : Qt.alpha(root.colText, 0.08)

                                    Text {
                                        anchors.centerIn: parent
                                        text: modeCard.modelData.icon
                                        color: modeCard.isActive || modeMa.containsMouse ? root.colAccent : root.colSubtext
                                        font.family: root.iconFont
                                        font.pixelSize: 16
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Text {
                                        Layout.fillWidth: true
                                        text: modeCard.modelData.title
                                        color: root.colText
                                        font.family: root.fontMain
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: modeCard.modelData.sub
                                        color: root.colSubtext
                                        font.family: root.fontMain
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            MouseArea {
                                id: modeMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.runShellAndClose(modeCard.modelData.cmd, modeCard.modelData.msg)
                            }
                        }
                    }
                }

                // Section 2 Label: Workspace & Window Transfer
                Text {
                    text: "ការរុញ WORKSPACE និង WINDOW ឆ្លងអេក្រង់"
                    color: root.colAccent
                    font.family: root.fontMain
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    Layout.topMargin: 4
                }

                // Grouped Action List Card
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: actionsCol.implicitHeight + 10
                    radius: 14
                    color: Qt.alpha(root.colSurface0, 0.72)
                    border.width: 1
                    border.color: Qt.alpha(root.colText, 0.08)
                    clip: true

                    ColumnLayout {
                        id: actionsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 5
                        spacing: 2

                        Repeater {
                            model: [
                                {
                                    icon: "󰅂",
                                    title: "រុញ Workspace ទៅ HDMI",
                                    sub: "រុញផ្ទាំង Workspace បច្ចុប្បន្នទាំងមូលទៅកាន់ HDMI",
                                    shortcut: "Win + Alt + Shift + →",
                                    cmd: "hyprctl dispatch movecurrentworkspacetomonitor " + root.hdmiOutput + " || hyprctl dispatch movecurrentworkspacetomonitor +1",
                                    msg: "បានរុញ Workspace ទៅ HDMI"
                                },
                                {
                                    icon: "󰅁",
                                    title: "រុញ Workspace មក Laptop",
                                    sub: "រុញ Workspace ពី HDMI ត្រឡប់មក Laptop វិញ",
                                    shortcut: "Win + Alt + Shift + ←",
                                    cmd: "hyprctl dispatch movecurrentworkspacetomonitor eDP-1 || hyprctl dispatch movecurrentworkspacetomonitor -1",
                                    msg: "បានរុញ Workspace មក Laptop"
                                },
                                {
                                    icon: "󰁔",
                                    title: "រុញ Window នេះទៅ HDMI",
                                    sub: "រុញផ្ទាំង Window បច្ចុប្បន្នទៅអេក្រង់ HDMI",
                                    shortcut: "Win + Ctrl + Shift + →",
                                    cmd: "hyprctl dispatch movewindow mon:" + root.hdmiOutput + " || hyprctl dispatch movewindow mon:+1",
                                    msg: "បានរុញ Window ទៅ HDMI"
                                },
                                {
                                    icon: "󰁍",
                                    title: "រុញ Window នេះមក Laptop",
                                    sub: "រុញផ្ទាំង Window ពី HDMI មក Laptop វិញ",
                                    shortcut: "Win + Ctrl + Shift + ←",
                                    cmd: "hyprctl dispatch movewindow mon:eDP-1 || hyprctl dispatch movewindow mon:-1",
                                    msg: "បានរុញ Window មក Laptop"
                                },
                                {
                                    icon: "󰑓",
                                    title: "ប្តូរ Focus រវាងអេក្រង់ (Switch Focus)",
                                    sub: "ផ្លាស់ប្ដូរការបញ្ជារវាងអេក្រង់ Laptop និង HDMI",
                                    shortcut: "Win + O",
                                    cmd: "hyprctl dispatch focusmonitor +1",
                                    msg: ""
                                }
                            ]

                            delegate: Rectangle {
                                id: actRow
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 48
                                radius: 10
                                color: actMa.pressed
                                    ? Qt.alpha(root.colAccent, 0.22)
                                    : (actMa.containsMouse ? Qt.alpha(root.colSurface1, 0.9) : "transparent")
                                Behavior on color { ColorAnimation { duration: 100 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Rectangle {
                                        width: 30
                                        height: 30
                                        radius: 8
                                        color: Qt.alpha(root.colSurface1, 0.8)
                                        border.width: 1
                                        border.color: actMa.containsMouse ? Qt.alpha(root.colAccent, 0.45) : Qt.alpha(root.colText, 0.08)

                                        Text {
                                            anchors.centerIn: parent
                                            text: actRow.modelData.icon
                                            color: actMa.containsMouse ? root.colAccent : root.colSubtext
                                            font.family: root.iconFont
                                            font.pixelSize: 15
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: actRow.modelData.title
                                            color: root.colText
                                            font.family: root.fontMain
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: actRow.modelData.sub
                                            color: root.colSubtext
                                            font.family: root.fontMain
                                            font.pixelSize: 10
                                            elide: Text.ElideRight
                                        }
                                    }

                                    Rectangle {
                                        height: 24
                                        implicitWidth: kbdTxt.implicitWidth + 16
                                        radius: 7
                                        color: Qt.alpha(root.colAccent, 0.14)
                                        border.width: 1
                                        border.color: Qt.alpha(root.colAccent, 0.3)

                                        Text {
                                            id: kbdTxt
                                            anchors.centerIn: parent
                                            text: actRow.modelData.shortcut
                                            color: root.colAccent
                                            font.family: root.fontMain
                                            font.pixelSize: 10
                                            font.weight: Font.Medium
                                        }
                                    }
                                }

                                MouseArea {
                                    id: actMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runShellAndClose(actRow.modelData.cmd, actRow.modelData.msg)
                                }
                            }
                        }
                    }
                }

                // Footer Buttons
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: 8

                    Rectangle {
                        height: 36
                        implicitWidth: sleepRow.implicitWidth + 24
                        radius: 10
                        color: sleepMa.containsMouse ? Qt.alpha(root.colRed, 0.22) : Qt.alpha(root.colSurface0, 0.85)
                        border.width: 1
                        border.color: sleepMa.containsMouse ? Qt.alpha(root.colRed, 0.5) : Qt.alpha(root.colText, 0.1)

                        RowLayout {
                            id: sleepRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰐥"
                                color: sleepMa.containsMouse ? root.colRed : root.colSubtext
                                font.family: root.iconFont
                                font.pixelSize: 14
                            }

                            Text {
                                text: "ពន្លត់អេក្រង់ (Sleep)"
                                color: root.colText
                                font.family: root.fontMain
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: sleepMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.runShellAndClose("sleep 0.3 && hyprctl dispatch dpms off", "")
                        }
                    }

                    Rectangle {
                        height: 36
                        implicitWidth: setRow.implicitWidth + 24
                        radius: 10
                        color: setMa.containsMouse ? Qt.alpha(root.colAccent, 0.22) : Qt.alpha(root.colSurface0, 0.85)
                        border.width: 1
                        border.color: setMa.containsMouse ? Qt.alpha(root.colAccent, 0.5) : Qt.alpha(root.colText, 0.1)

                        RowLayout {
                            id: setRow
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: "󰒓"
                                color: setMa.containsMouse ? root.colAccent : root.colSubtext
                                font.family: root.iconFont
                                font.pixelSize: 14
                            }

                            Text {
                                text: "Settings"
                                color: root.colText
                                font.family: root.fontMain
                                font.pixelSize: 11
                                font.weight: Font.Medium
                            }
                        }

                        MouseArea {
                            id: setMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.runShellAndClose(
                                    "if pgrep -f '[s]erpantinum/modes/win11/shell\\.qml' >/dev/null 2>&1; then " +
                                    "\"$HOME/.config/quickshell/serpantinum/modes/win11/scripts/inir\" settings; " +
                                    "else serpantinum settings; fi",
                                    ""
                                )
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: "ចុច Esc ដើម្បីបិទ"
                        color: root.colSubtext
                        font.family: root.fontMain
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
