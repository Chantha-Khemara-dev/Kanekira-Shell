import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Flickable {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    contentWidth: width
    contentHeight: col.implicitHeight + s(8)
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    property bool gameMode: false
    property string calcResult: ""

    function evalCalc(expr) {
        let clean = String(expr || "").trim();
        if (clean === "") { calcResult = ""; return; }
        if (!/^[0-9+\-*/().,%\s^]+$/.test(clean)) { calcResult = "Invalid"; return; }
        try {
            let jsExpr = clean.replace(/\^/g, "**");
            let val = Function('"use strict"; return (' + jsExpr + ')')();
            calcResult = (typeof val === "number" && isFinite(val)) ? String(Math.round(val * 1000000) / 1000000) : "Err";
        } catch (e) {
            calcResult = "...";
        }
    }

    function setGameMode(on) {
        gameMode = on;
        // ប្រាប់ shell ឲ្យបិទ blur/glass របស់ខ្លួនឯងផង (WallpaperBlur, GlassFill)
        // បើមិនដូច្នេះ Hyprland blur បាត់ តែ blur ក្នុង shell នៅដដែល។
        if (typeof ThemeBackend !== "undefined") ThemeBackend.gameModeOverride = on;
        if (on) {
            // បិទ animations, shadows, blur និង gaps របស់ Hyprland ដើម្បីបង្កើន Performance ពេលលេងហ្គេម
            // Hyprland 0.57+ removed `hyprctl keyword`; use the Lua eval form.
            Quickshell.execDetached(["hyprctl", "eval", "hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false }, rounding = 0 }, general = { gaps_in = 0, gaps_out = 0 } })"]);
        } else {
            // Reload វិញដើម្បីទាញយក config ដើមមកវិញ
            Quickshell.execDetached(["hyprctl", "reload"]);
        }
    }

    function toggleGameMode() {
        setGameMode(!gameMode);
    }

    function syncGameMode() {
        gameModeStateCheck.running = false;
        gameModeStateCheck.running = true;
    }

    // អាន state ពិតពី Hyprland ដើម្បីឲ្យ label ត្រូវ ទោះបើក/បិទពី System Panel ក៏ដោយ
    Process {
        id: gameModeStateCheck
        running: false
        command: ["hyprctl", "getoption", "animations:enabled", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(this.text);
                    const on = (obj.int === 0 || obj.bool === false);
                    root.gameMode = on;
                    if (typeof ThemeBackend !== "undefined" && ThemeBackend.gameModeOverride !== on) {
                        ThemeBackend.gameModeOverride = on;
                    }
                } catch (e) {}
            }
        }
    }

    Connections {
        target: typeof ThemeBackend !== "undefined" ? ThemeBackend : null
        function onGameModeOverrideChanged() {
            if (typeof ThemeBackend !== "undefined") root.gameMode = ThemeBackend.gameModeOverride;
        }
    }

    Component.onCompleted: syncGameMode()

    ColumnLayout {
        id: col
        width: root.width
        spacing: root.s(14)

        // ── Quick Calculator ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(28)
                Layout.preferredHeight: root.s(28)
                radius: root.s(9)
                color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.16)
                Text {
                    anchors.centerIn: parent
                    text: "󰪚"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.s(1)
                Text {
                    Layout.fillWidth: true
                    text: "Quick Calculator"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Text {
                    Layout.fillWidth: true
                    text: "Type an expression — the result updates as you type"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(84)
            radius: root.s(12)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.75)
            border.width: 1
            border.color: calcIn.activeFocus
                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.7)
                : Qt.rgba(1, 1, 1, 0.08)
            Behavior on border.color { ColorAnimation { duration: 120 } }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(12)
                spacing: root.s(6)

                TextInput {
                    id: calcIn
                    Layout.fillWidth: true
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(15)
                    clip: true
                    onTextChanged: root.evalCalc(text)

                    Text {
                        anchors.fill: parent
                        visible: parent.text === ""
                        text: "e.g. (1920 * 1080) / 2"
                        color: ThemeBackend.subtext0
                        font: parent.font
                    }
                }

                Rectangle {
                    Layout.preferredWidth: root.s(1)
                    Layout.fillHeight: true
                    color: Qt.rgba(1, 1, 1, 0.07)
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(8)
                    Text {
                        text: root.calcResult !== "" ? "=" : ""
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(15)
                        color: ThemeBackend.overlay0
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.calcResult
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(16)
                        font.bold: true
                        color: ThemeBackend.mauve
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        Layout.preferredHeight: root.s(24)
                        implicitWidth: copyTxt.implicitWidth + root.s(14)
                        radius: root.s(7)
                        visible: root.calcResult !== "" && root.calcResult !== "Invalid" && root.calcResult !== "..."
                        color: copyMa.containsMouse
                            ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.22)
                            : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.9)
                        Text {
                            id: copyTxt
                            anchors.centerIn: parent
                            text: "󰆏  Copy"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            color: ThemeBackend.text
                        }
                        MouseArea {
                            id: copyMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["wl-copy", root.calcResult])
                        }
                    }
                }
            }
        }

        // ── Hyprland & System Quick Tools ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(28)
                Layout.preferredHeight: root.s(28)
                radius: root.s(9)
                color: Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.16)
                Text {
                    anchors.centerIn: parent
                    text: "󰖷"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(14)
                    color: ThemeBackend.blue
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.s(1)
                Text {
                    Layout.fillWidth: true
                    text: "Hyprland & System Tools"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Text {
                    Layout.fillWidth: true
                    text: "Quick actions for this session"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: ThemeBackend.subtext0
                }
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: root.s(8)
            columnSpacing: root.s(8)

            Repeater {
                model: [
                    { id: "gamemode",   icon: "󰊗", label: root.gameMode ? "Game Mode: ON" : "Game Mode", sub: "Boost performance", active: root.gameMode },
                    { id: "nightlight", icon: "󰖔", label: "Night Light", sub: "Warm the screen", active: (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") ? Gamma.isAnyEnabled() : false },
                    { id: "color",      icon: "󰈊", label: "Color Picker", sub: "Pick a pixel color", active: false },
                    { id: "screenshot", icon: "󰹑", label: "Screenshot", sub: "Capture the screen", active: false },
                    { id: "ocr",        icon: "󰗊", label: "Screen OCR", sub: "Read text on screen", active: false },
                    { id: "record",     icon: "󰑋", label: "Record Screen", sub: "Capture a video", active: false },
                    { id: "reload",     icon: "󰑐", label: "Reload Hyprland", sub: "Reapply config", active: false },
                    { id: "settings",   icon: "󰒓", label: "Shell Settings", sub: "Open shell settings", active: false }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(60)
                    radius: root.s(12)
                    color: modelData.active
                        ? ThemeBackend.mauve
                        : (tMa.containsMouse ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.9) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65))
                    border.width: 1
                    border.color: modelData.active
                        ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.9)
                        : (tMa.containsMouse ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.45) : Qt.rgba(1, 1, 1, 0.08))
                    Behavior on color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.s(10)
                        spacing: root.s(10)

                        Rectangle {
                            Layout.preferredWidth: root.s(30)
                            Layout.preferredHeight: root.s(30)
                            radius: root.s(9)
                            color: modelData.active
                                ? Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.14)
                                : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.12)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(15)
                                color: modelData.active ? ThemeBackend.crust : ThemeBackend.mauve
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: root.s(2)
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: modelData.active ? ThemeBackend.crust : ThemeBackend.text
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.sub
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9)
                                color: modelData.active ? Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.75) : ThemeBackend.subtext0
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: tMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            let id = modelData.id;
                            if (id === "gamemode") root.toggleGameMode();
                            else if (id === "nightlight") {
                                if (typeof Gamma !== "undefined" && typeof Gamma.setEnabled === "function")
                                    Gamma.setEnabled("", !Gamma.isAnyEnabled());
                            } else if (id === "color") {
                                if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                                Quickshell.execDetached(["hyprpicker", "-a"]);
                            } else if (id === "screenshot") {
                                if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                                Quickshell.execDetached(["serpantinum", "screenshot"]);
                            } else if (id === "ocr") {
                                if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                                Quickshell.execDetached(["serpantinum", "screenshot", "--ocr"]);
                            } else if (id === "record") {
                                if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                                Quickshell.execDetached(["serpantinum", "screenshot", "--record"]);
                            } else if (id === "reload") {
                                Quickshell.execDetached(["hyprctl", "reload"]);
                            } else if (id === "settings") {
                                if (typeof SidebarLeftController !== "undefined") SidebarLeftController.hide();
                                Quickshell.execDetached(["serpantinum", "settings"]);
                            }
                        }
                    }
                }
            }
        }
    }
}
