import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"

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
    property real minAspect: 1.0
    property real maxAspect: 1.0
    property bool isRound: true

    property real faceSize: Math.min(root.width, root.height)
    property real pillLength: root.faceSize * 0.94
    property real pillWidth: root.faceSize * 0.54
    property real pillRadius: root.pillWidth / 2
    property real iconHorizontalOffset: -12

    property var weatherData: Weather.data
    property bool hasLoadedOnce: Weather.isReady
    property bool isLoading: Weather.isLoading || !Weather.isReady

    property string currentHex: Weather.currentHex
    property color accentColor: (currentHex && currentHex.length === 7) ? currentHex : ThemeBackend.mauve

    property string tempNumber: {
        if (!Weather.isReady || Weather.currentTemp === "") {
            return "--";
        }
        let raw = String(Weather.currentTemp).trim();
        if (raw === "") return "--";

        let num = Math.round(parseFloat(raw));
        if (isNaN(num)) return "--";

        return String(num);
    }

    property string formattedTemp: root.tempNumber + "°"
    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    Rectangle {
        id: pillBackground
        anchors.centerIn: parent
        width: root.pillWidth
        height: root.pillLength
        radius: root.pillRadius
        rotation: 45
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)
        antialiasing: true

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            enabled: false
            sourceComponent: Component {
                WeatherRoundChristmasDecor {
                    mode: "pill"
                    faceSize: root.faceSize
                    pillRadius: root.pillRadius
                    running: root.christmasRunning
                }
            }
        }

        Item {
            anchors.fill: parent
            rotation: -45
            visible: root.isLoading

            LoaderIcon {
                anchors.centerIn: parent
                width: root.pillWidth * 0.45
                height: width
                accentColor: ThemeBackend.mauve
                running: root.isLoading
                visible: root.isLoading
            }
        }

        Item {
            anchors.fill: parent
            visible: !root.isLoading

            Item {
                id: iconContainer
                width: root.pillWidth * 0.68
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.top
                anchors.verticalCenterOffset: root.pillRadius
                rotation: -45

                Text {
                    width: parent.width
                    height: parent.height
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: root.iconHorizontalOffset
                    text: Weather.currentIcon !== "" ? Weather.currentIcon : ""
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: parent.height * 0.76
                    color: root.accentColor
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 8
                }
            }

            Item {
                id: tempContainer
                width: root.pillWidth * 0.68
                height: width
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.bottom
                anchors.verticalCenterOffset: -root.pillRadius
                rotation: -45

                Item {
                    anchors.centerIn: parent
                    width: tempNumberText.implicitWidth
                    height: tempNumberText.implicitHeight

                    Text {
                        id: tempNumberText
                        anchors.centerIn: parent
                        text: root.tempNumber
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Black
                        color: ThemeBackend.text
                        font.pixelSize: tempContainer.height * 0.58
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        id: degreeText
                        anchors.left: tempNumberText.right
                        anchors.leftMargin: 1
                        anchors.top: tempNumberText.top
                        anchors.topMargin: tempContainer.height * 0.04
                        text: "°"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        color: ThemeBackend.text
                        font.pixelSize: tempContainer.height * 0.30
                    }
                }
            }
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        anchors.fill: parent
        enabled: false
        z: 5
        sourceComponent: Component {
            WeatherRoundChristmasDecor {
                mode: "overlay"
                faceSize: root.faceSize
                pillRadius: root.pillRadius
                running: root.christmasRunning
            }
        }
    }
}
