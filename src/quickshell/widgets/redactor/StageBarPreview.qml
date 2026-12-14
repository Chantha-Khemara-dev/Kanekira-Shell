import QtQuick
import Quickshell
import "../../"
import "../../bar" as SerpBar

Item {
    id: barWinAdapter
    anchors.fill: parent
    enabled: false

    required property var hostScreen
    property int configRevision: 0

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onRawSettingsChanged() {
            barWinAdapter.configRevision++;
        }
    }

    readonly property var rawBar: {
        let _ = configRevision;
        return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : ({});
    }

    readonly property bool barEnabled: rawBar.enabled !== false
    readonly property string barEngine: rawBar.engine ? String(rawBar.engine) : ""
    readonly property bool useExternalBar: barEngine === "waybar" || barEngine === "iris"

    visible: barEnabled && !useExternalBar

    property var screen: hostScreen
    readonly property bool isStagePreview: true
    property bool isRevealed: true
    property bool startupCascadeFinished: true
    property bool fastPollerLoaded: false
    property bool isStartupReady: true
    property bool isDataReady: true
    property bool isNotifOpen: false
    property bool isSysOpen: false
    property bool positionChanging: false

    property string barPosition: rawBar.position !== undefined ? String(rawBar.position) : "top"
    property bool isVertical: barPosition === "left" || barPosition === "right"
    property string barStyle: {
        let sVal = rawBar.style;
        if (typeof sVal === "string" && sVal !== "") return sVal;
        if (sVal && typeof sVal === "object") {
            if (sVal.fill || sVal.mode === "fill") return "fill";
            if (sVal.solid || sVal.mode === "solid") return "solid";
            return "modular";
        }
        return (rawBar.floating === false) ? "solid" : "modular";
    }
    property bool barFloating: rawBar.floating !== undefined ? Boolean(rawBar.floating) : true
    property bool isFill: barStyle === "fill"
    property bool isSolid: barStyle === "solid" || barStyle === "fill"
    property bool distinctPills: rawBar.distinctPills !== undefined ? Boolean(rawBar.distinctPills) : false
    property bool centerByEdges: rawBar.centerByEdges !== undefined ? Boolean(rawBar.centerByEdges) : false
    property real barOpacity: ThemeBackend.elementOpacity

    property real barWidthPercent: rawBar.width !== undefined ? Number(rawBar.width) : 100
    property real edgePadding: !isFill ? (barFloating ? s(6) : 0) : 0
    property real effectiveBarWidth: Math.round(isVertical ? barWinAdapter.width : (barWinAdapter.width * (barWidthPercent / 100.0)))
    property real horizontalOffset: Math.round(isVertical ? 0 : ((barWinAdapter.width - effectiveBarWidth) / 2))
    property real effectiveBarHeight: Math.round(!isVertical ? barWinAdapter.height : (barWinAdapter.height * (barWidthPercent / 100.0)))
    property real verticalOffset: Math.round(!isVertical ? 0 : ((barWinAdapter.height - effectiveBarHeight) / 2))

    readonly property var horizontalLayout: horizontalLoader.item
    readonly property var verticalLayout: verticalLoader.item

    property real currentBarMinX: (horizontalLayout && horizontalLayout.dynamicMaxX > horizontalLayout.dynamicMinX) ? horizontalLayout.dynamicMinX : horizontalOffset
    property real currentBarMaxX: (horizontalLayout && horizontalLayout.dynamicMaxX > horizontalLayout.dynamicMinX) ? horizontalLayout.dynamicMaxX : (horizontalOffset + effectiveBarWidth)
    property real currentBarMinY: (verticalLayout && verticalLayout.dynamicMaxY > verticalLayout.dynamicMinY) ? verticalLayout.dynamicMinY : verticalOffset
    property real currentBarMaxY: (verticalLayout && verticalLayout.dynamicMaxY > verticalLayout.dynamicMinY) ? verticalLayout.dynamicMaxY : (verticalOffset + effectiveBarHeight)

    property bool fillAttached: isFill && (isVertical
        ? (currentBarMinY > 0.5 || currentBarMaxY < barWinAdapter.height - 0.5)
        : (currentBarMinX > 0.5 || currentBarMaxX < barWinAdapter.width - 0.5))

    property real baseScale: Scaler.baseScale
    function s(val) { return Math.round(Scaler.s(val)); }

    readonly property real baseThickness: 40
    readonly property real minThickness: 28
    readonly property real maxThickness: 48
    property real thicknessSetting: {
        let v = rawBar.height !== undefined ? Number(rawBar.height) : baseThickness;
        if (isNaN(v)) v = baseThickness;
        return Math.max(minThickness, Math.min(maxThickness, v));
    }
    property real contentRatio: thicknessSetting / baseThickness
    function cs(val) { return Math.round(Scaler.s(val) * contentRatio); }

    property string cornerStyle: rawBar.cornerStyle !== undefined ? String(rawBar.cornerStyle) : "float"
    property int customRounding: rawBar.rounding !== undefined ? Number(rawBar.rounding) : -1
    property int barHeight: s(thicknessSetting)
    property real cornerRadius: {
        if (customRounding >= 0) return s(customRounding);
        if (cornerStyle === "hug") return Math.round(barHeight / 2);
        if (cornerStyle === "rect") return 0;
        if (cornerStyle === "card") return s(8);
        return s(12);
    }

    readonly property real windowMargin: isFill ? 0 : s(4)
    readonly property real safeInset: (barEnabled && !useExternalBar) ? (barHeight + (isFill ? 0 : (edgePadding + windowMargin + s(4)))) : 0

    property real baseOffsetY: {
        if (barPosition === "bottom") {
            return isFill ? (barWinAdapter.height - barWinAdapter.barHeight) : (barWinAdapter.height - barWinAdapter.barHeight - edgePadding - windowMargin);
        }
        return isFill ? 0 : (edgePadding + windowMargin);
    }
    property real baseOffsetX: {
        if (barPosition === "right") {
            return isFill ? (barWinAdapter.width - barWinAdapter.barHeight) : (barWinAdapter.width - barWinAdapter.barHeight - edgePadding - windowMargin);
        }
        return isFill ? 0 : (edgePadding + windowMargin);
    }

    Loader {
        id: verticalLoader
        anchors.fill: parent
        active: barWinAdapter.visible && barWinAdapter.isVertical
        sourceComponent: Component {
            SerpBar.SideBar {
                barWindow: barWinAdapter
            }
        }
    }

    Loader {
        id: horizontalLoader
        anchors.fill: parent
        active: barWinAdapter.visible && !barWinAdapter.isVertical
        sourceComponent: Component {
            SerpBar.TopBar {
                barWindow: barWinAdapter
            }
        }
    }
}
