import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"

PanelWindow {
    id: root

    readonly property bool isOpen: ShellLayoutEditorController.isVisible
    screen: ShellLayoutEditorController.targetScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    visible: isOpen
    color: "transparent"

    WlrLayershell.namespace: "serpantinum-shell-layout-editor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return Scaler.s(val); }

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { root.cfgRev++; }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var barCfg: { let _d = cfgRev; return (Config.getSetting("bar", {}) || {}); }
    readonly property var dockCfg: { let _d = cfgRev; return (Config.getSetting("dock", {}) || {}); }
    readonly property var sidebarCfg: { let _d = cfgRev; return (Config.getSetting("sidebar", {}) || {}); }
    readonly property var syspanelCfg: { let _d = cfgRev; return (Config.getSetting("syspanel", {}) || {}); }

    readonly property string barPos: barCfg.position || "top"
    readonly property string dockPos: dockCfg.position || "bottom"
    readonly property bool dockEnabled: dockCfg.enabled !== false
    readonly property string sidebarPos: sidebarCfg.position || "left"
    readonly property int sidebarWidth: Math.max(360, Math.min(1600, Number(sidebarCfg.width) || 440))
    readonly property string syspanelPos: syspanelCfg.position || (sidebarPos === "right" ? "left" : "right")
    readonly property int syspanelWidth: Math.max(360, Math.min(1600, Number(syspanelCfg.width) || 500))

    property string draggingTarget: "" // "bar", "dock", "sidebar", "syspanel"
    property string hoverEdge: ""      // "top", "bottom", "left", "right"

    function setBarPos(pos) {
        let b = Object.assign({}, Config.getSetting("bar", {}));
        b.position = pos;
        Config.setSetting("bar", b);
    }

    function setDockPos(pos) {
        let d = Object.assign({}, Config.getSetting("dock", {}));
        d.position = pos;
        Config.setSetting("dock", d);
    }

    function setDockEnabled(en) {
        let d = Object.assign({}, Config.getSetting("dock", {}));
        d.enabled = en;
        Config.setSetting("dock", d);
    }

    function setSidebarPos(pos) {
        let sb = Object.assign({}, Config.getSetting("sidebar", {}));
        sb.position = pos;
        Config.setSetting("sidebar", sb);
        // Auto-swap right panel to opposite edge so they don't overlap
        let sp = Object.assign({}, Config.getSetting("syspanel", {}));
        sp.position = (pos === "left") ? "right" : "left";
        Config.setSetting("syspanel", sp);
    }

    function setSidebarWidth(w) {
        let sb = Object.assign({}, Config.getSetting("sidebar", {}));
        sb.width = Math.max(360, Math.min(1600, Math.round(w / 10) * 10));
        Config.setSetting("sidebar", sb);
    }

    function setSyspanelPos(pos) {
        let sp = Object.assign({}, Config.getSetting("syspanel", {}));
        sp.position = pos;
        Config.setSetting("syspanel", sp);
        let sb = Object.assign({}, Config.getSetting("sidebar", {}));
        sb.position = (pos === "left") ? "right" : "left";
        Config.setSetting("sidebar", sb);
    }

    function setSyspanelWidth(w) {
        let sp = Object.assign({}, Config.getSetting("syspanel", {}));
        sp.width = Math.max(360, Math.min(1600, Math.round(w / 10) * 10));
        Config.setSetting("syspanel", sp);
    }

    function edgeFromPoint(px, py, allowTopBottom) {
        let nx = px / Math.max(1, root.width);
        let ny = py / Math.max(1, root.height);
        if (!allowTopBottom) return nx < 0.5 ? "left" : "right";
        let dTop = ny, dBot = 1 - ny, dLeft = nx, dRight = 1 - nx;
        let m = Math.min(dTop, dBot, dLeft, dRight);
        if (m === dTop) return "top";
        if (m === dBot) return "bottom";
        if (m === dLeft) return "left";
        return "right";
    }

    onIsOpenChanged: {
        if (isOpen) keyCatcher.forceActiveFocus();
    }

    Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: ShellLayoutEditorController.hide()
    }

    // Dimmed editing backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.58)
    }

    // ── Magnetic Edge Drop Zones (visible while dragging) ──
    Repeater {
        model: [
            { edge: "top",    x: 0, y: 0, w: root.width, h: root.s(56) },
            { edge: "bottom", x: 0, y: root.height - root.s(56), w: root.width, h: root.s(56) },
            { edge: "left",   x: 0, y: 0, w: root.s(72), h: root.height },
            { edge: "right",  x: root.width - root.s(72), y: 0, w: root.s(72), h: root.height }
        ]
        delegate: Rectangle {
            required property var modelData
            readonly property bool allowed: root.draggingTarget !== "" && ((root.draggingTarget !== "sidebar" && root.draggingTarget !== "syspanel") || modelData.edge === "left" || modelData.edge === "right")
            readonly property bool active: allowed && root.hoverEdge === modelData.edge
            visible: allowed
            x: modelData.x; y: modelData.y; width: modelData.w; height: modelData.h
            color: active
                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.35)
                : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.18)
            border.width: active ? 2 : 1
            border.color: active ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.15)
            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: modelData.edge.toUpperCase()
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.Bold
                color: active ? ThemeBackend.text : ThemeBackend.subtext0
            }
        }
    }

    // ── Draggable Bar Handle ──
    Rectangle {
        id: barProxy
        readonly property bool vertical: root.barPos === "left" || root.barPos === "right"
        readonly property real baseX: root.barPos === "right" ? (root.width - width - root.s(12)) : root.s(12)
        readonly property real baseY: root.barPos === "bottom" ? (root.height - height - root.s(12)) : root.s(12)
        width: vertical ? root.s(46) : (root.width - root.s(24))
        height: vertical ? (root.height - root.s(24)) : root.s(40)
        x: barDrag.pressed ? (barDrag.curX - width / 2) : baseX
        y: barDrag.pressed ? (barDrag.curY - height / 2) : baseY
        radius: root.s(12)
        color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, barDrag.containsMouse || barDrag.pressed ? 0.32 : 0.20)
        border.width: 2
        border.color: ThemeBackend.mauve

        Row {
            anchors.centerIn: parent
            spacing: root.s(6)
            Text { text: "󰖲"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(15); color: ThemeBackend.text }
            Text {
                visible: !barProxy.vertical
                text: "Bar (" + root.barPos + ") — Drag to any edge"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.DemiBold
                color: ThemeBackend.text
            }
        }

        MouseArea {
            id: barDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real curX: 0
            property real curY: 0
            onPressed: mouse => {
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x; curY = p.y;
                root.draggingTarget = "bar";
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, true);
            }
            onPositionChanged: mouse => {
                if (!pressed) return;
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x; curY = p.y;
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, true);
            }
            onReleased: {
                if (root.hoverEdge !== "") root.setBarPos(root.hoverEdge);
                root.draggingTarget = "";
                root.hoverEdge = "";
            }
        }
    }

    // ── Draggable Sidebar Handle (with edge width resize!) ──
    Rectangle {
        id: sbProxy
        readonly property real baseX: root.sidebarPos === "right" ? (root.width - width - root.s(14)) : root.s(14)
        readonly property real baseY: root.s(70)
        width: root.s(root.sidebarWidth)
        height: root.height - root.s(150)
        x: sbDrag.pressed ? Math.max(0, Math.min(root.width - width, sbDrag.curX - width / 2)) : baseX
        y: baseY
        radius: root.s(16)
        color: Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, sbDrag.containsMouse || sbDrag.pressed ? 0.24 : 0.14)
        border.width: 2
        border.color: ThemeBackend.blue

        Column {
            anchors.centerIn: parent
            spacing: root.s(6)
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰕮"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(26); color: ThemeBackend.blue }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Sidebar (" + root.sidebarPos + " · " + root.sidebarWidth + "px)"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                font.weight: Font.Bold
                color: ThemeBackend.text
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Drag panel to Left / Right · Drag inner edge to resize"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                color: ThemeBackend.subtext0
            }
        }

        MouseArea {
            id: sbDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real curX: 0
            onPressed: mouse => {
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x;
                root.draggingTarget = "sidebar";
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, false);
            }
            onPositionChanged: mouse => {
                if (!pressed) return;
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x;
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, false);
            }
            onReleased: {
                if (root.hoverEdge === "left" || root.hoverEdge === "right") root.setSidebarPos(root.hoverEdge);
                root.draggingTarget = "";
                root.hoverEdge = "";
            }
        }

        // Width resize grip on inner edge
        Rectangle {
            width: root.s(8)
            height: root.s(64)
            radius: root.s(4)
            anchors.verticalCenter: parent.verticalCenter
            x: root.sidebarPos === "left" ? (parent.width - width - root.s(4)) : root.s(4)
            color: resizeMa.containsMouse || resizeMa.pressed ? ThemeBackend.mauve : ThemeBackend.blue

            MouseArea {
                id: resizeMa
                anchors.fill: parent
                anchors.margins: -root.s(6)
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                property real startX: 0
                property real startW: 440
                onPressed: mouse => {
                    let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                    startX = p.x;
                    startW = root.sidebarWidth;
                }
                onPositionChanged: mouse => {
                    if (!pressed) return;
                    let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                    let dx = (p.x - startX) / Math.max(0.5, Scaler.scale || 1);
                    let nextW = root.sidebarPos === "left" ? (startW + dx) : (startW - dx);
                    root.setSidebarWidth(nextW);
                }
            }
        }
    }

    // ── Draggable Right Sidebar / System Panel Handle ──
    Rectangle {
        id: syspanelProxy
        readonly property real baseX: root.syspanelPos === "right" ? (root.width - width - root.s(14)) : root.s(14)
        readonly property real baseY: root.s(70)
        width: root.s(root.syspanelWidth)
        height: root.height - root.s(150)
        x: spDrag.pressed ? Math.max(0, Math.min(root.width - width, spDrag.curX - width / 2)) : baseX
        y: baseY
        radius: root.s(16)
        color: Qt.rgba(ThemeBackend.peach.r, ThemeBackend.peach.g, ThemeBackend.peach.b, spDrag.containsMouse || spDrag.pressed ? 0.24 : 0.14)
        border.width: 2
        border.color: ThemeBackend.peach

        Column {
            anchors.centerIn: parent
            spacing: root.s(6)
            Text { anchors.horizontalCenter: parent.horizontalCenter; text: "󰒓"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(26); color: ThemeBackend.peach }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Right Sidebar / System (" + root.syspanelPos + " · " + root.syspanelWidth + "px)"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                font.weight: Font.Bold
                color: ThemeBackend.text
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Drag to swap Left / Right · Drag inner edge to resize"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                color: ThemeBackend.subtext0
            }
        }

        MouseArea {
            id: spDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real curX: 0
            onPressed: mouse => {
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x;
                root.draggingTarget = "syspanel";
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, false);
            }
            onPositionChanged: mouse => {
                if (!pressed) return;
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x;
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, false);
            }
            onReleased: {
                if (root.hoverEdge === "left" || root.hoverEdge === "right") root.setSyspanelPos(root.hoverEdge);
                root.draggingTarget = "";
                root.hoverEdge = "";
            }
        }

        // Width resize grip on inner edge
        Rectangle {
            width: root.s(8)
            height: root.s(64)
            radius: root.s(4)
            anchors.verticalCenter: parent.verticalCenter
            x: root.syspanelPos === "left" ? (parent.width - width - root.s(4)) : root.s(4)
            color: spResizeMa.containsMouse || spResizeMa.pressed ? ThemeBackend.mauve : ThemeBackend.peach

            MouseArea {
                id: spResizeMa
                anchors.fill: parent
                anchors.margins: -root.s(6)
                hoverEnabled: true
                cursorShape: Qt.SizeHorCursor
                property real startX: 0
                property real startW: 500
                onPressed: mouse => {
                    let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                    startX = p.x;
                    startW = root.syspanelWidth;
                }
                onPositionChanged: mouse => {
                    if (!pressed) return;
                    let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                    let dx = (p.x - startX) / Math.max(0.5, Scaler.scale || 1);
                    let nextW = root.syspanelPos === "left" ? (startW + dx) : (startW - dx);
                    root.setSyspanelWidth(nextW);
                }
            }
        }
    }

    // ── Draggable Dock Handle ──
    Rectangle {
        id: dockProxy
        visible: root.dockEnabled
        readonly property bool vertical: root.dockPos === "left" || root.dockPos === "right"
        readonly property real baseX: root.dockPos === "left" ? root.s(14) : (root.dockPos === "right" ? root.width - width - root.s(14) : (root.width - width) / 2)
        readonly property real baseY: root.dockPos === "top" ? root.s(60) : (root.dockPos === "bottom" ? root.height - height - root.s(14) : (root.height - height) / 2)
        width: vertical ? root.s(54) : root.s(360)
        height: vertical ? root.s(320) : root.s(52)
        x: dockDrag.pressed ? (dockDrag.curX - width / 2) : baseX
        y: dockDrag.pressed ? (dockDrag.curY - height / 2) : baseY
        radius: root.s(16)
        color: Qt.rgba(ThemeBackend.green.r, ThemeBackend.green.g, ThemeBackend.green.b, dockDrag.containsMouse || dockDrag.pressed ? 0.30 : 0.18)
        border.width: 2
        border.color: ThemeBackend.green

        Row {
            anchors.centerIn: parent
            spacing: root.s(6)
            Text { text: "󰮯"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(16); color: ThemeBackend.text }
            Text {
                visible: !dockProxy.vertical
                text: "Dock (" + root.dockPos + ") — Drag to any edge"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.DemiBold
                color: ThemeBackend.text
            }
        }

        MouseArea {
            id: dockDrag
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real curX: 0
            property real curY: 0
            onPressed: mouse => {
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x; curY = p.y;
                root.draggingTarget = "dock";
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, true);
            }
            onPositionChanged: mouse => {
                if (!pressed) return;
                let p = mapToItem(root.contentItem, mouse.x, mouse.y);
                curX = p.x; curY = p.y;
                root.hoverEdge = root.edgeFromPoint(p.x, p.y, true);
            }
            onReleased: {
                if (root.hoverEdge !== "") root.setDockPos(root.hoverEdge);
                root.draggingTarget = "";
                root.hoverEdge = "";
            }
        }
    }

    // ── Center Floating Control Bar ──
    Rectangle {
        anchors.centerIn: parent
        implicitWidth: ctrlCol.implicitWidth + root.s(32)
        implicitHeight: ctrlCol.implicitHeight + root.s(26)
        radius: root.s(18)
        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)

        ColumnLayout {
            id: ctrlCol
            anchors.centerIn: parent
            spacing: root.s(12)

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "󰕰  Edit Shell Layout"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(16)
                font.weight: Font.Bold
                color: ThemeBackend.text
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Drag Bar, Dock, or Sidebar to any edge · Resize Sidebar from its inner handle"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                color: ThemeBackend.subtext0
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: root.s(8)

                ClickButton {
                    implicitHeight: root.s(34)
                    horizontalPadding: root.s(14)
                    cornerRadius: root.s(10)
                    buttonIcon: "󰮯"
                    buttonText: root.dockEnabled ? "Dock: ON" : "Dock: OFF"
                    textFontSize: root.s(11)
                    accentColor: root.dockEnabled ? ThemeBackend.green : ThemeBackend.surface0
                    textColor: root.dockEnabled ? ThemeBackend.crust : ThemeBackend.text
                    onClicked: root.setDockEnabled(!root.dockEnabled)
                }

                ClickButton {
                    implicitHeight: root.s(34)
                    horizontalPadding: root.s(14)
                    cornerRadius: root.s(10)
                    buttonIcon: "󰏫"
                    buttonText: "Edit Widgets"
                    textFontSize: root.s(11)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onClicked: {
                        ShellLayoutEditorController.hide();
                        Quickshell.execDetached(["serpantinum", "redactor"]);
                    }
                }

                ClickButton {
                    implicitHeight: root.s(34)
                    horizontalPadding: root.s(14)
                    cornerRadius: root.s(10)
                    buttonIcon: "󰒓"
                    buttonText: "Settings"
                    textFontSize: root.s(11)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onClicked: {
                        ShellLayoutEditorController.hide();
                        Quickshell.execDetached(["serpantinum", "settings"]);
                    }
                }

                ClickButton {
                    implicitHeight: root.s(34)
                    horizontalPadding: root.s(16)
                    cornerRadius: root.s(10)
                    buttonIcon: "󰄬"
                    buttonText: "Done"
                    textFontSize: root.s(11)
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    onClicked: ShellLayoutEditorController.hide()
                }
            }
        }
    }
}
