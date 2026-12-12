import QtQuick
import "../../../reusables"
import "../../../"
import "../christmas"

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

    property real minWidth: 100
    property real minHeight: 100
    property real maxWidth: 800
    property real maxHeight: 800
    property real minAspect: 1.0
    property real maxAspect: 1.0
    property bool isRound: true

    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    property var fallbackTime: new Date()
    readonly property var currentTime: DateTime.hasSeconds ? DateTime.now : fallbackTime

    Timer {
        interval: 1000
        running: root.visible && !DateTime.hasSeconds
        repeat: true
        onTriggered: root.fallbackTime = new Date()
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            z: 0
            sourceComponent: Component {
                Canvas {
                    anchors.fill: parent
                    enabled: false
                    property color goldColor: Festive.gold
                    property color greenColor: Festive.green
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    onGoldColorChanged: requestPaint()
                    onGreenColorChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        if (width <= 0 || height <= 0) return;
                        let cx = width / 2;
                        let cy = height / 2;
                        let r = Math.min(width, height) / 2;
                        let g = ctx.createRadialGradient(cx, cy, 0, cx, cy, r);
                        g.addColorStop(0, Qt.rgba(goldColor.r, goldColor.g, goldColor.b, 0.10));
                        g.addColorStop(0.65, Qt.rgba(greenColor.r, greenColor.g, greenColor.b, 0.06));
                        g.addColorStop(1, "transparent");
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, 0, Math.PI * 2);
                        ctx.fillStyle = g;
                        ctx.fill();
                    }
                }
            }
        }

        Rectangle {
            width: parent.width * 0.045
            height: parent.height * 0.32
            color: ThemeBackend.text
            anchors.bottom: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            transformOrigin: Item.Bottom
            rotation: (root.currentTime.getHours() % 12) * 30 + root.currentTime.getMinutes() * 0.5 + root.currentTime.getSeconds() * (0.5 / 60)
            radius: width / 2

            Behavior on rotation {
                RotationAnimation {
                    duration: 1000
                    direction: RotationAnimation.Clockwise
                    easing.type: Easing.Linear
                }
            }
        }

        Rectangle {
            width: parent.width * 0.03
            height: parent.height * 0.42
            color: ThemeBackend.subtext0
            anchors.bottom: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            transformOrigin: Item.Bottom
            rotation: root.currentTime.getMinutes() * 6 + root.currentTime.getSeconds() * 0.1
            radius: width / 2

            Behavior on rotation {
                RotationAnimation {
                    duration: 1000
                    direction: RotationAnimation.Clockwise
                    easing.type: Easing.Linear
                }
            }
        }

        Rectangle {
            width: parent.width * 0.015
            height: parent.height * 0.46
            color: Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve
            anchors.bottom: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            transformOrigin: Item.Bottom
            rotation: root.currentTime.getSeconds() * 6
            radius: width / 2

            Behavior on rotation {
                RotationAnimation {
                    duration: 1000
                    direction: RotationAnimation.Clockwise
                    easing.type: Easing.Linear
                }
            }
        }

        Rectangle {
            width: parent.width * 0.05
            height: width
            color: Festive.onFor("widgets") ? Festive.gold : ThemeBackend.mauve
            anchors.centerIn: parent
            radius: width / 2
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            z: 5
            sourceComponent: Component {
                WidgetWreathRing {
                    diameter: Math.min(width, height)
                    running: root.christmasRunning
                    lightCount: 8
                    showBow: true
                    insetRatio: 0.035
                    seed: 613
                }
            }
        }
    }
}
