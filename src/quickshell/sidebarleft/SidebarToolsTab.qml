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
    contentHeight: col.implicitHeight + s(12)
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    property bool gameMode: false
    readonly property bool nightLightOn: (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") ? Gamma.isAnyEnabled() : false
    property string calcResult: ""
    property bool calcInvalid: false
    property bool copied: false
    property string statusToast: ""

    function cardBg(elevated, hovered) {
        let c = elevated ? ThemeBackend.surface1 : ThemeBackend.surface0;
        if (ThemeBackend.liquidGlass) {
            let a = elevated ? (hovered ? 0.44 : 0.32) : (hovered ? 0.36 : 0.22);
            return Qt.alpha(c, a);
        }
        return hovered ? ThemeBackend.surface1 : c;
    }

    function cardBorder(active, accent) {
        if (active) return Qt.alpha(accent || ThemeBackend.mauve, 0.6);
        return Qt.rgba(1, 1, 1, ThemeBackend.liquidGlass ? 0.12 : 0.07);
    }

    function showToast(msg) {
        root.statusToast = msg;
        toastTimer.restart();
    }

    function evalCalc(expr) {
        let clean = String(expr || "").trim();
        root.calcInvalid = false;
        if (clean === "") { calcResult = ""; return; }
        if (!/^[0-9+\-*/().,%\s^]+$/.test(clean)) {
            calcResult = "Invalid";
            root.calcInvalid = true;
            return;
        }
        try {
            let jsExpr = clean.replace(/\^/g, "**");
            let val = Function('"use strict"; return (' + jsExpr + ')')();
            if (typeof val === "number" && isFinite(val)) {
                calcResult = String(Math.round(val * 1000000) / 1000000);
            } else {
                calcResult = "Error";
                root.calcInvalid = true;
            }
        } catch (e) {
            calcResult = "…";
        }
    }

    function copyCalcResult() {
        if (root.calcResult === "" || root.calcInvalid || root.calcResult === "…") return;
        Quickshell.execDetached(["wl-copy", "--", root.calcResult]);
        root.copied = true;
        copiedTimer.restart();
        root.showToast("Copied " + root.calcResult);
    }

    function insertCalcToken(tok) {
        if (tok === "()") {
            let openCnt = (calcIn.text.match(/\(/g) || []).length;
            let closeCnt = (calcIn.text.match(/\)/g) || []).length;
            calcIn.insert(calcIn.cursorPosition, openCnt > closeCnt ? ")" : "(");
        } else {
            calcIn.insert(calcIn.cursorPosition, tok);
        }
        calcIn.forceActiveFocus();
    }

    function setGameMode(on) {
        gameMode = on;
        if (typeof ThemeBackend !== "undefined") ThemeBackend.gameModeOverride = on;
        if (on) {
            Quickshell.execDetached(["hyprctl", "eval", "hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false }, rounding = 0 }, general = { gaps_in = 0, gaps_out = 0 } })"]);
            root.showToast("Game Mode enabled");
        } else {
            Quickshell.execDetached(["hyprctl", "reload"]);
            root.showToast("Game Mode disabled");
        }
    }

    function toggleGameMode() {
        setGameMode(!gameMode);
    }

    function syncGameMode() {
        gameModeStateCheck.running = false;
        gameModeStateCheck.running = true;
    }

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

    Timer { id: copiedTimer; interval: 1500; onTriggered: root.copied = false }
    Timer { id: toastTimer; interval: 1800; onTriggered: root.statusToast = "" }

    Component.onCompleted: syncGameMode()

    ColumnLayout {
        id: col
        width: root.width
        spacing: root.s(12)

        // ── 1. Header ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(30)
                Layout.preferredHeight: root.s(30)
                radius: root.s(9)
                color: Qt.alpha(ThemeBackend.mauve, 0.18)
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.mauve, 0.35)
                Text {
                    anchors.centerIn: parent
                    text: "󰖷"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(15)
                    color: ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: "Quick Tools"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Text {
                    text: root.statusToast !== ""
                        ? ("✓ " + root.statusToast)
                        : "Calculator, toggles & Hyprland utilities"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: root.statusToast !== "" ? ThemeBackend.green : ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Active status badge
            Rectangle {
                visible: root.gameMode || root.nightLightOn
                readonly property color pillCol: root.gameMode ? ThemeBackend.mauve : ThemeBackend.yellow
                implicitWidth: pillRow.implicitWidth + root.s(12)
                implicitHeight: root.s(22)
                radius: root.s(11)
                color: Qt.alpha(pillCol, 0.18)
                border.width: 1
                border.color: Qt.alpha(pillCol, 0.4)
                RowLayout {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: root.s(4)
                    Rectangle { width: root.s(6); height: root.s(6); radius: root.s(3); color: parent.parent.pillCol }
                    Text {
                        text: root.gameMode ? "GAME" : "NIGHT"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8)
                        font.bold: true
                        color: parent.parent.pillCol
                    }
                }
            }
        }

        // ── 2. Quick Calculator Card ──
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: calcCol.implicitHeight + root.s(20)
            radius: root.s(13)
            color: root.cardBg(calcIn.activeFocus, false)
            border.width: 1
            border.color: root.cardBorder(calcIn.activeFocus, ThemeBackend.mauve)
            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            ColumnLayout {
                id: calcCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(10)
                spacing: root.s(8)

                // Card label bar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    Text { text: "󰪚"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: ThemeBackend.mauve }
                    Text {
                        text: "CALCULATOR"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9)
                        font.bold: true
                        font.letterSpacing: 0.8
                        color: ThemeBackend.mauve
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        visible: calcIn.text.length > 0
                        Layout.preferredWidth: root.s(20)
                        Layout.preferredHeight: root.s(20)
                        radius: root.s(6)
                        color: calcClrMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.22) : Qt.rgba(1, 1, 1, 0.06)
                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(10)
                            color: calcClrMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0
                        }
                        MouseArea {
                            id: calcClrMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { calcIn.text = ""; calcIn.forceActiveFocus(); }
                        }
                    }
                }

                // Expression Input
                TextInput {
                    id: calcIn
                    Layout.fillWidth: true
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(15)
                    selectionColor: Qt.alpha(ThemeBackend.mauve, 0.35)
                    selectedTextColor: ThemeBackend.text
                    selectByMouse: true
                    clip: true
                    onTextChanged: root.evalCalc(text)
                    onAccepted: root.copyCalcResult()

                    Text {
                        anchors.fill: parent
                        visible: parent.text === ""
                        text: "e.g. (1920 * 1080) / 2"
                        color: ThemeBackend.overlay0
                        font: parent.font
                        elide: Text.ElideRight
                    }
                }

                // Proper horizontal divider
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Qt.rgba(1, 1, 1, 0.08)
                }

                // Result + Copy row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(8)

                    Text {
                        text: root.calcResult !== "" ? "=" : "Enter expression"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.calcResult !== "" ? root.s(15) : root.s(10.5)
                        color: ThemeBackend.overlay0
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.calcResult
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(17)
                        font.bold: true
                        color: root.calcInvalid ? ThemeBackend.red : ThemeBackend.mauve
                        elide: Text.ElideRight
                        MouseArea {
                            anchors.fill: parent
                            enabled: root.calcResult !== "" && !root.calcInvalid && root.calcResult !== "…"
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.copyCalcResult()
                        }
                    }

                    Rectangle {
                        visible: root.calcResult !== "" && !root.calcInvalid && root.calcResult !== "…"
                        implicitWidth: cpRow.implicitWidth + root.s(14)
                        implicitHeight: root.s(24)
                        radius: root.s(7)
                        color: root.copied
                            ? Qt.alpha(ThemeBackend.green, 0.24)
                            : (copyMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.28) : Qt.alpha(ThemeBackend.mauve, 0.14))
                        border.width: 1
                        border.color: root.copied ? Qt.alpha(ThemeBackend.green, 0.55) : Qt.alpha(ThemeBackend.mauve, 0.4)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            id: cpRow
                            anchors.centerIn: parent
                            spacing: root.s(5)
                            Text {
                                text: root.copied ? "󰄬" : "󰆏"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(10.5)
                                color: root.copied ? ThemeBackend.green : ThemeBackend.mauve
                            }
                            Text {
                                text: root.copied ? "Copied" : "Copy"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9.5)
                                font.bold: true
                                color: root.copied ? ThemeBackend.green : ThemeBackend.mauve
                            }
                        }

                        MouseArea {
                            id: copyMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copyCalcResult()
                        }
                    }
                }

                // Quick Operator Chips
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(4)
                    Repeater {
                        model: ["+", "-", "*", "/", "()", "^", "%"]
                        delegate: Rectangle {
                            required property string modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(22)
                            radius: root.s(6)
                            color: opMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : Qt.rgba(1, 1, 1, 0.05)
                            border.width: 1
                            border.color: opMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.45) : Qt.rgba(1, 1, 1, 0.06)
                            Behavior on color { ColorAnimation { duration: 110 } }
                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10.5)
                                font.bold: true
                                color: opMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext1
                            }
                            MouseArea {
                                id: opMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.insertCalcToken(modelData)
                            }
                        }
                    }
                }
            }
        }

        // ── 3. Session Toggles (Game Mode & Night Light) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            Text { text: "󰔡"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: ThemeBackend.blue }
            Text {
                text: "SESSION MODES"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9)
                font.bold: true
                font.letterSpacing: 0.8
                color: ThemeBackend.subtext0
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: root.s(8)
            columnSpacing: root.s(8)

            Repeater {
                model: [
                    {
                        id: "gamemode",
                        icon: "󰊗",
                        label: "Game Mode",
                        sub: root.gameMode ? "Effects off · Max FPS" : "Boost performance",
                        active: root.gameMode,
                        accent: ThemeBackend.mauve
                    },
                    {
                        id: "nightlight",
                        icon: "󰖔",
                        label: "Night Light",
                        sub: root.nightLightOn ? "Warm filter active" : "Warm the screen",
                        active: root.nightLightOn,
                        accent: ThemeBackend.yellow
                    }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(74)
                    radius: root.s(12)
                    color: modelData.active
                        ? Qt.alpha(modelData.accent, ThemeBackend.liquidGlass ? 0.28 : 0.22)
                        : root.cardBg(false, togMa.containsMouse)
                    border.width: 1
                    border.color: modelData.active
                        ? Qt.alpha(modelData.accent, 0.72)
                        : root.cardBorder(togMa.containsMouse, modelData.accent)
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: root.s(10)
                        spacing: root.s(6)

                        RowLayout {
                            Layout.fillWidth: true

                            Rectangle {
                                width: root.s(26)
                                height: root.s(26)
                                radius: root.s(8)
                                color: modelData.active ? modelData.accent : Qt.alpha(modelData.accent, 0.16)
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.icon
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(13)
                                    color: modelData.active ? ThemeBackend.crust : modelData.accent
                                }
                            }

                            Item { Layout.fillWidth: true }

                            // Animated Pill Switch
                            Rectangle {
                                width: root.s(32)
                                height: root.s(18)
                                radius: root.s(9)
                                color: modelData.active ? modelData.accent : Qt.rgba(1, 1, 1, 0.12)
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Rectangle {
                                    width: root.s(12)
                                    height: root.s(12)
                                    radius: root.s(6)
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: modelData.active ? (parent.width - width - root.s(3)) : root.s(3)
                                    color: modelData.active ? ThemeBackend.crust : ThemeBackend.subtext1
                                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11.5)
                                font.bold: true
                                color: ThemeBackend.text
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.sub
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(8.5)
                                color: modelData.active ? modelData.accent : ThemeBackend.subtext0
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        id: togMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.id === "gamemode") {
                                root.toggleGameMode();
                            } else if (modelData.id === "nightlight") {
                                if (typeof Gamma !== "undefined" && typeof Gamma.setEnabled === "function") {
                                    let nextState = !Gamma.isAnyEnabled();
                                    Gamma.setEnabled("", nextState);
                                    root.showToast(nextState ? "Night Light enabled" : "Night Light disabled");
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── 4. Capture & Hyprland Actions Grid ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            Text { text: "󰹑"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: ThemeBackend.mauve }
            Text {
                text: "CAPTURE & HYPRLAND"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9)
                font.bold: true
                font.letterSpacing: 0.8
                color: ThemeBackend.subtext0
            }
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: root.s(8)
            columnSpacing: root.s(8)

            Repeater {
                model: [
                    { id: "screenshot", icon: "󰹑", label: "Screenshot",      sub: "Capture screen",    accent: ThemeBackend.blue },
                    { id: "record",     icon: "󰑋", label: "Record Screen",   sub: "Capture video",     accent: ThemeBackend.red },
                    { id: "ocr",        icon: "󰗊", label: "Screen OCR",      sub: "Extract text",      accent: ThemeBackend.mauve },
                    { id: "color",      icon: "󰈊", label: "Color Picker",    sub: "Pick hex color",    accent: ThemeBackend.green },
                    { id: "reload",     icon: "󰑐", label: "Reload Hyprland", sub: "Reapply config",    accent: ThemeBackend.yellow },
                    { id: "settings",   icon: "󰒓", label: "Shell Settings",  sub: "Open preferences",  accent: ThemeBackend.subtext1 }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(58)
                    radius: root.s(12)
                    color: root.cardBg(tMa.containsMouse, tMa.containsMouse)
                    border.width: 1
                    border.color: root.cardBorder(tMa.containsMouse, modelData.accent)
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Behavior on border.color { ColorAnimation { duration: 120 } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.s(9)
                        spacing: root.s(9)

                        Rectangle {
                            Layout.preferredWidth: root.s(32)
                            Layout.preferredHeight: root.s(32)
                            radius: root.s(9)
                            color: Qt.alpha(modelData.accent, tMa.containsMouse ? 0.28 : 0.15)
                            border.width: 1
                            border.color: Qt.alpha(modelData.accent, tMa.containsMouse ? 0.5 : 0.22)
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(15)
                                color: modelData.accent
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: root.s(1)
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: ThemeBackend.text
                                elide: Text.ElideRight
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.sub
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(8.5)
                                color: ThemeBackend.subtext0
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
                            if (id === "color") {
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
                                root.showToast("Hyprland reloaded");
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