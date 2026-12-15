import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false

    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    property real minWidth: 50
    property real minHeight: 50
    property real maxWidth: 99999
    property real maxHeight: 99999
    property real minAspect: 0
    property real maxAspect: 99999

    property bool isVisVisible: visible

    readonly property string _screenName: (QsWindow.window && QsWindow.window.screen && QsWindow.window.screen.name) ? QsWindow.window.screen.name : ""
    readonly property var _wpEngine: (_screenName !== "" && typeof Wallpaper !== "undefined" && Wallpaper.engines) ? (Wallpaper.engines[_screenName] || null) : null
    readonly property bool _desktopCovered: !root.previewMode && Boolean(_wpEngine && _wpEngine.autoPausedByFullscreen)

    SubscriptionGate {
        id: spectrumGate
        target: Spectrum
        acquire: "registerConsumer"
        release: "unregisterConsumer"
        wanted: root.isVisVisible && !root._desktopCovered
    }

    property real barSpacing: Scaler.s(4)
    property real minBarWidth: Scaler.s(6)
    property int activeBars: Math.max(4, Math.min(128, Math.floor((width + barSpacing) / (minBarWidth + barSpacing))))

    Visualizer {
        id: vis
        anchors.fill: parent
        active: spectrumGate.active
        count: root.activeBars
        spacing: root.barSpacing
        maxLength: height * 0.96
        minLength: Scaler.s(8)
        radiusRatio: 0.35
        opacityBase: 0.5
        opacityRange: 0.5
        edgeFade: true
        color: Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve
    }

    // Idle preview wave in Redactor when no audio is playing
    Row {
        id: idlePreview
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.72
        spacing: root.barSpacing
        visible: root.previewMode && (!Spectrum.values || Spectrum.values.every(v => v <= 0.02))
        opacity: 0.52
        clip: true
        Repeater {
            model: Math.max(4, Math.min(96, root.activeBars))
            Rectangle {
                required property int index
                width: Math.max(Scaler.s(4), (idlePreview.width - (Math.max(4, Math.min(96, root.activeBars)) - 1) * root.barSpacing) / Math.max(4, Math.min(96, root.activeBars)))
                height: Math.max(Scaler.s(8), idlePreview.height * (0.22 + 0.65 * Math.abs(Math.sin(index * 0.45 + 0.7))))
                radius: width * 0.35
                anchors.bottom: parent.bottom
                color: Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve
            }
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        anchors.fill: parent
        z: 5
        sourceComponent: VisualizerChristmasDecor {
            currentLevels: vis.currentLevels
            levelCount: vis.levelCount
            spacing: vis.spacing
            maxLength: vis.maxLength
            minLength: vis.minLength
            radiusRatio: vis.radiusRatio
            edgeFade: vis.edgeFade
            continuous: false
            running: root.christmasRunning
        }
    }
}
