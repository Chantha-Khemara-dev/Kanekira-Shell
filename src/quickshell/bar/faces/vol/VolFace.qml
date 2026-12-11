import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    property string moduleKey: "vol"
    property bool isInput: false
    readonly property var audioNode: isInput ? Audio.defaultSource : Audio.defaultSink
    readonly property string panelTab: isInput ? "inputs" : "outputs"

    readonly property color moduleAccent: themeAccent(moduleKey)

    property string volStyle: String(readSetting(moduleKey + "Style", moduleKey + ".style", "button"))
    property bool showIcon: Boolean(readSetting(moduleKey + "ShowIcon", moduleKey + ".showIcon", true))
    property bool showPercent: Boolean(readSetting(moduleKey + "ShowPercent", moduleKey + ".showPercent", true))
    property real lineThickness: Number(readSetting(moduleKey + "LineThickness", moduleKey + ".lineThickness", 2))
    readonly property bool isCircleStyle: volStyle === "circle"
    readonly property bool isBrutalStyle: volStyle === "brutal"

    pillStyle: volStyle
    revealDelay: isVertical ? 0 : 100
    acceptedTextButtons: Qt.LeftButton | Qt.RightButton
    pillSourceComponent: root.isBrutalStyle
        ? (root.isVertical ? sideBrutalComponent : topBrutalComponent)
        : (root.isCircleStyle ? circleComponent : (root.isVertical ? sideButtonComponent : topButtonComponent))

    property real sysVolume: isPreview ? 65 : (audioNode && audioNode.audio ? Math.round(audioNode.audio.volume * 100) : 0)
    property bool isMuted: isPreview ? false : (audioNode && audioNode.audio ? audioNode.audio.muted : false)
    property string volPercent: sysVolume + "%"
    property string volIcon: isInput ? (isMuted || sysVolume === 0 ? "󰍭" : "󰍬") : (isMuted || sysVolume === 0 ? "󰖁" : (sysVolume > 50 ? "󰕾" : "󰖀"))
    property bool sysMuted: isMuted

    property bool isDraggingVol: false
    property bool isSoundActive: !isMuted && sysVolume > 0
    readonly property real volRatio: isSoundActive ? Math.max(0, Math.min(1, sysVolume / 100.0)) : 0
    readonly property var volPill: pillLoader.item

    WheelStepper {
        id: volWheel
        threshold: 120
        resetInterval: 200
        onStepped: delta => {
            if (root.isPreview || !root.audioNode) return;
            let newVol = Math.max(0, Math.min(100, root.sysVolume + (delta * 5)));
            Audio.setVolume(root.audioNode, newVol);
        }
    }

    onTextClicked: mouse => {
        if (mouse.button === Qt.RightButton) {
            if (root.audioNode) Audio.toggleMute(root.audioNode);
        } else {
            root.togglePanel("volume", root.panelTab);
        }
    }

    onTextWheel: wheel => volWheel.feed(wheel.angleDelta.y)

    Item {
        visible: root.showIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.volIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.moduleAccent, 1.15) : (root.isSoundActive ? root.moduleAccent : ThemeBackend.subtext0)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: root.showPercent
        text: root.volPercent
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // Reusable crisp rounded-corner fill gauge for Neo-Brutal plate
    component BrutalGaugeFill: Canvas {
        id: gaugeCanvas
        property real fillRatio: root.volRatio
        property bool verticalFill: false
        property real cornerRadius: 6
        property real borderWidth: 2
        property color baseColor: "#fff8f0"
        property color fillColor: "#f4b998"
        property color inkColor: "#141417"

        Behavior on fillRatio { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        function cssColor(c) {
            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a.toFixed(3) + ")";
        }

        function roundedRectPath(ctx, x, y, w, h, r) {
            const rr = Math.min(r, w / 2, h / 2);
            ctx.beginPath();
            ctx.moveTo(x + rr, y);
            ctx.lineTo(x + w - rr, y);
            ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
            ctx.lineTo(x + w, y + h - rr);
            ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
            ctx.lineTo(x + rr, y + h);
            ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
            ctx.lineTo(x, y + rr);
            ctx.quadraticCurveTo(x, y, x + rr, y);
            ctx.closePath();
        }

        onFillRatioChanged: requestPaint()
        onBaseColorChanged: requestPaint()
        onFillColorChanged: requestPaint()
        onInkColorChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            const inset = borderWidth * 0.5;
            const w = Math.max(0, width - borderWidth);
            const h = Math.max(0, height - borderWidth);
            const r = Math.max(1, cornerRadius - inset);

            ctx.save();
            roundedRectPath(ctx, inset, inset, w, h, r);
            ctx.clip();

            ctx.fillStyle = cssColor(baseColor);
            ctx.fillRect(inset, inset, w, h);

            if (fillRatio > 0.005) {
                ctx.fillStyle = cssColor(fillColor);
                if (verticalFill) {
                    const fh = h * fillRatio;
                    const fy = inset + (h - fh);
                    ctx.fillRect(inset, fy, w, fh);
                    if (fillRatio < 0.985 && fh > 2) {
                        ctx.strokeStyle = cssColor(inkColor);
                        ctx.lineWidth = 1.4;
                        ctx.beginPath();
                        ctx.moveTo(inset, fy);
                        ctx.lineTo(inset + w, fy);
                        ctx.stroke();
                    }
                } else {
                    const fw = w * fillRatio;
                    ctx.fillRect(inset, inset, fw, h);
                    if (fillRatio < 0.985 && fw > 2) {
                        ctx.strokeStyle = cssColor(inkColor);
                        ctx.lineWidth = 1.4;
                        ctx.beginPath();
                        ctx.moveTo(inset + fw, inset);
                        ctx.lineTo(inset + fw, inset + h);
                        ctx.stroke();
                    }
                }
            }

            ctx.restore();
        }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: volPill
            property bool initAnimTrigger: root.isPreview
            property bool isActive: root.isSoundActive

            height: s(root.isCompact ? 28 : 30)
            maxWidth: s(root.isCompact ? 96 : 100)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? root.volIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.showPercent ? root.volPercent : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            accentColor: root.festiveFill(isActive ? ThemeBackend.stepSurface(root.moduleAccent, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface1, root.isCompact ? 1.12 : 1.0), isActive)
            textColor: isActive ? ThemeBackend.onColor(accentColor) : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0)

            property real targetWidth: (root.showIcon || root.showPercent) ? implicitWidth : 0
            width: targetWidth
            Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !volPill.initAnimTrigger; interval: 250; onTriggered: volPill.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: volPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("volume", root.panelTab)
            onRightClicked: if (!root.isPreview && root.audioNode) Audio.toggleMute(root.audioNode)
            onWheel: wheel => volWheel.feed(wheel.angleDelta.y)

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: volPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: volPill.isHoveredOrHighlighted
                    active: volPill.isActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 37
                    bulbColor: Festive.green
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        IconButton {
            id: volSide
            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showPercent) ? s(root.isCompact ? 28 : 30) : 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            buttonIcon: root.showIcon ? root.volIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            accentColor: root.festiveFill(root.isSoundActive ? ThemeBackend.stepSurface(root.moduleAccent, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface1, root.isCompact ? 1.12 : 1.0), root.isSoundActive)
            textColor: root.isSoundActive ? ThemeBackend.onColor(accentColor) : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0)
            onClicked: root.togglePanel("volume", root.panelTab)

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: volSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: volSide.isHoveredOrHighlighted
                    active: root.isSoundActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 37
                    bulbColor: Festive.green
                }
            }
        }
    }

    // Neo-Brutalism live gauge pill (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalVolPill
            property bool initAnimTrigger: root.isPreview
            property bool isActive: root.isSoundActive
            readonly property bool isHoveredOrHighlighted: brutalMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real hPad: s(root.isCompact ? 8 : 10)
            readonly property real maxTotalWidth: s(root.isCompact ? 96 : 104)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color creamBase: isActive
                ? (brutalMouse.containsMouse ? "#ffffff" : "#fff8f0")
                : (brutalMouse.containsMouse ? "#f5ede2" : "#e9dfd3")
            readonly property color pastelAccent: ThemeBackend.luma(root.moduleAccent) < 0.45
                ? Qt.tint("#fff8f0", Qt.alpha(root.moduleAccent, 0.55))
                : root.moduleAccent
            readonly property color gaugeFill: brutalMouse.containsMouse ? Qt.lighter(pastelAccent, 1.05) : pastelAccent

            TextMetrics {
                id: brutalVolIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isCompact ? 13 : 14)
                text: root.showIcon ? root.volIcon : ""
            }

            TextMetrics {
                id: brutalVolPctMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: root.showPercent ? "100%" : ""
            }

            readonly property real iconW: root.showIcon ? Math.ceil(brutalVolIconMetrics.advanceWidth) : 0
            readonly property real textW: root.showPercent ? Math.ceil(brutalVolPctMetrics.advanceWidth) : 0
            readonly property real contentGap: (root.showIcon && root.showPercent) ? s(5) : 0
            readonly property real rawPlateW: (root.showIcon || root.showPercent)
                ? (hPad * 2 + iconW + contentGap + textW)
                : 0
            readonly property real clampedPlateW: Math.min(maxTotalWidth - extraSpace, rawPlateW)

            height: s(root.isCompact ? 28 : 30)
            implicitHeight: height
            implicitWidth: clampedPlateW > 0 ? (clampedPlateW + extraSpace) : 0
            width: implicitWidth
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !brutalVolPill.initAnimTrigger
                interval: 250
                onTriggered: brutalVolPill.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalVolPill.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                visible: brutalVolPill.plateW > 0
                x: brutalVolPill.liftSpace + brutalVolPill.shadowOffset
                y: brutalVolPill.liftSpace + brutalVolPill.shadowOffset
                width: brutalVolPill.plateW
                height: brutalVolPill.plateH
                radius: brutalVolPill.cornerRadius
                color: brutalVolPill.inkColor
            }

            // Main Neo-Brutal plate with proportional volume fill
            Item {
                visible: brutalVolPill.plateW > 0
                x: brutalVolPill.plateShift
                y: brutalVolPill.plateShift
                width: brutalVolPill.plateW
                height: brutalVolPill.plateH

                Behavior on x { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                BrutalGaugeFill {
                    anchors.fill: parent
                    fillRatio: root.volRatio
                    verticalFill: false
                    cornerRadius: brutalVolPill.cornerRadius
                    borderWidth: brutalVolPill.borderSize
                    baseColor: brutalVolPill.creamBase
                    fillColor: brutalVolPill.gaugeFill
                    inkColor: brutalVolPill.inkColor
                }

                Row {
                    anchors.centerIn: parent
                    spacing: brutalVolPill.contentGap
                    opacity: brutalVolPill.isActive ? 1.0 : 0.68
                    Behavior on opacity { NumberAnimation { duration: 140 } }

                    Text {
                        visible: root.showIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.volIcon
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 13 : 14)
                        color: brutalVolPill.inkColor
                    }

                    Text {
                        visible: root.showPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.volPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        color: brutalVolPill.inkColor
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalVolPill.cornerRadius
                    color: "transparent"
                    border.width: brutalVolPill.borderSize
                    border.color: brutalVolPill.inkColor
                }
            }

            MouseArea {
                id: brutalMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (!root.isPreview && root.audioNode) Audio.toggleMute(root.audioNode);
                    } else {
                        root.togglePanel("volume", root.panelTab);
                    }
                }
                onWheel: wheel => volWheel.feed(wheel.angleDelta.y)
            }
        }
    }

    // Neo-Brutalism live gauge button (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalVolSide
            property bool isActive: root.isSoundActive
            readonly property bool isHoveredOrHighlighted: brutalSideMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color creamBase: isActive
                ? (brutalSideMouse.containsMouse ? "#ffffff" : "#fff8f0")
                : (brutalSideMouse.containsMouse ? "#f5ede2" : "#e9dfd3")
            readonly property color pastelAccent: ThemeBackend.luma(root.moduleAccent) < 0.45
                ? Qt.tint("#fff8f0", Qt.alpha(root.moduleAccent, 0.55))
                : root.moduleAccent
            readonly property color gaugeFill: brutalSideMouse.containsMouse ? Qt.lighter(pastelAccent, 1.05) : pastelAccent

            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showPercent) ? s(root.isCompact ? 28 : 30) : 0
            implicitWidth: width
            implicitHeight: height

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalSideMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalSideMouse.containsMouse ? 0 : liftSpace)

            Rectangle {
                visible: brutalVolSide.plateH > 0
                x: brutalVolSide.liftSpace + brutalVolSide.shadowOffset
                y: brutalVolSide.liftSpace + brutalVolSide.shadowOffset
                width: brutalVolSide.plateW
                height: brutalVolSide.plateH
                radius: brutalVolSide.cornerRadius
                color: brutalVolSide.inkColor
            }

            Item {
                visible: brutalVolSide.plateH > 0
                x: brutalVolSide.plateShift
                y: brutalVolSide.plateShift
                width: brutalVolSide.plateW
                height: brutalVolSide.plateH

                Behavior on x { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                BrutalGaugeFill {
                    anchors.fill: parent
                    fillRatio: root.volRatio
                    verticalFill: true
                    cornerRadius: brutalVolSide.cornerRadius
                    borderWidth: brutalVolSide.borderSize
                    baseColor: brutalVolSide.creamBase
                    fillColor: brutalVolSide.gaugeFill
                    inkColor: brutalVolSide.inkColor
                }

                Text {
                    anchors.centerIn: parent
                    text: root.showIcon ? root.volIcon : Math.round(root.sysVolume).toString()
                    font.family: root.showIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                    font.pixelSize: root.showIcon ? s(root.isCompact ? 13 : 14) : s(root.isCompact ? 9 : 10)
                    font.weight: root.showIcon ? Font.Normal : Font.Black
                    color: brutalVolSide.inkColor
                    opacity: brutalVolSide.isActive ? 1.0 : 0.68
                    Behavior on opacity { NumberAnimation { duration: 140 } }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalVolSide.cornerRadius
                    color: "transparent"
                    border.width: brutalVolSide.borderSize
                    border.color: brutalVolSide.inkColor
                }
            }

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (!root.isPreview && root.audioNode) Audio.toggleMute(root.audioNode);
                    } else {
                        root.togglePanel("volume", root.panelTab);
                    }
                }
                onWheel: wheel => volWheel.feed(wheel.angleDelta.y)
            }
        }
    }

    Component {
        id: circleComponent

        Item {
            id: volCircle
            property bool initAnimTrigger: root.isPreview
            readonly property int circleSize: root.s(root.isCompact ? 22 : 28)
            readonly property bool showSidePercent: !root.isVertical && root.showIcon && root.showPercent
            readonly property bool hovered: circleMouse.containsMouse
            readonly property color ringColor: root.isSoundActive ? root.moduleAccent : ThemeBackend.subtext0

            property real animValue: initAnimTrigger ? Math.max(0, Math.min(1, root.sysVolume / 100)) : 0
            Behavior on animValue { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            width: circleRow.implicitWidth
            height: circleRow.implicitHeight

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !volCircle.initAnimTrigger; interval: 250; onTriggered: volCircle.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: volCircle.initAnimTrigger ? 0 : root.s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            Row {
                id: circleRow
                spacing: root.s(root.isCompact ? 5 : 6)

                Item {
                    width: volCircle.circleSize
                    height: volCircle.circleSize

                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real fillRatio: volCircle.animValue
                        property real strokeWidth: root.lineThickness * root.s(100) / 100
                        property real useSineWave: 0.0
                        property color accentColor: volCircle.hovered ? Qt.lighter(volCircle.ringColor, 1.15) : volCircle.ringColor
                        property vector4d params: Qt.vector4d(root.s(0.9), 0.0, 0.0, 0.0)

                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/circular_wave_gauge.frag.qsb"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.showIcon ? root.volIcon : Math.round(root.sysVolume).toString()
                        font.family: root.showIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                        font.pixelSize: root.showIcon ? root.s(root.isCompact ? 10 : 12) : root.s(root.isCompact ? 7.5 : 9)
                        font.bold: !root.showIcon
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: root.isSoundActive ? ThemeBackend.text : ThemeBackend.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }

                Text {
                    visible: volCircle.showSidePercent
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.volPercent
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(root.isCompact ? 11 : 12)
                    font.bold: true
                    color: volCircle.hovered ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
            }

            MouseArea {
                id: circleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: !root.isPreview
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (root.audioNode) Audio.toggleMute(root.audioNode);
                    } else {
                        root.togglePanel("volume", root.panelTab);
                    }
                }
                onWheel: wheel => volWheel.feed(wheel.angleDelta.y)
            }
        }
    }
}