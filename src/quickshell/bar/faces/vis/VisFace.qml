import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"
import "../../"

Item {
    id: root

    readonly property color moduleAccent: themeAccent("vis")

    property var module: null
    property var widget: module

    property string orientation: (activeTarget && activeTarget.orientation !== undefined) ? activeTarget.orientation : "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    readonly property var activeTarget: widget || module
    readonly property bool isCompact: activeTarget ? activeTarget.isCompact : false
    readonly property var barWindow: activeTarget ? activeTarget.barWindow : null
    readonly property bool isPreview: activeTarget ? !!activeTarget.isPreview : (!barWindow)

    property bool showLayout: isPreview || !barWindow || barWindow.isStartupReady
    property bool isVisVisible: (activeTarget ? activeTarget.moduleActive : true) && showLayout
    property bool isFaceVisible: showLayout
    readonly property bool shouldSubscribe: isVisVisible

    function sc(val) {
        if (barWindow && typeof barWindow.cs === "function") return barWindow.cs(val);
        if (typeof Scaler !== "undefined" && typeof Scaler.s === "function") return Math.round(Scaler.s(val));
        return val;
    }

    function themeAccent(moduleId) {
        let fallback = BarModuleRegistry.defaultAccent(moduleId) || "mauve";
        let raw = "";
        if (widget && widget !== root && widget[moduleId + "Accent"] !== undefined)
            raw = String(widget[moduleId + "Accent"]);
        if (!raw && module && module[moduleId + "Accent"] !== undefined)
            raw = String(module[moduleId + "Accent"]);
        let dummy = configRevision;
        if (!raw && typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar
                && Config.rawSettings.bar[moduleId + "Accent"] !== undefined) {
            raw = String(Config.rawSettings.bar[moduleId + "Accent"]);
        }
        return ThemeBackend[ThemeBackend.accentNames.indexOf(raw) !== -1 ? raw : fallback];
    }

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() { root.configRevision++; }
        function onRawSettingsChanged() { root.configRevision++; }
    }

    property string visStyle: {
        if (widget && widget !== root && widget.visStyle !== undefined) return String(widget.visStyle);
        if (module && module.variant) return String(module.variant);
        if (module && module.visStyle !== undefined) return String(module.visStyle);
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (bs.visStyle) return String(bs.visStyle);
            if (bs.vis && bs.vis.style) return String(bs.vis.style);
        }
        return "default";
    }
    readonly property bool isBrutal: visStyle === "brutal"

    // Neo-Brutalism design tokens
    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalGridLine: "#e4d7c7"
    readonly property color brutalBarColor: ThemeBackend.luma(root.moduleAccent) > 0.72
        ? Qt.darker(root.moduleAccent, 1.24)
        : root.moduleAccent
    readonly property real brutalBorder: Math.max(1.6, sc(2))
    readonly property real brutalShadow: Math.max(2, Math.round(sc(isCompact ? 2 : 3)))
    readonly property real brutalRadius: sc(isCompact ? 5.5 : 6.5)
    readonly property real brutalOuterPad: sc(isCompact ? 2 : 3)
    readonly property real brutalInnerPadMain: sc(isCompact ? 6 : 8)
    readonly property real brutalInnerPadCross: sc(isCompact ? 3 : 4)

    property int barCount: {
        if (widget && widget !== root && widget.barCount !== undefined) return widget.barCount;
        if (module && module.barCount !== undefined) return module.barCount;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings) {
            let bs = Config.rawSettings.bar || {};
            if (bs.visBarCount !== undefined) return Math.max(4, Math.min(64, bs.visBarCount));
            if (!isVertical && bs.vis && bs.vis.barCount !== undefined) return Math.max(4, Math.min(64, bs.vis.barCount));
            if (!isVertical && bs.visBars !== undefined) return Math.max(4, Math.min(64, bs.visBars));
        }
        return isVertical ? 12 : 16;
    }

    property string visAlignment: {
        if (widget && widget !== root && widget.visAlignment !== undefined) return widget.visAlignment;
        if (module && module.visAlignment !== undefined) return module.visAlignment;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings) {
            let bs = Config.rawSettings.bar || {};
            if (bs.visAlignment) return bs.visAlignment;
            if (!isVertical && bs.vis && bs.vis.alignment) return bs.vis.alignment;
        }
        return "center";
    }

    property bool visContinuous: {
        if (widget && widget !== root && widget.visContinuous !== undefined) return widget.visContinuous;
        if (module && module.visContinuous !== undefined) return module.visContinuous;
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings) {
            let bs = Config.rawSettings.bar || {};
            if (bs.visContinuous !== undefined) return Boolean(bs.visContinuous);
            if (!isVertical && bs.vis && bs.vis.continuous !== undefined) return Boolean(bs.vis.continuous);
            if (!isVertical && bs.visStyle !== undefined) return bs.visStyle === "continuous";
        }
        return false;
    }

    readonly property string normalizedAlignment: (root.visAlignment === "top" || root.visAlignment === "left")
        ? "start"
        : ((root.visAlignment === "bottom" || root.visAlignment === "right") ? "end" : "center")

    SubscriptionGate {
        id: spectrumGate
        target: Spectrum
        acquire: "registerConsumer"
        release: "unregisterConsumer"
        wanted: root.shouldSubscribe
    }

    Connections {
        target: (!isPreview && barWindow) ? barWindow : null
        function onIsStartupReadyChanged() {
            if (barWindow && barWindow.isStartupReady) {
                root.showLayout = true;
            }
        }
    }

    Component.onCompleted: {
        if (!barWindow || barWindow.isStartupReady) {
            root.showLayout = true;
        }
    }

    property int sampleCount: Math.max(16, Math.min(128, root.barCount * 2))

    readonly property real barThickness: isVertical ? sc(root.isCompact ? 3 : 4) : sc(root.isCompact ? 4 : 5)
    readonly property real barSp: sc(root.isCompact ? 3 : 4)
    readonly property real contentLength: root.barCount * barThickness + Math.max(0, root.barCount - 1) * barSp
    readonly property real padding: isVertical ? sc(root.isCompact ? 18 : 22) : sc(root.isCompact ? 20 : 24)

    readonly property real crossSize: sc(root.isCompact ? 24 : 32)
    readonly property real brutalMainPlate: contentLength + (brutalInnerPadMain + brutalBorder) * 2
    readonly property real brutalCrossPlate: Math.max(sc(18), Math.min(sc(isCompact ? 21 : 27), crossSize - brutalShadow - 2))
    readonly property real brutalPlateW: isVertical ? brutalCrossPlate : brutalMainPlate
    readonly property real brutalPlateH: isVertical ? brutalMainPlate : brutalCrossPlate

    property real targetLength: {
        if (!(activeTarget ? activeTarget.moduleActive : true) || contentLength <= 0) return 0;
        if (isBrutal) return brutalMainPlate + brutalShadow + brutalOuterPad * 2;
        return contentLength + padding;
    }

    implicitWidth: isVertical ? crossSize : targetLength
    implicitHeight: isVertical ? targetLength : crossSize

    Timer {
        running: (activeTarget ? activeTarget.moduleActive : true) && barWindow && !root.showLayout
        interval: 100
        onTriggered: {
            if (barWindow && barWindow.isStartupReady) {
                root.showLayout = true;
            }
        }
    }

    // Neo-Brutalism hard drop shadow (គ្មាន Blur)
    Rectangle {
        visible: root.isBrutal && root.contentLength > 0
        z: 0
        x: brutalCard.x + root.brutalShadow
        y: brutalCard.y + root.brutalShadow
        width: brutalCard.width
        height: brutalCard.height
        radius: root.brutalRadius
        color: root.brutalInk
    }

    // Neo-Brutalism cream EQ card
    Rectangle {
        id: brutalCard
        visible: root.isBrutal && root.contentLength > 0
        z: 0
        width: root.brutalPlateW
        height: root.brutalPlateH
        x: Math.round((root.width - (width + root.brutalShadow)) / 2)
        y: Math.round((root.height - (height + root.brutalShadow)) / 2)
        radius: root.brutalRadius
        color: root.brutalCream
        border.width: root.brutalBorder
        border.color: root.brutalInk

        // Subtle retro EQ guide lines inside the card
        Rectangle {
            visible: !root.isVertical
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.brutalBorder + root.brutalInnerPadMain * 0.6
            anchors.rightMargin: root.brutalBorder + root.brutalInnerPadMain * 0.6
            y: root.normalizedAlignment === "start"
                ? (root.brutalBorder + root.brutalInnerPadCross)
                : (root.normalizedAlignment === "end"
                    ? (parent.height - root.brutalBorder - root.brutalInnerPadCross - height)
                    : Math.round((parent.height - height) / 2))
            height: 1.2
            color: root.brutalGridLine
        }

        Rectangle {
            visible: root.isVertical
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: root.brutalBorder + root.brutalInnerPadMain * 0.6
            anchors.bottomMargin: root.brutalBorder + root.brutalInnerPadMain * 0.6
            x: root.normalizedAlignment === "start"
                ? (root.brutalBorder + root.brutalInnerPadCross)
                : (root.normalizedAlignment === "end"
                    ? (parent.width - root.brutalBorder - root.brutalInnerPadCross - width)
                    : Math.round((parent.width - width) / 2))
            width: 1.2
            color: root.brutalGridLine
        }
    }

    Visualizer {
        id: visCanvas
        z: 1
        width: root.isBrutal
            ? (root.isVertical ? Math.max(10, brutalCard.width - (root.brutalBorder + root.brutalInnerPadCross) * 2) : root.contentLength)
            : (root.isVertical ? Math.max(14, root.width - root.sc(8)) : root.contentLength)
        height: root.isBrutal
            ? (root.isVertical ? root.contentLength : Math.max(10, brutalCard.height - (root.brutalBorder + root.brutalInnerPadCross) * 2))
            : (root.isVertical ? root.contentLength : Math.max(14, root.height - root.sc(8)))
        x: root.isBrutal
            ? (brutalCard.x + (brutalCard.width - width) / 2)
            : ((root.width - width) / 2)
        y: root.isBrutal
            ? (brutalCard.y + (brutalCard.height - height) / 2)
            : ((root.height - height) / 2)

        vertical: root.isVertical
        active: spectrumGate.active
        continuous: root.visContinuous
        alignment: root.normalizedAlignment
        count: root.visContinuous ? root.sampleCount : root.barCount
        color: root.isBrutal
            ? root.brutalBarColor
            : (root.isCompact ? Qt.lighter(root.moduleAccent, 1.08) : root.moduleAccent)
        previewDemo: Boolean(root.activeTarget && root.activeTarget.isPreview)

        // Bars: low frequencies first. Wave: low frequencies in the middle, mirrored
        mirrored: root.visContinuous
        curve: root.visContinuous ? 1.25 : 1.4
        interpolate: root.visContinuous
        threshold: root.visContinuous ? 0.03 : 0.04
        gamma: root.visContinuous ? 1.15 : 1.25
        rise: root.visContinuous ? 0.25 : 0.5
        fall: root.visContinuous ? 0.12 : 0.5

        maxLength: root.visContinuous ? (root.isVertical ? width : height) - 2 : (root.isVertical ? width : height)
        spacing: root.barSp
        minLength: root.sc(root.isCompact ? 3 : 4)
        opacityBase: root.isBrutal ? 0.75 : 0.45
        opacityRange: root.isBrutal ? 0.25 : 0.55
        opacity: root.visContinuous
            ? (root.isBrutal ? (0.78 + Math.min(0.22, energy * 0.45)) : (0.55 + Math.min(0.45, energy * 0.75)))
            : 1.0
    }
}