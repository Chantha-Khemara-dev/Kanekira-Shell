import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"

Item {
    id: root

    property var host: null
    property string filterText: ""

    property bool isListening: false
    property string audioSourceMode: "system" // "system" | "mic"
    property string statusText: "Ready to listen"
    property string errorText: ""
    property string copiedTag: ""
    property var currentResult: null
    property var historyList: []

    readonly property var filteredHistory: {
        let q = (filterText || "").trim().toLowerCase();
        if (q === "") return historyList;
        return historyList.filter(function(item) {
            return (item.title || "").toLowerCase().indexOf(q) !== -1
                || (item.artist || "").toLowerCase().indexOf(q) !== -1
                || (item.album || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    function s(val) {
        return (host && typeof host.s === "function") ? host.s(val) : val;
    }

    function grabFocus() {
        if (host && typeof host.grabInputFocus === "function") {
            host.grabInputFocus();
        }
    }

    function startListening() {
        if (isListening) return;
        errorText = "";
        statusText = audioSourceMode === "system"
            ? "Listening to system audio..."
            : "Listening to microphone...";
        isListening = true;

        let script = ''
            + 'MODE="$1"\n'
            + 'DEV=""\n'
            + 'if [ "$MODE" = "system" ]; then\n'
            + '  SINK=$(pactl get-default-sink 2>/dev/null)\n'
            + '  if [ -n "$SINK" ] && pactl list short sources 2>/dev/null | awk "{print \\$2}" | grep -Fxq "${SINK}.monitor"; then\n'
            + '    DEV="${SINK}.monitor"\n'
            + '  else\n'
            + '    DEV=$(pactl list short sources 2>/dev/null | awk "/\\.monitor\\t.*RUNNING/ {print \\$2; exit}")\n'
            + '    [ -z "$DEV" ] && DEV=$(pactl list short sources 2>/dev/null | awk "/\\.monitor/ {print \\$2; exit}")\n'
            + '  fi\n'
            + 'else\n'
            + '  SRC=$(pactl get-default-source 2>/dev/null)\n'
            + '  if [ -n "$SRC" ] && pactl list short sources 2>/dev/null | awk "{print \\$2}" | grep -Fxq "$SRC"; then\n'
            + '    DEV="$SRC"\n'
            + '  fi\n'
            + 'fi\n'
            + 'if [ -n "$DEV" ]; then\n'
            + '  exec timeout 18 songrec recognize -j -i 5 -d "$DEV" 2>/dev/null\n'
            + 'else\n'
            + '  exec timeout 18 songrec recognize -j -i 5 2>/dev/null\n'
            + 'fi\n';

        songrecProc.command = ["bash", "-c", script, "_", audioSourceMode];
        songrecProc.running = true;
    }

    function stopListening() {
        if (!isListening) return;
        isListening = false;
        if (songrecProc.running) {
            songrecProc.running = false;
        }
        if (errorText === "") {
            statusText = currentResult ? "Match found" : "Ready to listen";
        }
    }

    function toggleListening() {
        if (isListening) {
            stopListening();
        } else {
            startListening();
        }
        grabFocus();
    }

    function parseSongrecOutput(rawText) {
        let trimmed = (rawText || "").trim();
        if (trimmed === "") return null;
        // songrec may output a single JSON object or lines ending in JSON
        let lines = trimmed.split("\n");
        for (let i = lines.length - 1; i >= 0; i--) {
            let line = lines[i].trim();
            if (!line.startsWith("{")) continue;
            try {
                let data = JSON.parse(line);
                let track = data.track ? data.track : data;
                if (!track || !track.title) continue;

                let imgs = track.images || {};
                let cover = imgs.coverarthq || imgs.coverart || imgs.background || "";
                let shareUrl = (track.share && track.share.href) ? track.share.href : (track.url || "");
                let genre = (track.genres && track.genres.primary) ? track.genres.primary : "";
                let album = "";
                if (Array.isArray(track.sections)) {
                    for (let sIdx = 0; sIdx < track.sections.length; sIdx++) {
                        let sec = track.sections[sIdx];
                        if (sec && sec.type === "SONG" && Array.isArray(sec.metadata)) {
                            for (let mIdx = 0; mIdx < sec.metadata.length; mIdx++) {
                                let meta = sec.metadata[mIdx];
                                if (meta && meta.title === "Album" && meta.text) {
                                    album = meta.text;
                                    break;
                                }
                            }
                        }
                        if (album !== "") break;
                    }
                }

                return {
                    title: String(track.title),
                    artist: String(track.subtitle || "Unknown Artist"),
                    album: String(album),
                    genre: String(genre),
                    coverUrl: String(cover),
                    shazamUrl: String(shareUrl),
                    timestamp: Date.now()
                };
            } catch (e) {}
        }
        return null;
    }

    function addToHistory(item) {
        if (!item || !item.title) return;
        let next = [item];
        for (let i = 0; i < historyList.length; i++) {
            let h = historyList[i];
            if (h.title === item.title && h.artist === item.artist) continue;
            next.push(h);
            if (next.length >= 20) break;
        }
        historyList = next;
        saveHistory();
    }

    function clearHistory() {
        historyList = [];
        saveHistory();
        grabFocus();
    }

    function saveHistory() {
        if (historyFile.path !== "") {
            try {
                historyFile.setText(JSON.stringify(historyList));
            } catch (e) {}
        }
    }

    function copySongText(item) {
        if (!item) return;
        let txt = item.artist ? (item.title + " - " + item.artist) : item.title;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        copiedTag = "copied";
        copiedTimer.restart();
        grabFocus();
    }

    function openSearch(item, engine) {
        if (!item) return;
        let q = encodeURIComponent((item.title || "") + " " + (item.artist || ""));
        let url = "";
        if (engine === "youtube") {
            url = "https://www.youtube.com/results?search_query=" + q;
        } else if (engine === "spotify") {
            url = "https://open.spotify.com/search/" + q;
        } else if (engine === "shazam" && item.shazamUrl) {
            url = item.shazamUrl;
        }
        if (url !== "") {
            Quickshell.execDetached(["xdg-open", url]);
            if (host && typeof host.closeLauncher === "function") {
                host.closeLauncher();
            }
        }
    }

    Timer {
        id: copiedTimer
        interval: 1500
        repeat: false
        onTriggered: root.copiedTag = ""
    }

    FileView {
        id: historyFile
        path: (typeof Caching !== "undefined" && typeof Caching.getCacheDir === "function")
            ? (Caching.getCacheDir("launcher") + "/song_history.json")
            : ""
        watchChanges: false
        onLoaded: {
            try {
                let raw = text().trim();
                if (raw !== "") {
                    let parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        root.historyList = parsed;
                        if (!root.currentResult && parsed.length > 0) {
                            root.currentResult = parsed[0];
                        }
                    }
                }
            } catch (e) {}
        }
    }

    Process {
        id: songrecProc
        running: false
        command: []

        property string collectedStdout: ""

        stdout: StdioCollector {
            onStreamFinished: {
                songrecProc.collectedStdout = this.text || "";
            }
        }

        onExited: function(exitCode, exitStatus) {
            let wasListening = root.isListening;
            root.isListening = false;
            if (!wasListening) return;

            let parsed = root.parseSongrecOutput(songrecProc.collectedStdout);
            songrecProc.collectedStdout = "";

            if (parsed) {
                root.errorText = "";
                root.statusText = "Match found!";
                root.currentResult = parsed;
                root.addToHistory(parsed);
            } else if (exitCode === 124) {
                root.errorText = "No song detected. Make sure audio is playing and try again.";
                root.statusText = "No match found";
            } else {
                root.errorText = "Could not recognize song (exit " + exitCode + ").";
                root.statusText = "Recognition failed";
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(10)

        // Top Control Card: Audio Source Toggle + Listen Button
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(76)
            radius: Math.max(ThemeBackend.borderRadius, root.s(12))
            color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.34 : 0.78)
            border.width: 1
            border.color: root.isListening
                ? Qt.alpha(ThemeBackend.mauve, 0.75)
                : Qt.alpha(ThemeBackend.text, 0.08)

            Behavior on border.color { ColorAnimation { duration: 160 } }

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.s(12)
                spacing: root.s(12)

                // Listen / Stop circular button with pulse
                Item {
                    Layout.preferredWidth: root.s(48)
                    Layout.preferredHeight: root.s(48)

                    Rectangle {
                        id: pulseRing
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        radius: width / 2
                        color: "transparent"
                        border.width: 2
                        border.color: ThemeBackend.mauve
                        visible: root.isListening
                        opacity: 0.0
                        scale: 1.0

                        SequentialAnimation on scale {
                            running: root.isListening
                            loops: Animation.Infinite
                            NumberAnimation { from: 1.0; to: 1.38; duration: 1100; easing.type: Easing.OutCubic }
                        }
                        SequentialAnimation on opacity {
                            running: root.isListening
                            loops: Animation.Infinite
                            NumberAnimation { from: 0.75; to: 0.0; duration: 1100; easing.type: Easing.OutCubic }
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: root.isListening
                            ? ThemeBackend.red
                            : (listenBtnMa.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.22))
                        border.width: 1
                        border.color: root.isListening ? ThemeBackend.red : Qt.alpha(ThemeBackend.mauve, 0.65)

                        Behavior on color { ColorAnimation { duration: 140 } }

                        Text {
                            anchors.centerIn: parent
                            text: root.isListening ? "󰓛" : "󰎈"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(20)
                            color: (root.isListening || listenBtnMa.containsMouse) ? ThemeBackend.crust : ThemeBackend.mauve
                        }

                        MouseArea {
                            id: listenBtnMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleListening()
                        }
                    }
                }

                // Status & Source Switcher
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(4)

                    Text {
                        Layout.fillWidth: true
                        text: root.isListening
                            ? root.statusText
                            : (root.errorText !== "" ? root.errorText : root.statusText)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13)
                        font.bold: true
                        color: root.errorText !== "" && !root.isListening ? ThemeBackend.red : ThemeBackend.text
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        spacing: root.s(6)

                        Repeater {
                            model: [
                                { id: "system", icon: "󰓃", label: "System Audio" },
                                { id: "mic",    icon: "󰍬", label: "Microphone" }
                            ]

                            Rectangle {
                                required property var modelData
                                readonly property bool active: root.audioSourceMode === modelData.id
                                height: root.s(24)
                                width: srcRow.implicitWidth + root.s(14)
                                radius: root.s(7)
                                color: active
                                    ? ThemeBackend.mauve
                                    : (srcMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.8) : Qt.alpha(ThemeBackend.surface1, 0.4))
                                border.width: 1
                                border.color: active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.08)

                                RowLayout {
                                    id: srcRow
                                    anchors.centerIn: parent
                                    spacing: root.s(4)

                                    Text {
                                        text: modelData.icon
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(12)
                                        color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    }

                                    Text {
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(11)
                                        font.bold: active
                                        color: active ? ThemeBackend.crust : ThemeBackend.text
                                    }
                                }

                                MouseArea {
                                    id: srcMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!root.isListening) {
                                            root.audioSourceMode = modelData.id;
                                        }
                                        root.grabFocus();
                                    }
                                }
                            }
                        }
                    }
                }

                // Listen / Stop Text Button
                Rectangle {
                    Layout.preferredHeight: root.s(32)
                    Layout.preferredWidth: actionLbl.implicitWidth + root.s(22)
                    radius: root.s(9)
                    color: root.isListening
                        ? Qt.alpha(ThemeBackend.red, actionMa.containsMouse ? 0.95 : 0.8)
                        : (actionMa.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.85))

                    Text {
                        id: actionLbl
                        anchors.centerIn: parent
                        text: root.isListening ? "Stop" : "Listen"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        font.bold: true
                        color: ThemeBackend.crust
                    }

                    MouseArea {
                        id: actionMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.toggleListening()
                    }
                }
            }
        }

        // Current Match Card
        Rectangle {
            visible: root.currentResult !== null
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(98)
            radius: Math.max(ThemeBackend.borderRadius, root.s(12))
            color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.42 : 0.86)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.mauve, 0.35)

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(12)

                // Cover Art
                Rectangle {
                    Layout.preferredWidth: root.s(76)
                    Layout.preferredHeight: root.s(76)
                    radius: root.s(10)
                    color: Qt.alpha(ThemeBackend.surface1, 0.7)
                    clip: true

                    Image {
                        id: coverImg
                        anchors.fill: parent
                        source: (root.currentResult && root.currentResult.coverUrl) ? root.currentResult.coverUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: coverImg.status !== Image.Ready
                        text: "󰎆"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(28)
                        color: ThemeBackend.mauve
                    }
                }

                // Song Info + Quick Actions
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(4)

                    Text {
                        Layout.fillWidth: true
                        text: root.currentResult ? root.currentResult.title : ""
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(15)
                        font.bold: true
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: {
                            if (!root.currentResult) return "";
                            let parts = [root.currentResult.artist];
                            if (root.currentResult.album) parts.push(root.currentResult.album);
                            else if (root.currentResult.genre) parts.push(root.currentResult.genre);
                            return parts.join(" • ");
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.topMargin: root.s(4)
                        spacing: root.s(6)

                        // Copy button
                        Rectangle {
                            height: root.s(24)
                            width: copyRow.implicitWidth + root.s(14)
                            radius: root.s(7)
                            color: copyMa.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface1, 0.65)

                            RowLayout {
                                id: copyRow
                                anchors.centerIn: parent
                                spacing: root.s(4)
                                Text {
                                    text: root.copiedTag === "copied" ? "󰄬" : "󰆏"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                    color: copyMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                }
                                Text {
                                    text: root.copiedTag === "copied" ? "Copied!" : "Copy"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    color: copyMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                }
                            }

                            MouseArea {
                                id: copyMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.copySongText(root.currentResult)
                            }
                        }

                        // YouTube button
                        Rectangle {
                            height: root.s(24)
                            width: ytRow.implicitWidth + root.s(14)
                            radius: root.s(7)
                            color: ytMa.containsMouse ? ThemeBackend.red : Qt.alpha(ThemeBackend.surface1, 0.65)

                            RowLayout {
                                id: ytRow
                                anchors.centerIn: parent
                                spacing: root.s(4)
                                Text {
                                    text: "󰗃"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                    color: ytMa.containsMouse ? ThemeBackend.crust : ThemeBackend.red
                                }
                                Text {
                                    text: "YouTube"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    color: ytMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                }
                            }

                            MouseArea {
                                id: ytMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openSearch(root.currentResult, "youtube")
                            }
                        }

                        // Spotify button
                        Rectangle {
                            height: root.s(24)
                            width: spRow.implicitWidth + root.s(14)
                            radius: root.s(7)
                            color: spMa.containsMouse ? ThemeBackend.green : Qt.alpha(ThemeBackend.surface1, 0.65)

                            RowLayout {
                                id: spRow
                                anchors.centerIn: parent
                                spacing: root.s(4)
                                Text {
                                    text: "󰓇"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                    color: spMa.containsMouse ? ThemeBackend.crust : ThemeBackend.green
                                }
                                Text {
                                    text: "Spotify"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    color: spMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                }
                            }

                            MouseArea {
                                id: spMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openSearch(root.currentResult, "spotify")
                            }
                        }

                        // Shazam link button
                        Rectangle {
                            visible: !!(root.currentResult && root.currentResult.shazamUrl)
                            height: root.s(24)
                            width: shzRow.implicitWidth + root.s(14)
                            radius: root.s(7)
                            color: shzMa.containsMouse ? ThemeBackend.blue : Qt.alpha(ThemeBackend.surface1, 0.65)

                            RowLayout {
                                id: shzRow
                                anchors.centerIn: parent
                                spacing: root.s(4)
                                Text {
                                    text: "󰌹"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(12)
                                    color: shzMa.containsMouse ? ThemeBackend.crust : ThemeBackend.blue
                                }
                                Text {
                                    text: "Shazam"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    color: shzMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                }
                            }

                            MouseArea {
                                id: shzMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openSearch(root.currentResult, "shazam")
                            }
                        }
                    }
                }
            }
        }

        // History Header
        RowLayout {
            Layout.fillWidth: true
            visible: root.historyList.length > 0
            Layout.leftMargin: root.s(4)
            Layout.rightMargin: root.s(4)

            Text {
                text: "Recent Matches"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                font.bold: true
                color: ThemeBackend.subtext0
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "Clear"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                color: clearMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0

                MouseArea {
                    id: clearMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearHistory()
                }
            }
        }

        // History List
        ListView {
            id: historyView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: root.s(5)
            model: root.filteredHistory

            delegate: Rectangle {
                required property var modelData
                width: historyView.width
                height: root.s(44)
                radius: root.s(9)
                color: itemMa.containsMouse
                    ? Qt.alpha(ThemeBackend.surface1, 0.55)
                    : Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.22 : 0.55)
                border.width: 1
                border.color: (root.currentResult && root.currentResult.title === modelData.title && root.currentResult.artist === modelData.artist)
                    ? Qt.alpha(ThemeBackend.mauve, 0.45)
                    : Qt.alpha(ThemeBackend.text, 0.05)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.s(7)
                    spacing: root.s(10)

                    Rectangle {
                        Layout.preferredWidth: root.s(30)
                        Layout.preferredHeight: root.s(30)
                        radius: root.s(6)
                        color: Qt.alpha(ThemeBackend.surface1, 0.7)
                        clip: true

                        Image {
                            id: thumbImg
                            anchors.fill: parent
                            source: modelData.coverUrl || ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: thumbImg.status !== Image.Ready
                            text: "󰎆"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(14)
                            color: ThemeBackend.subtext0
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            Layout.fillWidth: true
                            text: modelData.title || ""
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            font.bold: true
                            color: ThemeBackend.text
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: modelData.artist || ""
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        text: "󰆏"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(14)
                        color: copyItemMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.subtext0

                        MouseArea {
                            id: copyItemMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copySongText(modelData)
                        }
                    }
                }

                MouseArea {
                    id: itemMa
                    anchors.fill: parent
                    anchors.rightMargin: root.s(26)
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.currentResult = modelData;
                        root.grabFocus();
                    }
                }
            }

            // Empty state when no history
            Text {
                anchors.centerIn: parent
                visible: root.filteredHistory.length === 0 && root.currentResult === null
                text: "Click Listen to identify a song playing on your PC or nearby"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                color: ThemeBackend.subtext0
                horizontalAlignment: Text.AlignHCenter
                width: parent.width - root.s(24)
                wrapMode: Text.WordWrap
            }
        }
    }
}
