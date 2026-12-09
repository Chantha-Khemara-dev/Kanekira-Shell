pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire
import "../../"
import "../"

StyledOverlayWidget {
    id: root

    readonly property int page: Math.max(0, Math.min(2, root.persistentStateEntry?.tabIndex ?? 0))
    function percent(v: real): string { return Math.round(Math.max(0, v) * 100) + "%"; }

    function formatSec(sec: real): string {
        const s = Math.max(0, Math.floor(sec || 0));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${r}` : `${m}:${r}`;
    }

    function iconForApp(node: var): string {
        if (!node) return "";
        const props = node.properties ?? {};
        const candidates = [
            props["application.icon-name"],
            props["application.process.binary"],
            props["application.name"]
        ].filter(Boolean);
        for (const c of candidates) {
            const entry = DesktopEntries.heuristicLookup(String(c));
            if (entry && entry.icon) {
                const p = Quickshell.iconPath(String(entry.icon), true);
                if (p) return p;
            }
            const direct = Quickshell.iconPath(String(c).toLowerCase(), true);
            if (direct) return direct;
        }
        return Quickshell.iconPath("audio-x-generic", true) || "";
    }

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(300 * root.d)
        implicitHeight: Math.round(320 * root.d)

        ColumnLayout {
            anchors.fill: parent
            spacing: Math.round(10 * root.d)

            OverlaySegments {
                Layout.fillWidth: true
                accessibleName: "Volume"
                options: [
                    { value: 0, label: "Output", glyph: "media_output" },
                    { value: 1, label: "Input", glyph: "mic" },
                    { value: 2, label: "Music", glyph: "music_note" }
                ]
                current: root.page
                onPicked: value => OverlayContext.setEntryProp(root.identifier, "tabIndex", value)
            }

            StackLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: root.page
                StreamPage { output: true }
                StreamPage { output: false }
                MusicPage {}
            }
        }
    }

    component StreamPage: ColumnLayout {
        id: page
        required property bool output
        property bool choosing: false
        readonly property var device: page.output ? Audio.defaultSink : Audio.defaultSource
        readonly property var devices: page.output ? Audio.outputs : Audio.inputs
        readonly property bool muted: page.device?.audio?.muted ?? false
        readonly property real level: page.device?.audio?.volume ?? 0
        readonly property var apps: {
            const list = [];
            for (const n of Audio.pipewireNodes()) {
                if (!n || !n.isStream || !n.audio) continue;
                if (Audio.isSerpantinumStream(n)) continue;
                if (n.properties?.["application.id"] === "org.PulseAudio.pavucontrol") continue;
                const isOut = n.isSink || n.properties?.["media.class"] === "Stream/Output/Audio";
                if (page.output ? isOut : !isOut) list.push(n);
            }
            list.sort((a, b) => Audio.getNodeAppName(a).localeCompare(Audio.getNodeAppName(b)));
            return list;
        }

        property bool emptyShown: page.apps.length === 0
        onAppsChanged: {
            if (page.apps.length > 0) {
                page.emptyShown = false;
                emptyWait.stop();
            } else {
                emptyWait.restart();
            }
        }
        Timer {
            id: emptyWait
            interval: 300
            onTriggered: page.emptyShown = page.apps.length === 0
        }
        onVisibleChanged: if (!page.visible) page.choosing = false
        spacing: Math.round(8 * root.d)

        Item {
            id: deviceButton
            Layout.fillWidth: true
            implicitHeight: Math.round(48 * root.d)

            Rectangle {
                anchors.fill: parent
                radius: OverlayLook.roundingSmall
                color: devArea.containsMouse ? OverlayLook.colLayer2Hover : OverlayLook.colLayer2
                Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }

                RowLayout {
                    anchors.fill: parent
                    spacing: Math.round(10 * root.d)
                    MaterialIcon {
                        Layout.leftMargin: Math.round(12 * root.d)
                        text: page.output ? "speaker" : "mic"
                        iconSize: Math.round(20 * root.d)
                        fill: 1
                        color: OverlayLook.colPrimary
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text {
                            Layout.fillWidth: true
                            text: page.output ? "Output device" : "Input device"
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeFootnote
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: Audio.getNodeName(page.device) || "-"
                            color: OverlayLook.colOnLayer1
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeBody
                            font.weight: Font.DemiBold
                        }
                    }
                    MaterialIcon {
                        Layout.rightMargin: Math.round(10 * root.d)
                        text: page.choosing ? "expand_less" : "expand_more"
                        iconSize: Math.round(18 * root.d)
                        color: OverlayLook.colSubtext
                    }
                }
            }

            MouseArea {
                id: devArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.choosing = !page.choosing
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: page.choosing
            clip: true
            spacing: Math.round(2 * root.d)
            boundsBehavior: Flickable.StopAtBounds
            model: page.devices
            delegate: Item {
                id: deviceRow
                required property var modelData
                readonly property bool current: deviceRow.modelData?.id === page.device?.id
                width: ListView.view.width
                implicitHeight: Math.round(36 * root.d)

                Rectangle {
                    anchors.fill: parent
                    radius: OverlayLook.roundingSmall
                    color: deviceRow.current
                        ? (rowArea.containsMouse ? OverlayLook.colToggleHover : OverlayLook.colToggle)
                        : (rowArea.containsMouse ? OverlayLook.colLayer2Hover : "transparent")
                    Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }

                    RowLayout {
                        anchors.fill: parent
                        spacing: Math.round(10 * root.d)
                        MaterialIcon {
                            Layout.leftMargin: Math.round(12 * root.d)
                            text: deviceRow.current ? "check" : page.output ? "speaker" : "mic"
                            iconSize: Math.round(16 * root.d)
                            color: deviceRow.current ? OverlayLook.colOnToggle : OverlayLook.colSubtext
                        }
                        Text {
                            Layout.fillWidth: true
                            Layout.rightMargin: Math.round(12 * root.d)
                            elide: Text.ElideRight
                            text: Audio.getNodeName(deviceRow.modelData)
                            color: deviceRow.current ? OverlayLook.colOnToggle : OverlayLook.colOnLayer1
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeBody
                            font.weight: deviceRow.current ? Font.DemiBold : Font.Normal
                        }
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (page.output) Audio.setDefaultOutput(deviceRow.modelData);
                        else Audio.setDefaultInput(deviceRow.modelData);
                        page.choosing = false;
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !page.choosing
            spacing: Math.round(8 * root.d)
            OverlayButton {
                size: Math.round(32 * root.d)
                glyph: page.output ? (page.muted ? "volume_off" : "volume_up") : (page.muted ? "mic_off" : "mic")
                tint: OverlayLook.colError
                toggled: page.muted
                tip: page.muted ? "Unmute" : "Mute"
                onClicked: Audio.toggleMute(page.device)
            }
            OverlaySlider {
                Layout.fillWidth: true
                opacity: page.muted ? 0.5 : 1
                stepSize: 0.01
                value: Math.min(1, page.level)
                onMoved: v => { if (page.device?.audio) page.device.audio.volume = Math.max(0, Math.min(1, v)); }
                onCommitted: v => { if (page.device?.audio) page.device.audio.volume = Math.max(0, Math.min(1, v)); }
            }
            Text {
                Layout.preferredWidth: Math.round(38 * root.d)
                horizontalAlignment: Text.AlignRight
                text: root.percent(page.level)
                color: page.muted ? OverlayLook.colError : OverlayLook.colOnLayer1
                font.family: OverlayLook.fontNumbers
                font.features: ({ "tnum": 1 })
                font.pixelSize: OverlayLook.typeMeta
                font.weight: Font.DemiBold
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    if (page.device?.audio) {
                        const v = page.level + (event.angleDelta.y > 0 ? 0.05 : -0.05);
                        page.device.audio.volume = Math.max(0, Math.min(1, v));
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: !page.choosing
            implicitHeight: 1
            color: OverlayLook.colHairline
        }

        Text {
            visible: !page.choosing
            Layout.leftMargin: Math.round(2 * root.d)
            text: "Apps"
            color: OverlayLook.colSubtext
            font.family: OverlayLook.fontMain
            font.pixelSize: OverlayLook.typeFootnote
            font.weight: Font.DemiBold
        }

        ListView {
            id: appList
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !page.choosing
            clip: true
            spacing: Math.round(4 * root.d)
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel { values: page.apps }
            delegate: AppRow {
                width: ListView.view.width
                capture: !page.output
            }
            Text {
                anchors.centerIn: parent
                opacity: page.emptyShown ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: OverlayLook.revealDuration } }
                text: page.output ? "No apps playing audio" : "No apps using microphone"
                color: OverlayLook.colFaint
                font.family: OverlayLook.fontMain
                font.pixelSize: OverlayLook.typeMeta
            }
        }
    }

    component AppRow: Item {
        id: app
        required property var modelData
        property bool capture: false
        readonly property PwNode node: app.modelData
        readonly property bool muted: app.node?.audio?.muted ?? false
        readonly property real level: app.node?.audio?.volume ?? 0
        function setLevel(v: real): void {
            if (app.node?.audio) app.node.audio.volume = Math.max(0, Math.min(1, v));
        }
        implicitHeight: Math.round(44 * root.d)
        PwObjectTracker { objects: app.node ? [app.node] : [] }

        RowLayout {
            anchors.fill: parent
            spacing: Math.round(10 * root.d)
            Image {
                Layout.alignment: Qt.AlignVCenter
                Layout.leftMargin: Math.round(4 * root.d)
                sourceSize.width: Math.round(24 * root.d)
                sourceSize.height: Math.round(24 * root.d)
                opacity: app.muted ? 0.45 : 1
                source: root.iconForApp(app.node)
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * root.d)
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: {
                            if (!app.node) return "";
                            const name = Audio.getNodeAppName(app.node);
                            const detail = Audio.getNodeSubDesc(app.node);
                            return detail && detail !== name && detail !== "Audio Stream" ? `${name} · ${detail}` : name;
                        }
                        color: OverlayLook.colOnLayer1
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeMeta
                        font.weight: Font.Medium
                    }
                    Text {
                        text: app.muted ? "Muted" : root.percent(app.level)
                        color: app.muted ? OverlayLook.colError : OverlayLook.colSubtext
                        font.family: OverlayLook.fontNumbers
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: OverlayLook.typeFootnote
                    }
                }
                OverlaySlider {
                    Layout.fillWidth: true
                    opacity: app.muted ? 0.45 : 1
                    stepSize: 0.01
                    value: Math.min(1, app.level)
                    onMoved: v => app.setLevel(v)
                    onCommitted: v => app.setLevel(v)
                }
            }
            OverlayButton {
                Layout.alignment: Qt.AlignVCenter
                size: Math.round(28 * root.d)
                glyph: app.capture ? (app.muted ? "mic_off" : "mic") : (app.muted ? "volume_off" : "volume_up")
                tint: OverlayLook.colError
                toggled: app.muted
                tip: app.muted ? "Unmute" : "Mute"
                onClicked: if (app.node?.audio) app.node.audio.muted = !app.node.audio.muted
            }
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => app.setLevel(app.level + (event.angleDelta.y > 0 ? 0.05 : -0.05))
        }
    }

    component MusicPage: Item {
        id: music
        readonly property MprisPlayer player: MprisController.activePlayer
        readonly property bool hasPlayer: music.player !== null
        readonly property real length: music.player?.length ?? 0
        readonly property real position: MprisController.livePosition
        readonly property bool seekable: (music.player?.canSeek ?? false) && music.length > 0
        property real heldFraction: -1
        readonly property real shownPosition: music.heldFraction >= 0 ? music.heldFraction * music.length : music.position
        onPlayerChanged: music.heldFraction = -1

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            enabled: music.player !== null && music.player.volumeSupported
            onWheel: event => {
                if (music.player) {
                    music.player.volume = Math.max(0, Math.min(1, music.player.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05)));
                }
            }
        }

        Column {
            anchors.centerIn: parent
            visible: !music.hasPlayer
            spacing: Math.round(6 * root.d)
            MaterialIcon {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "music_off"
                iconSize: Math.round(28 * root.d)
                color: OverlayLook.colFaint
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No media"
                color: OverlayLook.colFaint
                font.family: OverlayLook.fontMain
                font.pixelSize: OverlayLook.typeMeta
            }
        }

        ColumnLayout {
            anchors.fill: parent
            visible: music.hasPlayer
            spacing: Math.round(10 * root.d)

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(12 * root.d)
                Rectangle {
                    implicitWidth: Math.round(72 * root.d)
                    implicitHeight: implicitWidth
                    radius: OverlayLook.roundingSmall
                    color: OverlayLook.colLayer2
                    clip: true
                    MaterialIcon {
                        anchors.centerIn: parent
                        visible: cover.status !== Image.Ready
                        text: "music_note"
                        iconSize: Math.round(28 * root.d)
                        color: OverlayLook.colFaint
                    }
                    Image {
                        id: cover
                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: MprisController.artUrl ? ("file://" + MprisController.artUrl) : (MprisController.currentArtUrl || "")
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(2 * root.d)
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: MprisController.trackTitle || "No media"
                        color: OverlayLook.colOnLayer1
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeLabel
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        visible: text.length > 0
                        text: MprisController.trackArtist || ""
                        color: OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeMeta
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: music.length > 0
                spacing: Math.round(4 * root.d)
                OverlaySlider {
                    Layout.fillWidth: true
                    visible: music.seekable
                    stepSize: 0.001
                    value: Math.max(0, Math.min(1, music.position / Math.max(1, music.length)))
                    onMoved: v => music.heldFraction = v
                    onCommitted: v => {
                        if (music.player && music.player.canSeek) music.player.position = v * music.length;
                        music.heldFraction = -1;
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    visible: !music.seekable
                    implicitHeight: Math.round(4 * root.d)
                    radius: height / 2
                    color: OverlayLook.colRecessed
                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, music.position / Math.max(1, music.length)))
                        height: parent.height
                        radius: height / 2
                        color: OverlayLook.colPrimary
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        Layout.fillWidth: true
                        text: root.formatSec(music.shownPosition)
                        color: OverlayLook.colSubtext
                        font.family: OverlayLook.fontNumbers
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: OverlayLook.typeFootnote
                    }
                    Text {
                        text: root.formatSec(music.length)
                        color: OverlayLook.colSubtext
                        font.family: OverlayLook.fontNumbers
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: OverlayLook.typeFootnote
                    }
                }
            }

            Item { Layout.fillHeight: true }

            Row {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(12 * root.d)
                OverlayButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Math.round(38 * root.d)
                    glyph: "skip_previous"
                    filledGlyph: true
                    enabled: MprisController.canGoPreviousForPlayer(music.player)
                    tip: "Previous"
                    onClicked: MprisController.previousForPlayer(music.player)
                }
                OverlayButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Math.round(48 * root.d)
                    strong: true
                    glyph: MprisController.isPlaying ? "pause" : "play_arrow"
                    glyphSize: Math.round(26 * root.d)
                    enabled: music.player?.canTogglePlaying ?? false
                    tip: MprisController.isPlaying ? "Pause" : "Play"
                    onClicked: if (music.player) music.player.togglePlaying()
                }
                OverlayButton {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Math.round(38 * root.d)
                    glyph: "skip_next"
                    filledGlyph: true
                    enabled: MprisController.canGoNextForPlayer(music.player)
                    tip: "Next"
                    onClicked: MprisController.nextForPlayer(music.player)
                }
            }
        }
    }
}
