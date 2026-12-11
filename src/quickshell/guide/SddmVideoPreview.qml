import QtQuick
import QtMultimedia
import "../"

// Isolated live-video preview for SddmTab (loaded via Loader so a missing
// QtMultimedia module can never break the whole settings tab).
Item {
    id: root

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void root.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream

    property string sourceUrl: ""
    property alias player: mp
    property bool failed: false
    property bool autoPlay: true

    Rectangle {
        anchors.fill: parent
        visible: root.isBrutal && (root.failed || root.sourceUrl === "" || mp.playbackState !== MediaPlayer.PlayingState)
        color: root.brutalCream
        border.width: Math.max(2, Math.round(height * 0.02))
        border.color: root.brutalInk
    }

    MediaPlayer {
        id: mp
        source: root.sourceUrl
        loops: MediaPlayer.Infinite
        audioOutput: AudioOutput { muted: true }
        videoOutput: vo
        onSourceChanged: root.failed = false
        onErrorOccurred: root.failed = true
        onMediaStatusChanged: {
            if ((mediaStatus === MediaPlayer.LoadedMedia
                    || mediaStatus === MediaPlayer.BufferedMedia) && root.autoPlay) {
                mp.play();
            }
        }
    }

    VideoOutput {
        id: vo
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
    }
}