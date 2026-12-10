import QtQuick
import QtMultimedia

// Isolated live-video preview for SddmTab (loaded via Loader so a missing
// QtMultimedia module can never break the whole settings tab).
Item {
    id: root

    property string sourceUrl: ""
    property alias player: mp
    property bool failed: false
    property bool autoPlay: true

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
