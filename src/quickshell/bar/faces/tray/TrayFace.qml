import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("tray")

    readonly property bool isBottomBar: barWindow ? (barWindow.barPosition === "bottom") : false
    readonly property bool isRightAligned: module ? module.isRightAligned : true
    property bool isBottomAligned: true
    readonly property bool isEndAligned: isVertical ? isBottomAligned : isRightAligned

    property bool showLayout: false
    property bool trayExpanded: true

    readonly property string trayStyle: String(readSetting("trayStyle", "", "default"))
    readonly property bool isChristmas: trayStyle === "christmas"
    readonly property bool isHalloween: trayStyle === "halloween"
    readonly property bool isBrutal: trayStyle === "brutal"
    readonly property bool decorRunning: (isChristmas || isHalloween) && showLayout && root.visible && moduleActive && (!barWindow || barWindow.visible !== false)
    readonly property var decorKinds: ["hat", "holly", "snow", "bow", "star", "bell"]
    readonly property var halloweenKinds: ["pumpkin", "bat", "spider", "hat", "ghost", "web"]
    readonly property var christmasByCategory: ({ "music": "bell", "chat": "bow", "games": "hat", "network": "snow", "updates": "star" })
    readonly property var halloweenByCategory: ({ "music": "ghost", "chat": "bat", "games": "pumpkin", "network": "web", "updates": "spider" })
    readonly property var decorTints: [Festive.red, Festive.gold, Festive.blue, Festive.green]

    // Neo-Brutalism layout & theme tokens
    readonly property color brutalInk: "#1a1a1a"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalHoverTile: "#ffe66d"
    readonly property color brutalAccent: "#ff6b6b"
    readonly property real brutalBorder: Math.max(2, Math.round(s(2)))
    readonly property real brutalShadow: Math.max(2, Math.round(s(isCompact ? 2 : 3)))
    readonly property real brutalRadius: Math.round(s(isCompact ? 7 : 9))
    readonly property real brutalInnerPad: s(isCompact ? 3 : 4)
    readonly property real brutalOuterPad: s(isCompact ? 2 : 3)
    readonly property real brutalSlotSize: s(isCompact ? 20 : 22)
    readonly property real brutalIconSize: Math.round(s(isCompact ? 16 : 18))
    readonly property real brutalCrossSize: Math.round(s(isVertical ? (isCompact ? 32 : 36) : (isCompact ? 24 : 28)))

    function itemHash(text) {
        let h = 7;
        for (let i = 0; i < text.length; i++) h = (h * 31 + text.charCodeAt(i)) % 1000003;
        return h;
    }

    function decorCategory(text) {
        let t = text.toLowerCase();
        if (/spotify|music|player|audio|rhythmbox|mpd|easyeffects|pavucontrol|volume/.test(t)) return "music";
        if (/discord|vesktop|telegram|slack|signal|whatsapp|element|mail|thunderbird|chat|teams|zapzap/.test(t)) return "chat";
        if (/steam|game|lutris|heroic|bottles|prism|minecraft/.test(t)) return "games";
        if (/network|nm-applet|wifi|bluetooth|blueman|vpn|syncthing|cloud|dropbox|drive/.test(t)) return "network";
        if (/update|pamac|package|octopi|flatpak|store/.test(t)) return "updates";
        return "";
    }

    function decorKindFor(text, hash) {
        return christmasByCategory[decorCategory(text)] || decorKinds[hash % decorKinds.length];
    }

    function halloweenKindFor(text, hash) {
        return halloweenByCategory[decorCategory(text)] || halloweenKinds[hash % halloweenKinds.length];
    }

    readonly property real iconSize: s(isCompact ? 15 : 16)
    readonly property real cellSize: isBrutal ? brutalSlotSize : iconSize
    readonly property real itemSpacing: isBrutal ? s(isCompact ? 3 : 4) : s(isCompact ? 8 : 10)
    readonly property real iconPadding: s(isCompact ? 10 : 12)
    readonly property real toggleWidth: isBrutal ? brutalSlotSize : (iconSize + s(4))
    readonly property real totalPadding: iconPadding * 2
    readonly property int itemCount: (moduleActive && trayRepeater.count > 0) ? trayRepeater.count : 0

    readonly property real brutalFramePad: brutalInnerPad + brutalBorder
    readonly property real brutalContentLength: itemCount > 0
        ? (trayExpanded
            ? itemCount * cellSize + Math.max(0, itemCount - 1) * itemSpacing + itemSpacing + toggleWidth
            : toggleWidth)
        : 0

    property real targetLength: itemCount > 0
        ? (isBrutal
            ? (brutalContentLength + brutalFramePad * 2 + brutalShadow + brutalOuterPad * 2)
            : (trayExpanded
                ? itemCount * iconSize + Math.max(0, itemCount - 1) * itemSpacing + itemSpacing + toggleWidth + totalPadding
                : toggleWidth + totalPadding))
        : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    Component.onDestruction: {
        TrayMenuController.hide();
    }

    onVisibleChanged: {
        if (!visible) {
            TrayMenuController.hide();
        }
    }

    Connections {
        target: module || null
        function onModuleActiveChanged() {
            if (module && !module.moduleActive) {
                TrayMenuController.hide();
            }
        }
    }

    Connections {
        target: (barWindow && !root.isPreview) ? barWindow : null
        function onPositionChangingChanged() {
            if (barWindow && barWindow.positionChanging) {
                TrayMenuController.hide();
            }
        }
        function onBarPositionChanged() {
            TrayMenuController.hide();
        }
        function onIsRevealedChanged() {
            if (barWindow && !barWindow.isRevealed && !TrayMenuController.menuHovered) {
                TrayMenuController.hide();
            }
        }
    }

    Timer {
        running: root.moduleActive && barWindow && barWindow.isStartupReady && barWindow.isDataReady
        interval: 100
        onTriggered: root.showLayout = true
    }

    transform: Translate {
        x: (root.isVertical || root.showLayout) ? 0 : root.s(60)
        y: (!root.isVertical || root.showLayout) ? 0 : root.s(60)
        Behavior on x {
            enabled: barWindow && barWindow.startupCascadeFinished && !barWindow.positionChanging && (!module || !module.suppressAnimation)
            NumberAnimation { duration: 800; easing.type: Easing.OutQuint }
        }
        Behavior on y {
            enabled: barWindow && barWindow.startupCascadeFinished && !barWindow.positionChanging && (!module || !module.suppressAnimation)
            NumberAnimation { duration: 800; easing.type: Easing.OutQuint }
        }
    }

    // Neo-Brutalism outer frame & hard drop shadow behind trayLayout
    Item {
        id: brutalFrame
        z: 0
        visible: root.isBrutal && root.itemCount > 0

        readonly property real plateW: root.isVertical
            ? root.brutalCrossSize
            : (trayLayout.width + root.brutalFramePad * 2)
        readonly property real plateH: root.isVertical
            ? (trayLayout.height + root.brutalFramePad * 2)
            : root.brutalCrossSize

        x: root.isVertical
            ? Math.round((root.width - (plateW + root.brutalShadow)) / 2)
            : (trayLayout.x - root.brutalFramePad)
        y: root.isVertical
            ? (trayLayout.y - root.brutalFramePad)
            : Math.round((root.height - (plateH + root.brutalShadow)) / 2)
        width: plateW + root.brutalShadow
        height: plateH + root.brutalShadow

        // Hard drop shadow (គ្មាន Blur)
        Rectangle {
            x: root.brutalShadow
            y: root.brutalShadow
            width: brutalFrame.plateW
            height: brutalFrame.plateH
            radius: root.brutalRadius
            color: root.brutalInk
        }

        // Cream plate with bold black border
        Rectangle {
            x: 0
            y: 0
            width: brutalFrame.plateW
            height: brutalFrame.plateH
            radius: root.brutalRadius
            color: root.brutalCream
            border.width: root.brutalBorder
            border.color: root.brutalInk
        }
    }

    AxisFlow {
        id: trayLayout
        z: 1
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.verticalCenter: root.isVertical ? undefined : parent.verticalCenter
        anchors.verticalCenterOffset: (!root.isVertical && root.isBrutal) ? -Math.round(root.brutalShadow / 2) : 0
        anchors.left: (root.isVertical || root.isEndAligned) ? undefined : parent.left
        anchors.leftMargin: (root.isVertical || root.isEndAligned) ? 0 : (root.isBrutal ? (root.brutalOuterPad + root.brutalFramePad) : root.iconPadding)
        anchors.right: (root.isVertical || !root.isEndAligned) ? undefined : parent.right
        anchors.rightMargin: (root.isVertical || !root.isEndAligned) ? 0 : (root.isBrutal ? (root.brutalOuterPad + root.brutalShadow + root.brutalFramePad) : root.iconPadding)
        anchors.horizontalCenter: root.isVertical ? parent.horizontalCenter : undefined
        anchors.horizontalCenterOffset: (root.isVertical && root.isBrutal) ? -Math.round(root.brutalShadow / 2) : 0
        anchors.top: (!root.isVertical || root.isEndAligned) ? undefined : parent.top
        anchors.topMargin: (!root.isVertical || root.isEndAligned) ? 0 : (root.isBrutal ? (root.brutalOuterPad + root.brutalFramePad) : root.iconPadding)
        anchors.bottom: (!root.isVertical || !root.isEndAligned) ? undefined : parent.bottom
        anchors.bottomMargin: (!root.isVertical || !root.isEndAligned) ? 0 : (root.isBrutal ? (root.brutalOuterPad + root.brutalShadow + root.brutalFramePad) : root.iconPadding)
        spacing: root.trayExpanded ? root.itemSpacing : 0

        Repeater {
            id: trayRepeater
            model: root.moduleActive ? SystemTray.items : null

            onCountChanged: {
                if (count === 0) {
                    TrayMenuController.hide();
                }
            }

            delegate: Item {
                id: trayIcon
                width: root.trayExpanded ? root.cellSize : 0
                height: root.isVertical ? (root.trayExpanded ? root.cellSize : 0) : root.cellSize
                visible: root.trayExpanded

                readonly property string identity: modelData ? String(modelData.id || "") + " " + String(modelData.title || "") + " " + String(modelData.icon || "") : ""
                readonly property int identityHash: root.itemHash(identity)
                readonly property bool isPressed: trayMouse.pressed

                // Mini Neo-Brutal hover tile behind tray icon
                Item {
                    visible: root.isBrutal
                    anchors.fill: parent

                    readonly property real miniShadow: 2
                    readonly property real tileW: Math.max(0, width - miniShadow)
                    readonly property real tileH: Math.max(0, height - miniShadow)
                    readonly property real tileShift: trayIcon.isPressed ? miniShadow : 0

                    Rectangle {
                        visible: trayIcon.isHovered
                        x: parent.miniShadow
                        y: parent.miniShadow
                        width: parent.tileW
                        height: parent.tileH
                        radius: root.s(5)
                        color: root.brutalInk
                    }

                    Rectangle {
                        x: trayIcon.isHovered ? parent.tileShift : (parent.miniShadow * 0.5)
                        y: trayIcon.isHovered ? parent.tileShift : (parent.miniShadow * 0.5)
                        width: parent.tileW
                        height: parent.tileH
                        radius: root.s(5)
                        color: trayIcon.isHovered ? root.brutalHoverTile : "transparent"
                        border.width: trayIcon.isHovered ? 2 : 0
                        border.color: root.brutalInk

                        Behavior on x { NumberAnimation { duration: trayIcon.isPressed ? 50 : 85; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: trayIcon.isPressed ? 50 : 85; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 110 } }
                    }
                }

                Image {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: root.isBrutal
                        ? (trayIcon.isHovered ? (trayIcon.isPressed ? 0.75 : -0.75) : 0)
                        : 0
                    anchors.verticalCenterOffset: root.isBrutal
                        ? (trayIcon.isHovered ? (trayIcon.isPressed ? 0.75 : -0.75) : 0)
                        : 0
                    width: root.isBrutal ? root.brutalIconSize : parent.width
                    height: width
                    source: modelData.icon || ""
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(root.isBrutal ? root.brutalIconSize : root.iconSize, root.isBrutal ? root.brutalIconSize : root.iconSize)

                    Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }

                    layer.enabled: !root.isBrutal
                    layer.smooth: true
                    layer.effect: ShaderEffect {
                        property color accentColor: root.isBrutal
                            ? root.brutalInk
                            : ((ThemeBackend.isLight && ThemeBackend.luma(root.moduleAccent) > 0.45) ? ThemeBackend.text : root.moduleAccent)
                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/" + ((ThemeBackend.isLight || root.isBrutal) ? "icon_recolor_light.frag.qsb" : "icon_recolor.frag.qsb")
                    }
                }

                Loader {
                    active: root.isChristmas
                    sourceComponent: TrayChristmasDecor {
                        kind: root.decorKindFor(trayIcon.identity, trayIcon.identityHash)
                        u: root.s(1)
                        iconSize: root.iconSize
                        running: root.decorRunning
                        hovered: trayIcon.isHovered
                        seed: trayIcon.identityHash
                        tint: root.decorTints[(trayIcon.identityHash >> 3) % root.decorTints.length]
                    }
                }

                Loader {
                    active: root.isHalloween
                    sourceComponent: TrayHalloweenDecor {
                        kind: root.halloweenKindFor(trayIcon.identity, trayIcon.identityHash)
                        u: root.s(1)
                        iconSize: root.iconSize
                        running: root.decorRunning
                        hovered: trayIcon.isHovered
                        seed: trayIcon.identityHash
                        tintIndex: trayIcon.identityHash >> 3
                    }
                }

                property bool isHovered: trayMouse.containsMouse
                property bool initAnimTrigger: false
                opacity: initAnimTrigger
                    ? (root.isBrutal ? 1.0 : (isHovered ? 1.0 : (ThemeBackend.isLight ? 0.95 : (root.isCompact ? 0.9 : 0.8))))
                    : 0.0
                scale: initAnimTrigger ? (root.isBrutal ? 1.0 : (isHovered ? 1.15 : 1.0)) : 0.0

                Component.onCompleted: {
                    if (barWindow && !barWindow.startupCascadeFinished) {
                        trayAnimTimer.interval = index * 45 + 180;
                        if (root.moduleActive) trayAnimTimer.start();
                    } else {
                        initAnimTrigger = true;
                    }
                }

                Component.onDestruction: {
                    if (trayMouse.containsMouse) {
                        TrayMenuController.itemExited();
                    }
                    let idStr = (modelData && modelData.id !== undefined && modelData.id !== null && String(modelData.id).length > 0) ? String(modelData.id) : String(index);
                    if (TrayMenuController.activeItemId === idStr) {
                        TrayMenuController.hide();
                    }
                }

                Timer {
                    id: trayAnimTimer
                    running: false
                    repeat: false
                    onTriggered: trayIcon.initAnimTrigger = true
                }

                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                function openMenu(action) {
                    TrayMenuController.cancelHide();
                    let pt = root.anchorPointFor(trayIcon);
                    let scr = (barWindow && barWindow.screen) ? barWindow.screen : null;
                    let idStr = (modelData && modelData.id !== undefined && modelData.id !== null && String(modelData.id).length > 0) ? String(modelData.id) : String(index);
                    let spanStart = barWindow ? (root.isVertical ? barWindow.currentBarMinY : barWindow.currentBarMinX) : 0;
                    let spanEnd = barWindow ? (root.isVertical ? barWindow.currentBarMaxY : barWindow.currentBarMaxX) : 0;

                    if (action === "toggle") {
                        TrayMenuController.toggle(idStr, scr, pt.x, pt.y, root.isVertical && root.isRightBar, !root.isVertical && root.isBottomBar, root.isVertical, spanStart, spanEnd);
                    } else {
                        TrayMenuController.itemEntered(idStr, scr, pt.x, pt.y, root.isVertical && root.isRightBar, !root.isVertical && root.isBottomBar, root.isVertical, spanStart, spanEnd);
                    }
                }

                MouseArea {
                    id: trayMouse
                    anchors.fill: parent
                    anchors.margins: root.isBrutal ? -root.s(1.5) : -root.s(4)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onEntered: {
                        trayIcon.openMenu("show");
                    }

                    onExited: {
                        TrayMenuController.itemExited();
                    }

                    onClicked: mouse => {
                        if (mouse.button === Qt.LeftButton) {
                            if (modelData.isMenuOnly || modelData.onlyMenu) {
                                trayIcon.openMenu("toggle");
                            } else if (typeof modelData.activate === "function") {
                                modelData.activate();
                            }
                        } else if (mouse.button === Qt.MiddleButton) {
                            if (typeof modelData.secondaryActivate === "function") {
                                modelData.secondaryActivate();
                            }
                        } else if (mouse.button === Qt.RightButton) {
                            if (modelData.menu) {
                                trayIcon.openMenu("toggle");
                            } else if (typeof modelData.contextMenu === "function") {
                                modelData.contextMenu(mouse.x, mouse.y);
                            } else if (typeof modelData.activate === "function") {
                                modelData.activate();
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: trayToggle
            width: root.toggleWidth
            height: root.cellSize
            visible: root.itemCount > 0

            // Default / Christmas toggle background
            Rectangle {
                visible: !root.isBrutal
                anchors.fill: parent
                radius: height / 2
                color: root.isChristmas
                    ? Qt.alpha(Festive.green, trayToggleMouse.containsMouse ? 0.42 : 0.26)
                    : (trayToggleMouse.containsMouse ? Qt.alpha(root.moduleAccent, 0.25) : "transparent")
                border.width: (trayToggleMouse.containsMouse || root.isChristmas) ? 1 : 0
                border.color: root.isChristmas
                    ? Qt.alpha(trayToggleMouse.containsMouse ? Festive.gold : Festive.snow, trayToggleMouse.containsMouse ? 0.82 : 0.48)
                    : Qt.alpha(root.moduleAccent, 0.55)
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 180 } }
            }

            // Neo-Brutal tactile toggle button
            Item {
                visible: root.isBrutal
                anchors.fill: parent

                readonly property real btnShadow: 2
                readonly property real btnW: Math.max(0, width - btnShadow)
                readonly property real btnH: Math.max(0, height - btnShadow)
                readonly property real btnShift: trayToggleMouse.pressed ? btnShadow : 0

                Rectangle {
                    x: parent.btnShadow
                    y: parent.btnShadow
                    width: parent.btnW
                    height: parent.btnH
                    radius: root.s(5)
                    color: root.brutalInk
                }

                Rectangle {
                    x: parent.btnShift
                    y: parent.btnShift
                    width: parent.btnW
                    height: parent.btnH
                    radius: root.s(5)
                    color: trayToggleMouse.containsMouse ? root.brutalHoverTile : root.brutalAccent
                    border.width: 2
                    border.color: root.brutalInk

                    Behavior on x { NumberAnimation { duration: trayToggleMouse.pressed ? 50 : 85; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: trayToggleMouse.pressed ? 50 : 85; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
            }

            Loader {
                active: root.isChristmas
                x: parent.width - width
                y: 0
                sourceComponent: TrayChristmasDecor {
                    kind: "holly"
                    u: root.s(1)
                    iconSize: root.iconSize
                    running: root.decorRunning
                    hovered: trayToggleMouse.containsMouse
                    seed: 431
                    tint: Festive.red
                }
            }

            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: root.isBrutal ? (trayToggleMouse.pressed ? 0.75 : -0.75) : 0
                anchors.verticalCenterOffset: root.isBrutal ? (trayToggleMouse.pressed ? 0.75 : -0.75) : 0
                text: root.isVertical
                    ? (root.trayExpanded ? "⌄" : "⌃")
                    : ((root.trayExpanded === root.isRightAligned) ? "󰅂" : "󰅁")
                color: root.isBrutal
                    ? root.brutalInk
                    : (root.isChristmas
                        ? (trayToggleMouse.containsMouse ? Festive.gold : Festive.snow)
                        : (trayToggleMouse.containsMouse ? ThemeBackend.text : ThemeBackend.subtext1))
                font.family: root.isVertical ? ThemeBackend.fontFamily : ThemeBackend.iconFont
                font.pixelSize: root.isBrutal ? root.s(11.5) : root.s(13)
                font.weight: root.isBrutal ? Font.Black : Font.Normal

                Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 55; easing.type: Easing.OutCubic } }
                Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 55; easing.type: Easing.OutCubic } }
            }

            MouseArea {
                id: trayToggleMouse
                anchors.fill: parent
                anchors.margins: root.isBrutal ? -root.s(1.5) : -root.s(3)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.trayExpanded = !root.trayExpanded;
                    TrayMenuController.hide();
                }
            }
        }
    }
}