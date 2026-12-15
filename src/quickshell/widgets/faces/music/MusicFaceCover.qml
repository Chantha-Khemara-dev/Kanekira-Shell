import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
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
        let a = ThemeBackend.elementOpacity * root.surfaceOpacity;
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

    property bool previewMode: false
    property bool showVisualizer: true
    property real surfaceOpacity: 1.0

    property real minWidth: 200
    property real minHeight: 180
    property real maxWidth: 640
    property real maxHeight: 640
    property real minAspect: 0.7
    property real maxAspect: 1.8

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 300, root.height / 300)))
    function u(v) { return v * root.k; }

    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    property var player: MprisController.activePlayer
    property bool isMediaActive: player !== null && player.playbackState !== MprisPlaybackState.Stopped && player.trackTitle !== ""
    readonly property string artSource: (root.isMediaActive && MprisController.artUrl) ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http") ? MprisController.artUrl : "file://" + MprisController.artUrl) : ""

    readonly property string _screenName: (QsWindow.window && QsWindow.window.screen && QsWindow.window.screen.name) ? QsWindow.window.screen.name : ""
    readonly property var _wpEngine: (_screenName !== "" && typeof Wallpaper !== "undefined" && Wallpaper.engines) ? (Wallpaper.engines[_screenName] || null) : null
    readonly property bool _desktopCovered: !root.previewMode && Boolean(_wpEngine && _wpEngine.autoPausedByFullscreen)

    SubscriptionGate {
        id: spectrumGate
        target: Spectrum
        acquire: "registerConsumer"
        release: "unregisterConsumer"
        wanted: root.visible && root.showVisualizer && !root._desktopCovered
    }

    function formatTime(sec) {
        sec = Math.floor(sec || 0);
        let m = Math.floor(sec / 60), s = sec % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    Rectangle {
        id: bgMask
        anchors.fill: parent
        radius: root.widgetCornerRadius >= 0
            ? root.widgetCornerRadius
            : (root.hostLiquidForced ? Math.max(18, ThemeBackend.clampedBorderRadius) : ThemeBackend.borderRadius)
        visible: false
        layer.enabled: true
    }

    Item {
        anchors.fill: parent
        layer.enabled: artImg.opacity > 0.001
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: bgMask
        }

        Rectangle {
            anchors.fill: parent
            radius: bgMask.radius
            color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)

            WallpaperBlur {
                z: -1
                opacity: root.surfaceOpacity
                anchors.fill: parent
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.18
            text: "󰎈"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.u(64)
            color: ThemeBackend.surface2
            visible: artImg.opacity < 1
        }

        BoundedImage {
            id: artImg
            anchors.fill: parent
            source: root.artSource
            fillMode: Image.PreserveAspectCrop
            opacity: (status === Image.Ready && root.artSource !== "") ? root.surfaceOpacity : 0.0
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Rectangle {
            id: coverScrim
            anchors.fill: parent
            radius: bgMask.radius
            readonly property real scrimScale: root.hostLiquidForced
                ? (0.28 + 0.72 * artImg.opacity)
                : 1.0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(ThemeBackend.crust, (root.hostLiquidForced ? 0.0 : 0.15) * root.surfaceOpacity * coverScrim.scrimScale) }
                GradientStop { position: 0.45; color: Qt.alpha(ThemeBackend.crust, 0.28 * root.surfaceOpacity * coverScrim.scrimScale) }
                GradientStop { position: 1.0; color: Qt.alpha(ThemeBackend.crust, 0.88 * root.surfaceOpacity * coverScrim.scrimScale) }
            }
        }
    }

    Visualizer {
        visible: root.showVisualizer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.u(6)
        anchors.rightMargin: root.u(6)
        height: root.u(28)
        active: spectrumGate.active
        count: Math.min(40, Math.max(4, Math.floor(Math.round(root.width / 20) * 20 / (5 + spacing))))
        spacing: Math.max(2, Math.floor(root.width * 0.008))
        rise: 0.5
        fall: 0.5
        color: Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve
        opacityBase: 0.35
        opacityRange: 0.3
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.u(16)
        anchors.rightMargin: root.u(16)
        anchors.bottomMargin: root.u(root.showVisualizer ? 34 : 16)
        spacing: root.u(4)

        MarqueeText {
            Layout.fillWidth: true
            text: root.isMediaActive ? MprisController.trackTitle : I18n.t("music.nothing_playing")
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: root.u(16)
            marqueeSpacing: 30
            active: root.isMediaActive
        }

        Text {
            Layout.fillWidth: true
            text: root.isMediaActive ? (MprisController.trackArtist || "") : ""
            visible: text !== ""
            elide: Text.ElideRight
            color: ThemeBackend.subtext1
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.u(12)
        }

        WavySeekBar {
            id: progBar
            Layout.fillWidth: true
            Layout.leftMargin: -root.u(3)
            Layout.rightMargin: -root.u(3)
            Layout.preferredHeight: root.u(16)
            from: 0.0
            to: root.player ? root.player.length : 100.0
            value: MprisController.livePosition
            playing: root.player ? root.player.isPlaying : false
            active: root.visible && !root._desktopCovered && (!QsWindow.window || QsWindow.window.visible)
            waveColor: Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve
            strokeWidth: handleSize * 0.5
            enabled: root.isMediaActive

            Loader {
                active: Festive.onFor("widgets")
                anchors.fill: parent
                z: 10
                sourceComponent: MusicSeekCapDecor {
                    cy: progBar.cy
                    progressX: progBar.progressX
                    handleSize: progBar.handleSize
                    dragging: progBar.isDragging
                }
            }

            property bool seekPending: false

            Timer {
                id: seekTimer
                interval: 1000
                onTriggered: progBar.seekPending = false
            }

            Connections {
                target: MprisController
                function onLivePositionChanged() {
                    if (!progBar.isDragging && !progBar.seekPending) progBar.value = MprisController.livePosition;
                }
            }

            onMoved: val => {
                if (root.player && root.player.canSeek) {
                    progBar.seekPending = true;
                    seekTimer.restart();
                    progBar.value = val;
                    root.player.position = val;
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.u(34)

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.isMediaActive ? root.formatTime(MprisController.livePosition) : "--:--"
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(10))
                font.weight: Font.Bold
            }

            Row {
                anchors.centerIn: parent
                spacing: root.u(6)

                Repeater {
                    model: ["previous", "toggle", "next"]

                    IconButton {
                        required property string modelData
                        width: root.u(34)
                        height: root.u(34)
                        size: root.u(34)
                        cornerRadius: Math.max(4, width * 0.2)
                        buttonIcon: modelData === "previous" ? "󰒮" : modelData === "next" ? "󰒭" : ((root.isMediaActive && MprisController.isPlaying) ? "󰏤" : "󰐊")
                        iconFontSize: root.u(modelData === "toggle" ? 20 : 16)
                        accentColor: ThemeBackend.text
                        bgOpacity: isHoveredOrHighlighted ? 0.12 : 0.0
                        textColor: Festive.onFor("widgets") && modelData === "toggle" ? Festive.gold : ThemeBackend.text
                        onClicked: {
                            if (!root.player) return;
                            if (modelData === "previous") MprisController.previousForPlayer(root.player);
                            else if (modelData === "next") MprisController.nextForPlayer(root.player);
                            else if (modelData === "toggle" && root.player.canTogglePlaying) root.player.togglePlaying();
                        }
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.isMediaActive && root.player ? root.formatTime(root.player.length) : "--:--"
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(10))
                font.weight: Font.Bold
            }
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: bgMask.radius
            seed: 829
        }
    }
}
