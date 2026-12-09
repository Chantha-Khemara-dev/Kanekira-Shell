import QtQuick
import "./innertune"

// Music tab — full YouTube Music client ported from iNiR's InnerTune module.
// Browsing/search come from InnerTube; playback runs through mpv + yt-dlp and
// registers with MPRIS, so the rest of the shell keeps seeing the active track.
InnerTuneView {
    id: root
    property var sidebarRoot: null

    Component.onCompleted: {
        if (sidebarRoot !== null) inputField.forceActiveFocus();
    }
}
