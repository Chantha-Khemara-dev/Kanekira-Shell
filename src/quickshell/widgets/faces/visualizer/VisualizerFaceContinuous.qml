import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false

    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    // No song playing (song closed / paused) -> hide the wave entirely
    // instead of leaving the solid waveFloor baseline strip on the edge.
    readonly property bool showWave: root.previewMode || MprisController.isPlaying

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
        wanted: root.isVisVisible && root.showWave && !root._desktopCovered
    }

    Visualizer {
        id: vis
        anchors.fill: parent
        active: spectrumGate.active
        continuous: true
        count: 64
        rise: 0.25
        fall: 0.12
        maxLength: height * 0.92
        waveFloor: 0.0
        opacity: root.showWave ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        color: Festive.onFor("widgets") ? Festive.blue : ThemeBackend.mauve
    }

    // Idle preview wave in Redactor when no audio is playing
    Row {
        id: idlePreviewCont
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.68
        spacing: Scaler.s(3)
        visible: root.previewMode && (!Spectrum.values || Spectrum.values.every(v => v <= 0.02))
        opacity: 0.48
        clip: true
        Repeater {
            model: root.previewMode ? 48 : 0
            Rectangle {
                required property int index
                width: Math.max(Scaler.s(3), (idlePreviewCont.width - 47 * Scaler.s(3)) / 48)
                height: Math.max(Scaler.s(8), idlePreviewCont.height * (0.18 + 0.7 * Math.pow(Math.sin((index / 47) * Math.PI), 1.2) * (0.55 + 0.45 * Math.cos(index * 0.5))))
                radius: width / 2
                anchors.bottom: parent.bottom
                color: Festive.onFor("widgets") ? Festive.blue : ThemeBackend.mauve
            }
        }
    }

    Loader {
        active: Festive.onFor("widgets") && root.showWave
        anchors.fill: parent
        z: 5
        sourceComponent: VisualizerChristmasDecor {
            currentLevels: vis.currentLevels
            levelCount: vis.levelCount
            maxLength: vis.maxLength
            continuous: true
            running: root.christmasRunning
        }
    }
}
