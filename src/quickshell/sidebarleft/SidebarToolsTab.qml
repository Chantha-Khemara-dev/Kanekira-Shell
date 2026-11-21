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
            Quickshell.execDetached(["hyprctl", "--batch", "keyword animations:enabled 0; keyword decoration:shadow:enabled 0; keyword decoration:blur:enabled 0; keyword general:gaps_in 0; keyword general:gaps_out 0; keyword decoration:rounding 0"]);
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
        spacing: root.s(12)

        // ── Quick Calculator ──
        Text {
            text: "󰪚  Quick Calculator"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            font.weight: Font.DemiBold
            color: ThemeBackend.subtext1
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(64)
            radius: root.s(10)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7)
            border.width: 1
            border.color: calcIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(8)
                spacing: root.s(4)

                TextInput {
                    id: calcIn
                    Layout.fillWidth: true
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    clip: true
                    onTextChanged: root.evalCalc(text)

                    Text {
                        anchors.fill: parent
                        visible: parent.text === ""
                        text: "e.g. (1920 * 1080) / 2"
                        color: ThemeBackend.overlay0
                        font: parent.font
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: root.calcResult !== "" ? ("= " + root.calcResult) : ""
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(14)
                        font.weight: Font.Bold
                        color: ThemeBackend.mauve
                        Layout.fillWidth: true
                    }
                    Text {
                        visible: root.calcResult !== "" && root.calcResult !== "Invalid" && root.calcResult !== "..."
                        text: "󰆏 Copy"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        color: ThemeBackend.subtext0
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["wl-copy", root.calcResult])
                        }
                    }
                }
            }
        }

        // ── Hyprland & System Quick Tools ──
        Text {
            text: "󰖷  Hyprland & System Tools"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            font.weight: Font.DemiBold
            color: ThemeBackend.subtext1
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: root.s(8)
            columnSpacing: root.s(8)

            Repeater {
                model: [
                    { id: "gamemode",   icon: "󰊗", label: root.gameMode ? "Game Mode: ON" : "Game Mode", active: root.gameMode },
                    { id: "nightlight", icon: "󰖔", label: "Night Light", active: (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") ? Gamma.isAnyEnabled() : false },
                    { id: "color",      icon: "󰈊", label: "Color Picker", active: false },
                    { id: "screenshot", icon: "󰹑", label: "Screenshot", active: false },
                    { id: "ocr",        icon: "󰗊", label: "Screen OCR", active: false },
                    { id: "record",     icon: "󰑋", label: "Record Screen", active: false },
                    { id: "reload",     icon: "󰑐", label: "Reload Hyprland", active: false },
                    { id: "settings",   icon: "󰒓", label: "Shell Settings", active: false }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(46)
                    radius: root.s(10)
                    color: modelData.active
                        ? ThemeBackend.mauve
                        : (tMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65))
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.08)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.s(10)
                        spacing: root.s(8)
                        Text {
                            text: modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(16)
                            color: modelData.active ? ThemeBackend.crust : ThemeBackend.mauve
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            font.weight: Font.Medium
                            color: modelData.active ? ThemeBackend.crust : ThemeBackend.text
                            elide: Text.ElideRight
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