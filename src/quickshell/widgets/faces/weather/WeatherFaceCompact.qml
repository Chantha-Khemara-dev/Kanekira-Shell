import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent


    property var _wHost: null
    readonly property bool hostLiquidForced: _wHost && _wHost.liquidOverride === 1
    // Look tab plate/Corners overrides from host (Background cards).
    readonly property real widgetCornerRadius: (_wHost && _wHost.widgetCornerRadius !== undefined && _wHost.widgetCornerRadius !== null) ? Number(_wHost.widgetCornerRadius) : -1
    readonly property real hostBlur: (_wHost && _wHost.widgetBlurOverride !== undefined && _wHost.widgetBlurOverride !== null) ? Number(_wHost.widgetBlurOverride) : -1
    readonly property real hostGlass: (_wHost && _wHost.widgetGlassOverride !== undefined && _wHost.widgetGlassOverride !== null) ? Number(_wHost.widgetGlassOverride) : -1
    readonly property bool plateNone: root.hostBlur === 0 && root.hostGlass === 0 && root._wHost && root._wHost.liquidOverride === 0
    readonly property color effPlateColor: (root.hostGlass > 0 && !(root.hostBlur > 0)) ? ThemeBackend.mauve : ThemeBackend.surface0
    readonly property real effPlateAlpha: {
        let a = ThemeBackend.elementOpacity;
        if (root.hostGlass > 0) a = Math.max(0.10, Math.min(a, 0.58) * (1 - (root.hostGlass / 100) * 0.55));
        else if (root.hostBlur > 0) a = a * (1 - (root.hostBlur / 100) * 0.45);
        return a;
    }
    function _resolveWidgetHost() {
        var a = root.parent;
        var d = 0;
        while (a && d < 64) {
            if (a.isWidgetLiquidHost === true) { _wHost = a; return; }
            a = a.parent; d++;
        }
        _wHost = null;
    }
    Timer { interval: 1; running: true; repeat: false; onTriggered: root._resolveWidgetHost() }
    onParentChanged: root._resolveWidgetHost()
    clip: true

    property bool previewMode: false

    property real minWidth: 90
    property real minHeight: 90
    property real maxWidth: 600
    property real maxHeight: 600
    property real minAspect: 0.7
    property real maxAspect: 2.2

    property real dynMargin: Math.max(6, Math.min(16, Math.min(root.width, root.height) * 0.08))
    property real dynSpacing: Math.max(2, Math.min(8, Math.min(root.width, root.height) * 0.04))

    property var weatherData: Weather.data
    property bool hasLoadedOnce: Weather.isReady
    property bool isLoading: Weather.isLoading || !Weather.isReady

    property string currentHex: Weather.currentHex
    property color accentColor: (currentHex && currentHex.length === 7) ? currentHex : ThemeBackend.mauve
    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible
    readonly property real christmasU: Math.max(0.5, Math.min(root.width, root.height) / 140)

    Rectangle {
        anchors.fill: parent
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)
        radius: root.widgetCornerRadius >= 0 ? root.widgetCornerRadius : (ThemeBackend.borderRadius * 2)

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: ThemeBackend.borderRadius * 2
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            enabled: false
            sourceComponent: Component {
                Rectangle {
                    anchors.fill: parent
                    radius: ThemeBackend.borderRadius * 2
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.06) }
                        GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                    }
                }
            }
        }
    }

    LoaderIcon {
        anchors.centerIn: parent
        width: Math.max(20, Math.min(44, Math.min(root.width, root.height) * 0.4))
        height: width
        accentColor: ThemeBackend.mauve
        running: root.isLoading
        visible: root.isLoading
    }

    GridLayout {
        anchors.fill: parent
        anchors.margins: root.dynMargin
        property bool isHorizontal: root.width > root.height * 1.15
        columns: isHorizontal ? 2 : 1
        rows: isHorizontal ? 1 : 2
        columnSpacing: root.dynSpacing
        rowSpacing: root.dynSpacing
        visible: !root.isLoading

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: parent.isHorizontal ? parent.width * 0.5 : parent.width
            Layout.preferredHeight: parent.isHorizontal ? parent.height : parent.height * 0.5

            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -6
                text: Weather.currentIcon !== "" ? Weather.currentIcon : ""
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.min(parent.width, parent.height) * 0.65
                color: root.accentColor
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: parent.isHorizontal ? parent.width * 0.5 : parent.width
            Layout.preferredHeight: parent.isHorizontal ? parent.height : parent.height * 0.5

            Text {
                anchors.centerIn: parent
                text: Weather.currentTemp !== "" ? Math.round(parseFloat(Weather.currentTemp)) + "°" : "--°"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.min(parent.width, parent.height) * 0.45
                font.weight: Font.Black
                color: ThemeBackend.text
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        anchors.fill: parent
        enabled: false
        z: 5
        sourceComponent: Component {
            Item {
                anchors.fill: parent
                enabled: false

                WidgetSnowCap {
                    u: root.christmasU
                    radius: ThemeBackend.borderRadius * 2
                    seed: 701
                    thickness: 0.9
                    showIcicles: root.width >= 110
                }

                WidgetSnowDrift {
                    u: root.christmasU
                    running: root.christmasRunning
                    count: 3
                    seed: 703
                    maxOpacity: 0.26
                    minFaceSize: 100
                }

                FestiveHolly {
                    u: Math.max(0.42, root.christmasU * 0.65)
                    leafColor: Festive.green
                    berryColor: Festive.red
                    mirrored: !I18n.rtl
                    x: I18n.rtl
                        ? Math.max(3, root.dynMargin * 0.45)
                        : parent.width - width - Math.max(3, root.dynMargin * 0.45)
                    y: Math.max(2, root.dynMargin * 0.35)
                }
            }
        }
    }
}
