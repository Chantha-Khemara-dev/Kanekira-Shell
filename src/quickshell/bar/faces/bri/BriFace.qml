import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("bri")
    readonly property bool isChristmasStyle: briStyle === "christmas"
    readonly property bool isBrutalStyle: briStyle === "brutal"

    function festiveFill(base, active) {
        if (!isChristmasStyle || active) return base;
        return Qt.tint(base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.2));
    }

    property string briStyle: {
        if (widget && widget !== root && widget.briStyle !== undefined) return widget.briStyle;
        if (module && module.variant) return String(module.variant);
        if (module && module.briStyle !== undefined) return module.briStyle;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (bs.briStyle) return bs.briStyle;
        }
        return "button";
    }

    property bool showIcon: {
        if (widget && widget !== root && widget.briShowIcon !== undefined) return widget.briShowIcon;
        if (widget && widget !== root && widget.showIcon !== undefined) return widget.showIcon;
        if (module && module.briShowIcon !== undefined) return module.briShowIcon;
        if (module && module.showIcon !== undefined) return module.showIcon;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (bs.briShowIcon !== undefined) return Boolean(bs.briShowIcon);
        }
        return true;
    }

    property bool showPercent: {
        if (widget && widget !== root && widget.briShowPercent !== undefined) return widget.briShowPercent;
        if (widget && widget !== root && widget.showPercent !== undefined) return widget.showPercent;
        if (module && module.briShowPercent !== undefined) return module.briShowPercent;
        if (module && module.showPercent !== undefined) return module.showPercent;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (bs.briShowPercent !== undefined) return Boolean(bs.briShowPercent);
        }
        return true;
    }

    property int sysBri: root.isPreview ? 65 : (typeof OsdController !== "undefined" ? OsdController.sysBrightness : 50)
    property string briPercent: sysBri + "%"
    property string briIcon: sysBri > 66 ? "󰃠" : (sysBri > 33 ? "󰃟" : "󰃞")
    readonly property bool isActive: sysBri > 0
    readonly property real briRatio: Math.max(0, Math.min(1, sysBri / 100.0))

    function setBrightness(pct) {
        let target = Math.max(0, Math.min(100, Math.round(pct)));
        Quickshell.execDetached(["serpantinum-core", "brightness", "set", target.toString()]);
    }

    property bool isDraggingBri: false
    property bool showLayout: (!barWindow || isPreview) ? true : (isVertical ? ((!module || module.moduleActive) && barWindow.isStartupReady && barWindow.isDataReady) : false)
    readonly property var briPill: pillLoader.item

    readonly property real pillLength: pillLoader.item ? (isVertical ? pillLoader.item.height : pillLoader.item.width) : 0
    readonly property real textLength: isVertical ? textLayout.implicitHeight : textLayout.implicitWidth

    property real targetLength: {
        if (module && !module.moduleActive) return 0;
        if (root.briStyle === "text") {
            return (textLength > 0) ? (textLength + s(root.isCompact ? (isVertical ? 14 : 12) : 16)) : 0;
        }
        return (pillLength > 0) ? (pillLength + s(root.isCompact ? 8 : 10)) : 0;
    }
    property bool isFaceVisible: showLayout && targetLength > 0

    function syncImplicitSize() {
        let cross = module ? module.thickness : (parent ? (isVertical ? parent.width : parent.height) : 0);
        implicitWidth = isVertical ? cross : targetLength;
        implicitHeight = isVertical ? targetLength : cross;
    }

    onTargetLengthChanged: syncImplicitSize()
    onIsVerticalChanged: syncImplicitSize()
    onModuleChanged: syncImplicitSize()
    onParentChanged: syncImplicitSize()

    Timer {
        running: true
        interval: 0
        onTriggered: root.syncImplicitSize()
    }

    Timer {
        running: !root.isVertical && !root.isPreview && (!module || module.moduleActive) && barWindow && barWindow.isStartupReady && barWindow.isDataReady
        interval: 100
        onTriggered: root.showLayout = true
    }

    transform: Translate {
        x: (root.isVertical || root.showLayout) ? 0 : s(60)
        Behavior on x { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
    }

    MouseArea {
        id: textMouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: root.briStyle === "text" && !root.isPreview
        acceptedButtons: Qt.LeftButton
        onClicked: root.togglePanel("brightness")

        property real wheelAccumulator: 0
        Timer {
            id: textWheelTimer
            interval: 200
            onTriggered: textMouseArea.wheelAccumulator = 0
        }

        onWheel: wheel => {
            if (root.isPreview) return;
            textWheelTimer.restart()
            textMouseArea.wheelAccumulator += wheel.angleDelta.y
            const threshold = 120
            if (Math.abs(textMouseArea.wheelAccumulator) >= threshold) {
                let steps = Math.trunc(textMouseArea.wheelAccumulator / threshold)
                textMouseArea.wheelAccumulator = textMouseArea.wheelAccumulator % threshold
                if (steps !== 0) root.setBrightness(root.sysBri + steps * 5)
            }
        }
    }

    AxisFlow {
        id: textLayout
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        visible: root.briStyle === "text"
        anchors.centerIn: parent
        spacing: root.isVertical ? s(root.isCompact ? 2 : 3) : s(root.isCompact ? 5 : 6)
        opacity: root.showLayout ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        Item {
            visible: root.showIcon
            width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
            height: root.isVertical ? textIcon.implicitHeight : width

            Text {
                id: textIcon
                anchors.centerIn: parent
                text: root.briIcon
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isCompact ? 14 : 15)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.mauve, 1.15) : (root.isActive ? ThemeBackend.mauve : ThemeBackend.subtext0)
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }

        Text {
            visible: root.showPercent
            text: root.briPercent
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12)
            font.bold: true
            color: textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Loader {
        id: pillLoader
        visible: root.briStyle !== "text"
        anchors.centerIn: parent
        sourceComponent: root.isBrutalStyle
            ? (root.isVertical ? sideBrutalComponent : topBrutalComponent)
            : (root.isVertical ? sideButtonComponent : topButtonComponent)
    }

    // Reusable crisp rounded-corner fill gauge for Neo-Brutal plate
    component BrutalGaugeFill: Canvas {
        id: gaugeCanvas
        property real fillRatio: root.briRatio
        property bool verticalFill: false
        property real cornerRadius: 6
        property real borderWidth: 2
        property color baseColor: "#fff8f0"
        property color fillColor: "#fee440"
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
            id: briPill
            property bool initAnimTrigger: root.isPreview

            height: s(root.isCompact ? 28 : 30)
            maxWidth: s(root.isCompact ? 96 : 100)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? root.briIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.showPercent ? root.briPercent : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            acceptedButtons: Qt.LeftButton
            accentColor: root.festiveFill(root.isActive ? ThemeBackend.stepSurface(ThemeBackend.mauve, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface1, root.isCompact ? 1.12 : 1.0), root.isActive)
            textColor: root.isActive ? ThemeBackend.onColor(accentColor) : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0)

            property real targetWidth: (root.showIcon || root.showPercent) ? implicitWidth : 0
            width: targetWidth
            Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !briPill.initAnimTrigger; interval: 250; onTriggered: briPill.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: briPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("brightness")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: briPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: briPill.isHoveredOrHighlighted
                    active: root.isActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 47
                    bulbColor: Festive.gold
                }
            }

            property real wheelAccumulator: 0
            Timer {
                id: briWheelTimer
                interval: 200
                onTriggered: briPill.wheelAccumulator = 0
            }

            onWheel: wheel => {
                if (root.isPreview) return;
                briWheelTimer.restart()
                briPill.wheelAccumulator += wheel.angleDelta.y
                const threshold = 120
                if (Math.abs(briPill.wheelAccumulator) >= threshold) {
                    let steps = Math.trunc(briPill.wheelAccumulator / threshold)
                    briPill.wheelAccumulator = briPill.wheelAccumulator % threshold
                    if (steps !== 0) root.setBrightness(root.sysBri + steps * 5)
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        IconButton {
            id: briSide
            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showPercent) ? s(root.isCompact ? 28 : 30) : 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            buttonIcon: root.showIcon ? root.briIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            accentColor: root.festiveFill(root.isActive ? ThemeBackend.stepSurface(ThemeBackend.mauve, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface1, root.isCompact ? 1.12 : 1.0), root.isActive)
            textColor: root.isActive ? ThemeBackend.onColor(accentColor) : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0)
            onClicked: root.togglePanel("brightness")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: briSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: briSide.isHoveredOrHighlighted
                    active: root.isActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 47
                    bulbColor: Festive.gold
                }
            }
        }
    }

    // Neo-Brutalism live gauge pill (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalBriPill
            property bool initAnimTrigger: root.isPreview
            readonly property bool isHoveredOrHighlighted: brutalMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real hPad: s(root.isCompact ? 8 : 10)
            readonly property real maxTotalWidth: s(root.isCompact ? 96 : 104)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color creamFill: brutalMouse.containsMouse ? "#ffffff" : "#fff8f0"
            readonly property color pastelAccent: ThemeBackend.luma(root.moduleAccent) < 0.45
                ? Qt.tint("#fff8f0", Qt.alpha(root.moduleAccent, 0.55))
                : root.moduleAccent
            readonly property color gaugeFill: brutalMouse.containsMouse ? Qt.lighter(pastelAccent, 1.05) : pastelAccent

            TextMetrics {
                id: brutalBriIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isCompact ? 13 : 14)
                text: root.showIcon ? root.briIcon : ""
            }

            TextMetrics {
                id: brutalBriPctMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: root.showPercent ? "100%" : ""
            }

            readonly property real iconW: root.showIcon ? Math.ceil(brutalBriIconMetrics.advanceWidth) : 0
            readonly property real textW: root.showPercent ? Math.ceil(brutalBriPctMetrics.advanceWidth) : 0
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
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !brutalBriPill.initAnimTrigger
                interval: 250
                onTriggered: brutalBriPill.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalBriPill.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                visible: brutalBriPill.plateW > 0
                x: brutalBriPill.liftSpace + brutalBriPill.shadowOffset
                y: brutalBriPill.liftSpace + brutalBriPill.shadowOffset
                width: brutalBriPill.plateW
                height: brutalBriPill.plateH
                radius: brutalBriPill.cornerRadius
                color: brutalBriPill.inkColor
            }

            // Main Neo-Brutal plate with proportional brightness fill
            Item {
                visible: brutalBriPill.plateW > 0
                x: brutalBriPill.plateShift
                y: brutalBriPill.plateShift
                width: brutalBriPill.plateW
                height: brutalBriPill.plateH

                Behavior on x { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                BrutalGaugeFill {
                    anchors.fill: parent
                    fillRatio: root.briRatio
                    verticalFill: false
                    cornerRadius: brutalBriPill.cornerRadius
                    borderWidth: brutalBriPill.borderSize
                    baseColor: brutalBriPill.creamFill
                    fillColor: brutalBriPill.gaugeFill
                    inkColor: brutalBriPill.inkColor
                }

                Row {
                    anchors.centerIn: parent
                    spacing: brutalBriPill.contentGap

                    Text {
                        visible: root.showIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.briIcon
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 13 : 14)
                        color: brutalBriPill.inkColor
                    }

                    Text {
                        visible: root.showPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.briPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        color: brutalBriPill.inkColor
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalBriPill.cornerRadius
                    color: "transparent"
                    border.width: brutalBriPill.borderSize
                    border.color: brutalBriPill.inkColor
                }
            }

            property real wheelAccumulator: 0
            Timer {
                id: brutalBriWheelTimer
                interval: 200
                onTriggered: brutalBriPill.wheelAccumulator = 0
            }

            MouseArea {
                id: brutalMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                onClicked: root.togglePanel("brightness")
                onWheel: wheel => {
                    if (root.isPreview) return;
                    brutalBriWheelTimer.restart();
                    brutalBriPill.wheelAccumulator += wheel.angleDelta.y;
                    const threshold = 120;
                    if (Math.abs(brutalBriPill.wheelAccumulator) >= threshold) {
                        let steps = Math.trunc(brutalBriPill.wheelAccumulator / threshold);
                        brutalBriPill.wheelAccumulator = brutalBriPill.wheelAccumulator % threshold;
                        if (steps !== 0) root.setBrightness(root.sysBri + steps * 5);
                    }
                }
            }
        }
    }

    // Neo-Brutalism live gauge button (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalBriSide
            readonly property bool isHoveredOrHighlighted: brutalSideMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color creamFill: brutalSideMouse.containsMouse ? "#ffffff" : "#fff8f0"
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
                visible: brutalBriSide.plateH > 0
                x: brutalBriSide.liftSpace + brutalBriSide.shadowOffset
                y: brutalBriSide.liftSpace + brutalBriSide.shadowOffset
                width: brutalBriSide.plateW
                height: brutalBriSide.plateH
                radius: brutalBriSide.cornerRadius
                color: brutalBriSide.inkColor
            }

            Item {
                visible: brutalBriSide.plateH > 0
                x: brutalBriSide.plateShift
                y: brutalBriSide.plateShift
                width: brutalBriSide.plateW
                height: brutalBriSide.plateH

                Behavior on x { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                BrutalGaugeFill {
                    anchors.fill: parent
                    fillRatio: root.briRatio
                    verticalFill: true
                    cornerRadius: brutalBriSide.cornerRadius
                    borderWidth: brutalBriSide.borderSize
                    baseColor: brutalBriSide.creamFill
                    fillColor: brutalBriSide.gaugeFill
                    inkColor: brutalBriSide.inkColor
                }

                Text {
                    anchors.centerIn: parent
                    text: root.showIcon ? root.briIcon : root.sysBri.toString()
                    font.family: root.showIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                    font.pixelSize: root.showIcon ? s(root.isCompact ? 13 : 14) : s(root.isCompact ? 9 : 10)
                    font.weight: root.showIcon ? Font.Normal : Font.Black
                    color: brutalBriSide.inkColor
                }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalBriSide.cornerRadius
                    color: "transparent"
                    border.width: brutalBriSide.borderSize
                    border.color: brutalBriSide.inkColor
                }
            }

            property real wheelAccumulator: 0
            Timer {
                id: brutalSideWheelTimer
                interval: 200
                onTriggered: brutalBriSide.wheelAccumulator = 0
            }

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton
                onClicked: root.togglePanel("brightness")
                onWheel: wheel => {
                    if (root.isPreview) return;
                    brutalSideWheelTimer.restart();
                    brutalBriSide.wheelAccumulator += wheel.angleDelta.y;
                    const threshold = 120;
                    if (Math.abs(brutalBriSide.wheelAccumulator) >= threshold) {
                        let steps = Math.trunc(brutalBriSide.wheelAccumulator / threshold);
                        brutalBriSide.wheelAccumulator = brutalBriSide.wheelAccumulator % threshold;
                        if (steps !== 0) root.setBrightness(root.sysBri + steps * 5);
                    }
                }
            }
        }
    }
}