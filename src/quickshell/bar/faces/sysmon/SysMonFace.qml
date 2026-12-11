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

    property string circleStyle: String(readSetting("sysmonStyle", "sysmon.style", "wave"))
    readonly property bool isChristmas: circleStyle === "christmas"
    readonly property bool isBrutal: circleStyle === "brutal"
    readonly property bool useSineWave: circleStyle !== "circle" && !isBrutal
    property real lineThickness: Number(readSetting("sysmonLineThickness", "sysmon.lineThickness", 2))
    readonly property bool christmasRunning: isChristmas && isSysVisible && root.visible && (!barWindow || (barWindow.visible !== false && barWindow.isStartupReady !== false))

    // Neo-Brutalism design tokens
    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property real brutalBorder: Math.max(1.5, s(1.8))
    readonly property real brutalShadow: Math.max(2, Math.round(s(isCompact ? 2 : 2.5)))
    readonly property real brutalRadius: s(isCompact ? 5.5 : 6.5)

    property var activeStats: {
        if (widget && widget !== root && widget.sysmonStats !== undefined) return widget.sysmonStats;
        if (module && module.sysmonStats !== undefined) return module.sysmonStats;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (Array.isArray(bs.sysmonStats)) return bs.sysmonStats;
            if (bs.sysmon && Array.isArray(bs.sysmon.stats)) return bs.sysmon.stats;
            if (bs.sysmonShowCpu !== undefined || bs.sysmonShowRam !== undefined || bs.sysmonShowTemp !== undefined || bs.sysmonShowDisk !== undefined) {
                let stats = [];
                if (bs.sysmonShowCpu !== false) stats.push("cpu");
                if (bs.sysmonShowRam !== false) stats.push("ram");
                if (bs.sysmonShowTemp !== false) stats.push("temp");
                if (bs.sysmonShowDisk === true) stats.push("disk");
                return stats;
            }
        }
        return ["cpu", "ram", "temp"];
    }

    property bool showLayout: (!barWindow || isPreview) ? true : false
    property int circleSize: {
        let base = s(isCompact ? 22 : 28);
        if (!isChristmas || isVertical || height <= 0) return base;
        return Math.min(base, Math.floor((height - s(2)) / 1.2));
    }

    readonly property real brutalTileW: s(isCompact ? 24 : 28)
    readonly property real brutalTileH: s(isCompact ? 22 : 25)

    property bool isSysVisible: moduleActive && showLayout
    property color basePrimary: themeAccent("sysmon")

    SubscriptionGate {
        target: SysData
        wanted: root.isSysVisible
    }

    readonly property real layoutLength: isBrutal
        ? (isVertical ? brutalLayout.implicitHeight : brutalLayout.implicitWidth)
        : (isVertical ? sysLayout.implicitHeight : sysLayout.implicitWidth)
    property real targetLength: (moduleActive && layoutLength > 0)
        ? (layoutLength + s(isBrutal ? (isCompact ? 4 : 6) : (isCompact ? 8 : 10)))
        : 0
    property bool isFaceVisible: showLayout && targetLength > 0

    function syncImplicitSize() {
        let cross = isPreview
            ? s(36)
            : (module ? module.thickness : (parent ? (isVertical ? parent.width : parent.height) : s(36)));
        implicitWidth = isVertical ? cross : targetLength;
        implicitHeight = isVertical ? targetLength : cross;
    }

    onTargetLengthChanged: syncImplicitSize()
    onIsVerticalChanged: syncImplicitSize()
    onModuleChanged: syncImplicitSize()
    onParentChanged: syncImplicitSize()
    onIsPreviewChanged: syncImplicitSize()

    Component.onCompleted: Qt.callLater(root.syncImplicitSize)

    Timer {
        running: root.moduleActive && barWindow && barWindow.isStartupReady && barWindow.isDataReady && !root.showLayout
        interval: 100
        onTriggered: root.showLayout = true
    }

    transform: Translate {
        x: (root.isVertical || root.showLayout) ? 0 : root.s(60)
        y: (!root.isVertical || root.showLayout) ? 0 : root.s(60)
        Behavior on x { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
        Behavior on y { NumberAnimation { duration: 800; easing.type: Easing.OutQuint } }
    }

    // Reusable crisp rounded-corner fill gauge for Neo-Brutal tiles
    component BrutalStatFill: Canvas {
        id: statCanvas
        property real fillRatio: 0
        property real cornerRadius: 6
        property real borderWidth: 1.8
        property color baseColor: "#fff8f0"
        property color fillColor: "#7da6e8"
        property color inkColor: "#141417"

        Behavior on fillRatio { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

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
                const fh = h * fillRatio;
                const fy = inset + (h - fh);
                ctx.fillStyle = cssColor(fillColor);
                ctx.fillRect(inset, fy, w, fh);

                if (fillRatio < 0.985 && fh > 2) {
                    ctx.strokeStyle = cssColor(inkColor);
                    ctx.lineWidth = 1.3;
                    ctx.beginPath();
                    ctx.moveTo(inset, fy);
                    ctx.lineTo(inset + w, fy);
                    ctx.stroke();
                }
            }

            ctx.restore();
        }
    }

    component SysMonCircle: Rectangle {
        id: circleRoot
        property real value: 0
        property string textVal: ""
        property string icon: ""
        property color accentColor: root.basePrimary
        property bool showText: textVal !== ""
        property bool useSineWave: root.useSineWave
        property int sparkleIndex: 0
        property bool initAnimTrigger: (!barWindow || root.isPreview)

        property real animValue: initAnimTrigger ? value : 0
        Behavior on animValue { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

        property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

        implicitWidth: root.circleSize
        implicitHeight: root.circleSize
        width: implicitWidth
        height: implicitHeight
        radius: width / 2
        color: "transparent"

        Timer {
            running: root.moduleActive && root.showLayout && !initAnimTrigger
            interval: 150
            onTriggered: initAnimTrigger = true
        }

        opacity: initAnimTrigger ? 1.0 : 0.0
        transform: [
            Rotation {
                origin.x: circleRoot.width / 2
                origin.y: baubleLoader.item ? baubleLoader.item.pivotY : 0
                angle: baubleLoader.item ? baubleLoader.item.swing : 0
            },
            Translate {
                x: (!root.isVertical || initAnimTrigger) ? 0 : root.s(15)
                y: (root.isVertical || initAnimTrigger) ? 0 : root.s(15)
                Behavior on x { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
            }
        ]
        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        Loader {
            id: baubleLoader
            active: root.isChristmas
            anchors.fill: parent
            sourceComponent: Component {
                SysMonBauble {
                    value: circleRoot.fillRatio
                    u: root.s(root.isCompact ? 0.8 : 1)
                    running: root.christmasRunning
                    sparkleOffset: (circleRoot.sparkleIndex * 1300) % 3900
                    sparkleDelay: 3800
                }
            }
        }

        ShaderEffect {
            id: circleGauge
            visible: !root.isChristmas
            anchors.fill: parent

            property vector2d itemSize: Qt.vector2d(width, height)
            property real fillRatio: circleRoot.fillRatio
            property real strokeWidth: root.lineThickness * root.s(100) / 100
            property real useSineWave: circleRoot.useSineWave ? 1.0 : 0.0
            property color accentColor: circleRoot.accentColor
            property vector4d params: Qt.vector4d(root.s(0.9), 0.0, 0.0, 0.0)

            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/circular_wave_gauge.frag.qsb"
        }

        Text {
            anchors.centerIn: parent
            text: circleRoot.showText ? circleRoot.textVal : circleRoot.icon
            font.pixelSize: Math.round(circleRoot.showText
                ? root.s(root.isCompact ? 7.5 : 9)
                : root.s(root.isCompact ? 9 : 11))
            font.bold: circleRoot.showText
            font.family: circleRoot.showText
                ? ((ThemeBackend.fontFamily !== undefined && ThemeBackend.fontFamily !== "") ? ThemeBackend.fontFamily : "sans-serif")
                : ThemeBackend.iconFont
            color: (ThemeBackend.text !== undefined && ThemeBackend.text !== "") ? ThemeBackend.text : "#ffffff"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // Default / Circle / Christmas layout
    AxisFlow {
        id: sysLayout
        visible: !root.isBrutal
        vertical: root.isVertical
        anchors.centerIn: parent
        anchors.verticalCenterOffset: (root.isChristmas && !root.isVertical) ? root.circleSize * 0.1 : 0
        spacing: root.s(root.isCompact ? 5 : 6)
        property int circleSize: root.circleSize

        Repeater {
            model: root.isBrutal ? [] : root.activeStats

            SysMonCircle {
                readonly property string statType: modelData
                sparkleIndex: index
                value: {
                    if (statType === "cpu") return isNaN(SysData.cpu) ? 0 : SysData.cpu / 100.0;
                    if (statType === "ram") return isNaN(SysData.ramPercent) ? 0 : SysData.ramPercent / 100.0;
                    if (statType === "temp") return isNaN(SysData.temp) ? 0 : Math.max(0, Math.min(1, SysData.temp / 100.0));
                    if (statType === "disk") return isNaN(SysData.diskPercent) ? 0 : SysData.diskPercent / 100.0;
                    return 0;
                }
                textVal: {
                    if (statType === "temp") return isNaN(SysData.temp) ? "0" : Math.round(SysData.temp).toString();
                    return "";
                }
                icon: {
                    if (statType === "cpu") return String.fromCodePoint(0xF035B);
                    if (statType === "ram") return String.fromCodePoint(0xF035C);
                    if (statType === "temp") return String.fromCodePoint(0xF050F);
                    if (statType === "disk") return String.fromCodePoint(0xF0A0);
                    return "";
                }
                accentColor: {
                    if (statType === "cpu") return Qt.tint(root.basePrimary, Qt.rgba(1.0, 0.22, 0.22, 0.25));
                    if (statType === "ram") return Qt.lighter(root.basePrimary, 1.15);
                    if (statType === "temp") return Qt.darker(root.basePrimary, 1.15);
                    if (statType === "disk") return Qt.darker(root.basePrimary, 1.35);
                    return root.basePrimary;
                }
            }
        }
    }

    // Neo-Brutalism sticker tiles layout
    AxisFlow {
        id: brutalLayout
        visible: root.isBrutal
        vertical: root.isVertical
        anchors.centerIn: parent
        spacing: root.s(root.isCompact ? 3.5 : 4.5)

        Repeater {
            model: root.isBrutal ? root.activeStats : []

            delegate: Item {
                id: brutalStatTile
                required property string modelData
                required property int index

                readonly property string statType: modelData
                readonly property real rawValue: {
                    if (statType === "cpu") return isNaN(SysData.cpu) ? 0 : SysData.cpu / 100.0;
                    if (statType === "ram") return isNaN(SysData.ramPercent) ? 0 : SysData.ramPercent / 100.0;
                    if (statType === "temp") return isNaN(SysData.temp) ? 0 : Math.max(0, Math.min(1, SysData.temp / 100.0));
                    if (statType === "disk") return isNaN(SysData.diskPercent) ? 0 : SysData.diskPercent / 100.0;
                    return 0;
                }
                readonly property string textVal: {
                    if (statType === "temp") return isNaN(SysData.temp) ? "0°" : (Math.round(SysData.temp).toString() + "°");
                    return "";
                }
                readonly property string iconText: {
                    if (statType === "cpu") return String.fromCodePoint(0xF035B);
                    if (statType === "ram") return String.fromCodePoint(0xF035C);
                    if (statType === "temp") return String.fromCodePoint(0xF050F);
                    if (statType === "disk") return String.fromCodePoint(0xF0A0);
                    return "";
                }
                readonly property color statFill: {
                    if (statType === "cpu") return "#ff6b6b";
                    if (statType === "ram") return "#a370f7";
                    if (statType === "temp") return "#fee440";
                    if (statType === "disk") return "#7da6e8";
                    return root.basePrimary;
                }

                property bool initAnimTrigger: (!barWindow || root.isPreview)
                property real animValue: initAnimTrigger ? rawValue : 0
                Behavior on animValue { NumberAnimation { duration: 500; easing.type: Easing.OutQuint } }
                readonly property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

                readonly property real liftSpace: 1
                readonly property real extraSpace: root.brutalShadow + liftSpace
                readonly property real plateW: root.brutalTileW
                readonly property real plateH: root.brutalTileH

                implicitWidth: plateW + extraSpace
                implicitHeight: plateH + extraSpace
                width: implicitWidth
                height: implicitHeight

                readonly property bool isHovered: tileMouse.containsMouse
                readonly property bool isPressed: tileMouse.pressed
                readonly property real plateShift: isPressed
                    ? (liftSpace + root.brutalShadow)
                    : (isHovered ? 0 : liftSpace)

                Timer {
                    running: root.moduleActive && root.showLayout && !brutalStatTile.initAnimTrigger
                    interval: 150 + brutalStatTile.index * 50
                    onTriggered: brutalStatTile.initAnimTrigger = true
                }

                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    x: (!root.isVertical || brutalStatTile.initAnimTrigger) ? 0 : root.s(15)
                    y: (root.isVertical || brutalStatTile.initAnimTrigger) ? 0 : root.s(15)
                    Behavior on x { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
                    Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
                }
                Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

                // Hard drop shadow (គ្មាន Blur)
                Rectangle {
                    x: brutalStatTile.liftSpace + root.brutalShadow
                    y: brutalStatTile.liftSpace + root.brutalShadow
                    width: brutalStatTile.plateW
                    height: brutalStatTile.plateH
                    radius: root.brutalRadius
                    color: root.brutalInk
                }

                // Sticker gauge plate
                Item {
                    x: brutalStatTile.plateShift
                    y: brutalStatTile.plateShift
                    width: brutalStatTile.plateW
                    height: brutalStatTile.plateH

                    Behavior on x { NumberAnimation { duration: brutalStatTile.isPressed ? 50 : 85; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: brutalStatTile.isPressed ? 50 : 85; easing.type: Easing.OutCubic } }

                    BrutalStatFill {
                        anchors.fill: parent
                        fillRatio: brutalStatTile.fillRatio
                        cornerRadius: root.brutalRadius
                        borderWidth: root.brutalBorder
                        baseColor: brutalStatTile.isHovered ? "#ffffff" : root.brutalCream
                        fillColor: brutalStatTile.isHovered ? Qt.lighter(brutalStatTile.statFill, 1.06) : brutalStatTile.statFill
                        inkColor: root.brutalInk
                    }

                    Text {
                        anchors.centerIn: parent
                        text: brutalStatTile.textVal !== "" ? brutalStatTile.textVal : brutalStatTile.iconText
                        font.family: brutalStatTile.textVal !== "" ? ThemeBackend.fontFamily : ThemeBackend.iconFont
                        font.pixelSize: brutalStatTile.textVal !== ""
                            ? root.s(root.isCompact ? 8.5 : 9.5)
                            : root.s(root.isCompact ? 11.5 : 13)
                        font.weight: brutalStatTile.textVal !== "" ? Font.Black : Font.Normal
                        color: root.brutalInk
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: root.brutalRadius
                        color: "transparent"
                        border.width: root.brutalBorder
                        border.color: root.brutalInk
                    }
                }

                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    hoverEnabled: !root.isPreview
                    enabled: !root.isPreview
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: (mouse) => {
                        FloatingController.showSystemUsage(root.barWindow ? root.barWindow.screen : null);
                    }
                }
            }
        }
    }

    MouseArea {
        visible: !root.isBrutal
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        enabled: !root.isPreview
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            FloatingController.showSystemUsage(root.barWindow ? root.barWindow.screen : null);
        }
    }
}