import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"

PanelWindow {
    id: placer

    WlrLayershell.namespace: "serpantinum-pos-placer"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: false

    property real notifX: 0.95
    property real notifY: 0.05
    property real osdX: 0.50
    property real osdY: 0.90
    property bool snapGrid: false
    property string activeTarget: "notifications"
    property string returnTab: "notifications"

    readonly property real activePosX: activeTarget === "osd" ? osdX : notifX
    readonly property real activePosY: activeTarget === "osd" ? osdY : notifY
    readonly property bool centerSnappedX: Math.abs(activePosX - 0.5) < 0.004
    readonly property bool centerSnappedY: Math.abs(activePosY - 0.5) < 0.004
    property bool anyPressed: false

    signal saved(real nx, real ny, real ox, real oy)
    signal cancelled()

    function _norm(val, fallback) {
        const n = Number(val);
        if (!isFinite(n)) return fallback;
        return Math.max(0.0, Math.min(1.0, n > 1.0 ? n / 100.0 : n));
    }

    function openCombined(tabKey) {
        const n = Config.getSetting("notifications", {});
        const o = Config.getSetting("osd", {});
        notifX = _norm(n ? n.horizontalPosition : 95, 0.95);
        notifY = _norm(n ? n.verticalPosition : 5, 0.05);
        osdX = _norm(o ? o.horizontalPosition : 50, 0.50);
        osdY = _norm(o ? o.verticalPosition : 90, 0.90);
        returnTab = tabKey || "notifications";
        activeTarget = (tabKey === "osd") ? "osd" : "notifications";
        visible = true;
    }

    function commitAndClose() {
        const nPctX = Math.round(notifX * 100);
        const nPctY = Math.round(notifY * 100);
        const oPctX = Math.round(osdX * 100);
        const oPctY = Math.round(osdY * 100);

        let curN = Object.assign({}, Config.getSetting("notifications", {}));
        curN.horizontalPosition = nPctX;
        curN.verticalPosition = nPctY;
        curN.position = "custom";
        Config.setSetting("notifications", curN);

        let curO = Object.assign({}, Config.getSetting("osd", {}));
        curO.horizontalPosition = oPctX;
        curO.verticalPosition = oPctY;
        curO.position = "custom";
        Config.setSetting("osd", curO);

        visible = false;
        saved(nPctX, nPctY, oPctX, oPctY);
        Quickshell.execDetached(["serpantinum", "settings", "open", returnTab]);
    }

    function cancelAndClose() {
        visible = false;
        cancelled();
        Quickshell.execDetached(["serpantinum", "settings", "open", returnTab]);
    }

    // Subtle overlay tint + Escape/Enter shortcuts
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.22)
        focus: placer.visible
        Keys.onEscapePressed: placer.cancelAndClose()
        Keys.onReturnPressed: placer.commitAndClose()
    }

    // Full-screen multi-cell Snap Grid (reaches screen edges)
    Item {
        anchors.fill: parent
        visible: placer.snapGrid

        Repeater {
            model: 41
            Rectangle {
                required property int index
                readonly property bool isCenter: index === 20
                readonly property bool isMajor: index % 4 === 0
                x: Math.round((index / 40) * (parent.width - 1))
                y: 0
                width: isCenter ? 2 : 1
                height: parent.height
                color: isCenter
                    ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.75)
                    : (isMajor ? ThemeBackend.subtleBorder(0.24) : ThemeBackend.subtleBorder(0.11))
            }
        }

        Repeater {
            model: 41
            Rectangle {
                required property int index
                readonly property bool isCenter: index === 20
                readonly property bool isMajor: index % 4 === 0
                x: 0
                y: Math.round((index / 40) * (parent.height - 1))
                width: parent.width
                height: isCenter ? 2 : 1
                color: isCenter
                    ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.75)
                    : (isMajor ? ThemeBackend.subtleBorder(0.24) : ThemeBackend.subtleBorder(0.11))
            }
        }
    }

    // Magnetic Center Alignment Guides (when dragging near 50% with Snap Grid OFF)
    Rectangle {
        visible: !placer.snapGrid && placer.anyPressed && placer.centerSnappedX
        x: Math.round(parent.width * 0.5)
        y: 0
        width: 2
        height: parent.height
        color: "#a6e3a1"
        opacity: 0.85
    }
    Rectangle {
        visible: !placer.snapGrid && placer.anyPressed && placer.centerSnappedY
        x: 0
        y: Math.round(parent.height * 0.5)
        width: parent.width
        height: 2
        color: "#a6e3a1"
        opacity: 0.85
    }

    // Floating Control Bar (auto-moves to bottom if OSD/Notif is near top-center)
    Rectangle {
        readonly property bool topCenterOccupied: (placer.osdY < 0.22 && Math.abs(placer.osdX - 0.5) < 0.25)
            || (placer.notifY < 0.22 && Math.abs(placer.notifX - 0.5) < 0.25)
        anchors.horizontalCenter: parent.horizontalCenter
        y: topCenterOccupied ? (parent.height - height - 92) : 56
        Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        height: 42
        width: barRow.implicitWidth + 24
        radius: 12
        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.92)
        border.width: 1
        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.16)
        z: 20

        RowLayout {
            id: barRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                text: "Notif " + Math.round(placer.notifX * 100) + "%," + Math.round(placer.notifY * 100) + "%"
                    + "  ·  OSD " + Math.round(placer.osdX * 100) + "%," + Math.round(placer.osdY * 100) + "%"
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: 12
                font.bold: true
            }

            Rectangle {
                height: 28; width: snapTxt.implicitWidth + 16; radius: 8
                color: placer.snapGrid ? ThemeBackend.mauve : ThemeBackend.surface1
                Text { id: snapTxt; anchors.centerIn: parent; text: "Snap Grid"; color: placer.snapGrid ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: 11; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: placer.snapGrid = !placer.snapGrid }
            }

            Rectangle {
                height: 28; width: cancelTxt.implicitWidth + 16; radius: 8
                color: ThemeBackend.surface1
                Text { id: cancelTxt; anchors.centerIn: parent; text: "Cancel"; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: 11; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: placer.cancelAndClose() }
            }

            Rectangle {
                height: 28; width: doneTxt.implicitWidth + 20; radius: 8
                color: "#a6e3a1"
                Text { id: doneTxt; anchors.centerIn: parent; text: "Done"; color: ThemeBackend.crust; font.family: ThemeBackend.fontFamily; font.pixelSize: 11; font.bold: true }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: placer.commitAndClose() }
            }
        }
    }

    // 1. Draggable Notification Popup Card
    Rectangle {
        id: notifCard
        readonly property real pad: 4
        width: 360
        height: 88
        x: pad + placer.notifX * Math.max(0, parent.width - width - pad * 2)
        y: pad + placer.notifY * Math.max(0, parent.height - height - pad * 2)
        radius: 11
        color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.92)
        border.width: 2
        border.color: notifMa.pressed ? "#a6e3a1" : ThemeBackend.mauve
        z: placer.activeTarget === "notifications" ? 10 : 5

        RowLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            Rectangle {
                width: 38; height: 38; radius: 10
                color: Qt.alpha(ThemeBackend.mauve, 0.2)
                Text { anchors.centerIn: parent; text: "󰂚"; color: ThemeBackend.mauve; font.family: ThemeBackend.iconFont; font.pixelSize: 18 }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text { text: "Notification Popup"; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: 13; font.bold: true }
                Text { text: "Drag to place notifications"; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: 11 }
            }
        }

        MouseArea {
            id: notifMa
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real startMouseX: 0
            property real startMouseY: 0
            property real startCardX: 0
            property real startCardY: 0

            onPressed: (mouse) => {
                placer.activeTarget = "notifications";
                placer.anyPressed = true;
                const pt = mapToItem(placer.contentItem, mouse.x, mouse.y);
                startMouseX = pt.x; startMouseY = pt.y;
                startCardX = notifCard.x; startCardY = notifCard.y;
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return;
                const pt = mapToItem(placer.contentItem, mouse.x, mouse.y);
                const maxW = Math.max(1, placer.width - notifCard.width - notifCard.pad * 2);
                const maxH = Math.max(1, placer.height - notifCard.height - notifCard.pad * 2);
                let nx = Math.max(0.0, Math.min(1.0, (startCardX + (pt.x - startMouseX) - notifCard.pad) / maxW));
                let ny = Math.max(0.0, Math.min(1.0, (startCardY + (pt.y - startMouseY) - notifCard.pad) / maxH));
                if (placer.snapGrid) { nx = Math.round(nx * 40) / 40; ny = Math.round(ny * 40) / 40; }
                else { if (Math.abs(nx - 0.5) < 0.015) nx = 0.5; if (Math.abs(ny - 0.5) < 0.015) ny = 0.5; }
                placer.notifX = nx;
                placer.notifY = ny;
            }
            onReleased: placer.anyPressed = false
            onCanceled: placer.anyPressed = false
        }
    }

    // 2. Draggable Volume / Brightness OSD Card
    Rectangle {
        id: osdCard
        readonly property real pad: 4
        width: 280
        height: 68
        x: pad + placer.osdX * Math.max(0, parent.width - width - pad * 2)
        y: pad + placer.osdY * Math.max(0, parent.height - height - pad * 2)
        radius: 11
        color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.92)
        border.width: 2
        border.color: osdMa.pressed ? "#a6e3a1" : "#74c7ec"
        z: placer.activeTarget === "osd" ? 10 : 5

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Rectangle {
                width: 34; height: 34; radius: 9
                color: Qt.alpha("#74c7ec", 0.2)
                Text { anchors.centerIn: parent; text: "󰕾"; color: "#74c7ec"; font.family: ThemeBackend.iconFont; font.pixelSize: 16 }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text { text: "Volume / Brightness OSD"; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: 12; font.bold: true }
                Text { text: "Drag to place OSD"; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: 11 }
            }
        }

        MouseArea {
            id: osdMa
            anchors.fill: parent
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            property real startMouseX: 0
            property real startMouseY: 0
            property real startCardX: 0
            property real startCardY: 0

            onPressed: (mouse) => {
                placer.activeTarget = "osd";
                placer.anyPressed = true;
                const pt = mapToItem(placer.contentItem, mouse.x, mouse.y);
                startMouseX = pt.x; startMouseY = pt.y;
                startCardX = osdCard.x; startCardY = osdCard.y;
            }
            onPositionChanged: (mouse) => {
                if (!pressed) return;
                const pt = mapToItem(placer.contentItem, mouse.x, mouse.y);
                const maxW = Math.max(1, placer.width - osdCard.width - osdCard.pad * 2);
                const maxH = Math.max(1, placer.height - osdCard.height - osdCard.pad * 2);
                let nx = Math.max(0.0, Math.min(1.0, (startCardX + (pt.x - startMouseX) - osdCard.pad) / maxW));
                let ny = Math.max(0.0, Math.min(1.0, (startCardY + (pt.y - startMouseY) - osdCard.pad) / maxH));
                if (placer.snapGrid) { nx = Math.round(nx * 40) / 40; ny = Math.round(ny * 40) / 40; }
                else { if (Math.abs(nx - 0.5) < 0.015) nx = 0.5; if (Math.abs(ny - 0.5) < 0.015) ny = 0.5; }
                placer.osdX = nx;
                placer.osdY = ny;
            }
            onReleased: placer.anyPressed = false
            onCanceled: placer.anyPressed = false
        }
    }
}
