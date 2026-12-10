import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: cardBase
    anchors.fill: parent

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    // Look tab overrides from the widget host (Corners / Background / Outline).
    property var _wHost: null
    readonly property bool hostLiquidForced: cardBase._wHost && cardBase._wHost.liquidOverride === 1
    function _resolveWidgetHost() {
        var a = cardBase.parent;
        var d = 0;
        while (a && d < 64) {
            if (a.isWidgetLiquidHost === true) { cardBase._wHost = a; return; }
            a = a.parent; d++;
        }
        cardBase._wHost = null;
    }
    Timer { interval: 1; running: true; repeat: false; onTriggered: cardBase._resolveWidgetHost() }
    onParentChanged: cardBase._resolveWidgetHost()
    readonly property real widgetCornerRadius: (cardBase._wHost && cardBase._wHost.widgetCornerRadius !== undefined && cardBase._wHost.widgetCornerRadius !== null) ? Number(cardBase._wHost.widgetCornerRadius) : -1
    readonly property real hostBlur: (cardBase._wHost && cardBase._wHost.widgetBlurOverride !== undefined && cardBase._wHost.widgetBlurOverride !== null) ? Number(cardBase._wHost.widgetBlurOverride) : -1
    readonly property real hostGlass: (cardBase._wHost && cardBase._wHost.widgetGlassOverride !== undefined && cardBase._wHost.widgetGlassOverride !== null) ? Number(cardBase._wHost.widgetGlassOverride) : -1
    readonly property bool plateNone: cardBase.hostBlur === 0 && cardBase.hostGlass === 0 && cardBase._wHost && cardBase._wHost.liquidOverride === 0
    readonly property bool hostOutlineOn: (cardBase._wHost && cardBase._wHost.outlineOn !== undefined && cardBase._wHost.outlineOn !== null) ? cardBase._wHost.outlineOn : true
    readonly property color effPlateColor: (cardBase.hostGlass > 0 && !(cardBase.hostBlur > 0)) ? ThemeBackend.mauve : ThemeBackend.base
    readonly property real effPlateAlpha: {
        let a = 0.56 * cardBase.surfaceOpacity;
        if (cardBase.hostGlass > 0) a = Math.max(0.10, Math.min(a, 0.58) * (1 - (cardBase.hostGlass / 100) * 0.55));
        else if (cardBase.hostBlur > 0) a = a * (1 - (cardBase.hostBlur / 100) * 0.45);
        return a;
    }
    readonly property real effBlur: cardBase.hostBlur >= 0 ? cardBase.hostBlur : 100
    property real minWidth: 160
    property real minHeight: 120
    property real maxWidth: 600
    property real maxHeight: 500
    property real minAspect: 0.4
    property real maxAspect: 3.0

    property real cardRadius: cardBase.widgetCornerRadius >= 0 ? cardBase.widgetCornerRadius : Scaler.s(22)
    default property alias content: innerContainer.data

    Rectangle {
        anchors.fill: parent
        radius: cardBase.cardRadius
        color: (cardBase.hostLiquidForced || cardBase.plateNone) ? "transparent"
            : Qt.rgba(cardBase.effPlateColor.r, cardBase.effPlateColor.g, cardBase.effPlateColor.b, cardBase.effPlateAlpha)
        border.width: (cardBase.hostOutlineOn && !cardBase.plateNone && !cardBase.hostLiquidForced) ? 1 : 0
        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.14)
        clip: true

        WallpaperBlur {
            anchors.fill: parent
            radius: parent.radius
            blurStrength: cardBase.effBlur / 100
            visible: !cardBase.previewMode && !cardBase.plateNone && cardBase.effBlur > 0
            z: -1
        }

        Item {
            id: innerContainer
            anchors.fill: parent
        }
    }
}
