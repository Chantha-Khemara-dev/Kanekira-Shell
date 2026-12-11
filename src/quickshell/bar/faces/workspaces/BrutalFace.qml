import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

Item {
    id: brutalFaceRoot
    property var widget: null

    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false

    function sc(val) {
        return (widget && typeof widget.s === "function") ? widget.s(val) : val;
    }

    property real tileSize: sc(widget && widget.isCompact ? 20 : 24)
    property real tileRadius: sc(widget && widget.isCompact ? 5.5 : 6.5)
    property real layoutSpacing: sc(widget && widget.isCompact ? 4 : 5)
    property real maxShadow: Math.max(2, Math.round(sc(widget && widget.isCompact ? 2 : 3)))
    property real liftSpace: 1
    property real borderSize: Math.max(1.6, sc(2))

    // ពណ៌ និង Icon ផ្សេងៗគ្នាសម្រាប់ Workspace នីមួយៗ (អាចប្តូរលំដាប់បានតាមចិត្ត)
    readonly property color inkColor: "#141417"
    readonly property color creamBase: "#fff8f0"
    readonly property var tilePalette: [
        "#ff6b6b", // 1: Coral Red (Sparkle)
        "#fee440", // 2: Sunny Yellow (Bolt)
        "#4ecdc4", // 3: Mint Teal (Terminal)
        "#a370f7", // 4: Lavender (Heart)
        "#7da6e8", // 5: Sky Blue (Music)
        "#ff9f68", // 6: Peach (Star)
        "#f472b6", // 7: Pink (Moon)
        "#6ee7b7", // 8: Fresh Mint (Diamond)
        "#fbbf24"  // 9: Amber (Crown)
    ]
    readonly property var iconOrder: [
        "sparkle",
        "bolt",
        "terminal",
        "heart",
        "music",
        "star",
        "moon",
        "diamond",
        "crown"
    ]

    function isShown(index) {
        if (!widget)
            return false;
        if (typeof widget.isShown === "function")
            return widget.isShown(index);
        return true;
    }

    implicitWidth: wsLayout.implicitWidth
    implicitHeight: wsLayout.implicitHeight

    AxisFlow {
        id: wsLayout
        vertical: brutalFaceRoot.isVertical
        anchors.centerIn: parent
        spacing: brutalFaceRoot.layoutSpacing

        Repeater {
            model: widget ? widget.workspaceCount : 0

            delegate: Item {
                id: wsPill
                required property int index

                property bool isOccupied: widget ? widget.isOccupied(index) : false
                property bool isActive: widget ? (index === widget.activeIndex) : false
                property bool isHovered: wsPillMouse.containsMouse
                property bool isPressed: wsPillMouse.pressed
                property bool initAnimTrigger: false
                property bool shown: brutalFaceRoot.isShown(index)

                readonly property color wsColor: brutalFaceRoot.tilePalette[index % brutalFaceRoot.tilePalette.length]
                readonly property color softOccupiedColor: Qt.tint(brutalFaceRoot.creamBase, Qt.alpha(wsColor, 0.24))
                readonly property string wsIcon: brutalFaceRoot.iconOrder[index % brutalFaceRoot.iconOrder.length]

                readonly property real extraSpace: brutalFaceRoot.maxShadow + brutalFaceRoot.liftSpace
                readonly property real slotSize: brutalFaceRoot.tileSize + extraSpace

                visible: shown
                z: isActive ? 3 : (isHovered ? 2 : 1)

                width: brutalFaceRoot.isVertical ? slotSize : (shown ? slotSize : 0)
                height: brutalFaceRoot.isVertical ? (shown ? slotSize : 0) : slotSize

                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                readonly property bool isSolidCard: isActive || isOccupied || isHovered

                // កម្រាស់ស្រមោលរឹងតាមស្ថានភាព
                readonly property real shadowDepth: isActive
                    ? brutalFaceRoot.maxShadow
                    : (isHovered
                        ? brutalFaceRoot.maxShadow
                        : (isOccupied ? Math.max(1.5, brutalFaceRoot.maxShadow - 1) : 0))

                // ទីតាំងផ្ទៃកាត (Active ហើបខ្ពស់, ផ្អិបចូលស្រមោលពេលចុច)
                readonly property real plateOffset: isPressed
                    ? (brutalFaceRoot.liftSpace + shadowDepth)
                    : ((isActive || isHovered) ? 0 : brutalFaceRoot.liftSpace)

                // Hard drop shadow (គ្មាន Blur)
                Rectangle {
                    id: hardShadow
                    x: brutalFaceRoot.liftSpace + wsPill.shadowDepth
                    y: brutalFaceRoot.liftSpace + wsPill.shadowDepth
                    width: brutalFaceRoot.tileSize
                    height: brutalFaceRoot.tileSize
                    radius: brutalFaceRoot.tileRadius
                    color: brutalFaceRoot.inkColor
                    opacity: wsPill.shadowDepth > 0 ? 1.0 : 0.0

                    Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }

                // ផ្ទៃកាត Icon Neo-Brutal
                Rectangle {
                    id: plate
                    x: wsPill.plateOffset
                    y: wsPill.plateOffset
                    width: brutalFaceRoot.tileSize
                    height: brutalFaceRoot.tileSize
                    radius: brutalFaceRoot.tileRadius
                    border.width: wsPill.isSolidCard ? brutalFaceRoot.borderSize : 1.2
                    border.color: wsPill.isSolidCard ? brutalFaceRoot.inkColor : Qt.alpha(ThemeBackend.text, 0.22)
                    color: (wsPill.isActive || wsPill.isHovered)
                        ? wsPill.wsColor
                        : (wsPill.isOccupied
                            ? wsPill.softOccupiedColor
                            : Qt.alpha(ThemeBackend.surface0 !== undefined ? ThemeBackend.surface0 : "#27272a", 0.45))

                    Behavior on x { NumberAnimation { duration: wsPill.isPressed ? 55 : 95; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: wsPill.isPressed ? 55 : 95; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 130 } }

                    // Vector Icon គូរដោយ Canvas ដិតច្បាស់ដូចរូបគំរូ
                    Canvas {
                        id: iconCanvas
                        anchors.centerIn: parent
                        width: Math.round(brutalFaceRoot.tileSize * 0.72)
                        height: width
                        antialiasing: true

                        property string iconName: wsPill.wsIcon
                        property color strokeColor: wsPill.isSolidCard
                            ? brutalFaceRoot.inkColor
                            : Qt.alpha(ThemeBackend.text, 0.5)
                        property real strokeWidth: wsPill.isActive ? 2.1 : 1.85

                        function cssColor(c) {
                            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a.toFixed(3) + ")";
                        }

                        onStrokeColorChanged: requestPaint()
                        onStrokeWidthChanged: requestPaint()
                        onIconNameChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);

                            const s = Math.min(width, height) / 24.0;
                            ctx.save();
                            ctx.translate((width - 24 * s) / 2, (height - 24 * s) / 2);
                            ctx.scale(s, s);

                            const col = cssColor(strokeColor);
                            ctx.strokeStyle = col;
                            ctx.fillStyle = col;
                            ctx.lineWidth = strokeWidth;
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";

                            if (iconName === "sparkle") {
                                // ផ្កាយ ៤ ជ្រុង + សញ្ញាបូកតូចលើស្ដាំ + ចំណុចតូចក្រោមឆ្វេង
                                ctx.beginPath();
                                ctx.moveTo(10.5, 5.2);
                                ctx.quadraticCurveTo(10.5, 12.8, 18.0, 12.8);
                                ctx.quadraticCurveTo(10.5, 12.8, 10.5, 20.4);
                                ctx.quadraticCurveTo(10.5, 12.8, 3.0, 12.8);
                                ctx.quadraticCurveTo(10.5, 12.8, 10.5, 5.2);
                                ctx.closePath();
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.moveTo(18.2, 4.4);
                                ctx.lineTo(18.2, 8.2);
                                ctx.moveTo(16.3, 6.3);
                                ctx.lineTo(20.1, 6.3);
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(4.8, 19.0, 1.15, 0, Math.PI * 2);
                                ctx.fill();
                            } else if (iconName === "bolt") {
                                ctx.beginPath();
                                ctx.moveTo(13.6, 3.8);
                                ctx.lineTo(6.2, 13.4);
                                ctx.lineTo(11.6, 13.4);
                                ctx.lineTo(10.4, 20.2);
                                ctx.lineTo(17.8, 10.6);
                                ctx.lineTo(12.4, 10.6);
                                ctx.closePath();
                                ctx.stroke();
                            } else if (iconName === "terminal") {
                                ctx.beginPath();
                                ctx.moveTo(5.2, 7.6);
                                ctx.lineTo(10.4, 12.2);
                                ctx.lineTo(5.2, 16.8);
                                ctx.moveTo(12.2, 16.8);
                                ctx.lineTo(18.8, 16.8);
                                ctx.stroke();
                            } else if (iconName === "heart") {
                                ctx.beginPath();
                                ctx.moveTo(12.0, 19.4);
                                ctx.bezierCurveTo(12.0, 19.4, 4.4, 14.4, 4.4, 9.4);
                                ctx.bezierCurveTo(4.4, 6.4, 6.8, 4.8, 9.2, 5.4);
                                ctx.bezierCurveTo(10.8, 5.8, 11.7, 7.0, 12.0, 8.2);
                                ctx.bezierCurveTo(12.3, 7.0, 13.2, 5.8, 14.8, 5.4);
                                ctx.bezierCurveTo(17.2, 4.8, 19.6, 6.4, 19.6, 9.4);
                                ctx.bezierCurveTo(19.6, 14.4, 12.0, 19.4, 12.0, 19.4);
                                ctx.closePath();
                                ctx.stroke();
                            } else if (iconName === "music") {
                                ctx.beginPath();
                                ctx.moveTo(9.4, 17.2);
                                ctx.lineTo(9.4, 7.2);
                                ctx.lineTo(18.4, 5.2);
                                ctx.lineTo(18.4, 15.2);
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(7.2, 17.2, 2.2, 0, Math.PI * 2);
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(16.2, 15.2, 2.2, 0, Math.PI * 2);
                                ctx.stroke();
                            } else if (iconName === "star") {
                                const cx = 12, cy = 12.4, outerR = 8.0, innerR = 3.6;
                                ctx.beginPath();
                                for (let i = 0; i < 10; i++) {
                                    const r = (i % 2 === 0) ? outerR : innerR;
                                    const ang = -Math.PI / 2 + i * Math.PI / 5;
                                    const px = cx + r * Math.cos(ang);
                                    const py = cy + r * Math.sin(ang);
                                    if (i === 0) ctx.moveTo(px, py);
                                    else ctx.lineTo(px, py);
                                }
                                ctx.closePath();
                                ctx.stroke();
                            } else if (iconName === "moon") {
                                const r = 7.4;
                                const a1 = -0.38 * Math.PI;
                                const a2 = 0.22 * Math.PI;
                                ctx.beginPath();
                                ctx.arc(12, 12, r, a1, a2, true);
                                ctx.quadraticCurveTo(10.4, 13.4, 12 + r * Math.cos(a1), 12 + r * Math.sin(a1));
                                ctx.closePath();
                                ctx.stroke();
                            } else if (iconName === "diamond") {
                                ctx.beginPath();
                                ctx.moveTo(12, 4.4);
                                ctx.lineTo(19.6, 12);
                                ctx.lineTo(12, 19.6);
                                ctx.lineTo(4.4, 12);
                                ctx.closePath();
                                ctx.stroke();

                                ctx.beginPath();
                                ctx.arc(12, 12, 1.35, 0, Math.PI * 2);
                                ctx.fill();
                            } else {
                                // crown
                                ctx.beginPath();
                                ctx.moveTo(4.6, 17.2);
                                ctx.lineTo(4.6, 8.6);
                                ctx.lineTo(8.6, 12.2);
                                ctx.lineTo(12.0, 6.4);
                                ctx.lineTo(15.4, 12.2);
                                ctx.lineTo(19.4, 8.6);
                                ctx.lineTo(19.4, 17.2);
                                ctx.closePath();
                                ctx.stroke();
                            }

                            ctx.restore();
                        }
                    }
                }

                // Startup cascade ដូច NumbersFace.qml
                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    x: (!brutalFaceRoot.isVertical || wsPill.initAnimTrigger) ? 0 : brutalFaceRoot.sc(15)
                    y: (brutalFaceRoot.isVertical || wsPill.initAnimTrigger) ? 0 : brutalFaceRoot.sc(15)
                    Behavior on x { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }
                    Behavior on y { NumberAnimation { duration: 500; easing.type: Easing.OutBack } }
                }

                Component.onCompleted: {
                    if (widget && widget.barWindow && !widget.barWindow.startupCascadeFinished) {
                        animTimer.interval = index * 60;
                        if (widget.moduleActive) animTimer.start();
                    } else {
                        initAnimTrigger = true;
                    }
                }

                Timer {
                    id: animTimer
                    running: false
                    repeat: false
                    onTriggered: wsPill.initAnimTrigger = true
                }

                Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }

                MouseArea {
                    id: wsPillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (widget) widget.focusWorkspace(wsPill.index);
                    }
                }
            }
        }
    }
}