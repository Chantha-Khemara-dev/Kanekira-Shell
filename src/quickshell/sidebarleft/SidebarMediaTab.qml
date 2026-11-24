import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import "../"
import "../reusables"

ColumnLayout {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }
    spacing: s(12)

    readonly property var player: typeof MprisController !== "undefined" ? MprisController.activePlayer : null
    readonly property bool hasPlayer: typeof MprisController !== "undefined" && MprisController.hasActivePlayer

    // ── Spotify card ──
    // The now-playing card above follows whichever MPRIS player is active.
    // This one is pinned to Spotify specifically, so music from other players
    // never takes it over, and Spotify can be launched straight from here.
    property var spotifyPlayer: null

    function refreshSpotifyPlayer() {
        let found = null;
        try {
            let players = Mpris.players.values;
            for (let i = 0; i < players.length; i++) {
                let p = players[i];
                if (!p) continue;
                let id = ((p.busName || "") + " " + (p.identity || "") + " " + (p.desktopEntry || "")).toLowerCase();
                if (id.indexOf("spotify") !== -1) { found = p; break; }
            }
        } catch (e) {}
        root.spotifyPlayer = found;
    }

    Component.onCompleted: root.refreshSpotifyPlayer()
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.refreshSpotifyPlayer()
    }

    readonly property bool hasSpotify: root.spotifyPlayer !== null
    readonly property bool spotifyPlaying: root.spotifyPlayer
        ? (root.spotifyPlayer.isPlaying === true || root.spotifyPlayer.playbackState === MprisPlaybackState.Playing)
        : false
    readonly property string spotifyArtUrl: {
        let p = root.spotifyPlayer;
        if (!p) return "";
        if (p === root.player && typeof MprisController !== "undefined" && MprisController.artUrl) return MprisController.artUrl;
        return (typeof p.trackArtUrl === "string") ? p.trackArtUrl : "";
    }
    function openSpotify() { Quickshell.execDetached(["spotify"]); }

    // Now Playing Card — hidden when it would just duplicate the Spotify card.
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: root.s(220)
        visible: !root.hasSpotify || root.player !== root.spotifyPlayer
        radius: root.s(14)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)
        clip: true

        Image {
            anchors.fill: parent
            visible: root.hasPlayer && MprisController.currentArtUrl !== ""
            source: root.hasPlayer ? MprisController.currentArtUrl : ""
            fillMode: Image.PreserveAspectCrop
            opacity: 0.22
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(14)
            spacing: root.s(10)

            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(12)

                Rectangle {
                    width: root.s(76); height: root.s(76); radius: root.s(10)
                    color: ThemeBackend.surface1; clip: true
                    Image {
                        anchors.fill: parent
                        visible: root.hasPlayer && MprisController.currentArtUrl !== ""
                        source: root.hasPlayer ? MprisController.currentArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: !root.hasPlayer || MprisController.currentArtUrl === ""
                        text: "󰎆"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(28)
                        color: ThemeBackend.overlay1
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(4)
                    Text {
                        Layout.fillWidth: true
                        text: root.hasPlayer ? (MprisController.trackTitle || "Unknown Track") : "Nothing is playing"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(14)
                        font.weight: Font.Bold
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.hasPlayer ? (MprisController.trackArtist || "") : "Start Spotify, YouTube Music, or any player"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Playback controls
            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: root.s(16)

                Rectangle {
                    width: root.s(38); height: root.s(38); radius: root.s(19)
                    color: prevMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.5)
                    Text { anchors.centerIn: parent; text: "󰒮"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(18); color: ThemeBackend.text }
                    MouseArea { id: prevMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.player && root.player.canGoPrevious) root.player.previous(); } }
                }

                Rectangle {
                    width: root.s(48); height: root.s(48); radius: root.s(24)
                    color: ThemeBackend.mauve
                    Text {
                        anchors.centerIn: parent
                        text: (root.hasPlayer && MprisController.isPlaying) ? "󰏤" : "󰐊"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(22)
                        color: ThemeBackend.crust
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { if (root.player && root.player.canTogglePlaying) root.player.togglePlaying(); }
                    }
                }

                Rectangle {
                    width: root.s(38); height: root.s(38); radius: root.s(19)
                    color: nextMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.5)
                    Text { anchors.centerIn: parent; text: "󰒭"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(18); color: ThemeBackend.text }
                    MouseArea { id: nextMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { if (root.player && root.player.canGoNext) root.player.next(); } }
                }
            }
        }
    }

    // ── Spotify card (pinned to Spotify's own MPRIS player) ──
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: root.hasSpotify ? root.s(148) : root.s(70)
        radius: root.s(14)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.75)
        border.width: 1
        border.color: cardMa.containsMouse ? Qt.rgba(0.114, 0.725, 0.329, 0.75) : Qt.rgba(0.114, 0.725, 0.329, 0.38)
        clip: true

        // Tap anywhere on the card to open the real Spotify app, just like
        // clicking an app icon. The playback buttons below sit on top and keep
        // their own actions.
        MouseArea {
            id: cardMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openSpotify()
        }

        // Subtle Spotify-green wash at the top of the card.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: root.s(2)
            color: "#1db954"
            opacity: root.hasSpotify ? 0.9 : 0.35
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(12)
            spacing: root.s(8)

            // Header: brand, status, launch button
            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(8)

                Rectangle {
                    Layout.preferredWidth: root.s(28)
                    Layout.preferredHeight: root.s(28)
                    radius: root.s(9)
                    color: Qt.rgba(0.114, 0.725, 0.329, 0.16)
                    Text {
                        anchors.centerIn: parent
                        text: "󰓇"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(15)
                        color: "#1db954"
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(1)
                    Text {
                        Layout.fillWidth: true
                        text: "Spotify"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13)
                        font.bold: true
                        color: ThemeBackend.text
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.hasSpotify ? (root.spotifyPlaying ? "Playing" : "Paused / idle") : "Not running"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9)
                        color: root.hasSpotify && root.spotifyPlaying ? "#1db954" : ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }

                // Clear launch action when Spotify isn't open yet.
                ClickButton {
                    visible: !root.hasSpotify
                    implicitHeight: root.s(30)
                    horizontalPadding: root.s(12)
                    cornerRadius: root.s(10)
                    buttonIcon: "󰓇"
                    buttonText: "Open Spotify"
                    textFontSize: root.s(11)
                    accentColor: "#1db954"
                    textColor: ThemeBackend.crust
                    onClicked: root.openSpotify()
                }
            }

            // Track + controls (only when Spotify is actually available)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: root.s(10)
                visible: root.hasSpotify

                Rectangle {
                    Layout.preferredWidth: root.s(52)
                    Layout.preferredHeight: root.s(52)
                    radius: root.s(8)
                    color: ThemeBackend.surface1
                    clip: true
                    Image {
                        anchors.fill: parent
                        visible: root.spotifyArtUrl !== ""
                        source: root.spotifyArtUrl
                        fillMode: Image.PreserveAspectCrop
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: root.spotifyArtUrl === ""
                        text: "󰎆"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(22)
                        color: ThemeBackend.overlay1
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(2)
                    Text {
                        Layout.fillWidth: true
                        text: root.spotifyPlayer && root.spotifyPlayer.trackTitle ? root.spotifyPlayer.trackTitle : "No track"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        font.bold: true
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.spotifyPlayer && root.spotifyPlayer.trackArtist ? root.spotifyPlayer.trackArtist : ""
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: root.s(8)

                    Rectangle {
                        width: root.s(30); height: root.s(30); radius: root.s(15)
                        color: spPrevMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.5)
                        Text { anchors.centerIn: parent; text: "󰒮"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(14); color: ThemeBackend.text }
                        MouseArea {
                            id: spPrevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (root.spotifyPlayer && root.spotifyPlayer.canGoPrevious) root.spotifyPlayer.previous(); }
                        }
                    }

                    Rectangle {
                        width: root.s(38); height: root.s(38); radius: root.s(19)
                        color: "#1db954"
                        Text {
                            anchors.centerIn: parent
                            text: root.spotifyPlaying ? "󰏤" : "󰐊"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(18)
                            color: ThemeBackend.crust
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (root.spotifyPlayer && root.spotifyPlayer.canTogglePlaying) root.spotifyPlayer.togglePlaying(); }
                        }
                    }

                    Rectangle {
                        width: root.s(30); height: root.s(30); radius: root.s(15)
                        color: spNextMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.5)
                        Text { anchors.centerIn: parent; text: "󰒭"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(14); color: ThemeBackend.text }
                        MouseArea {
                            id: spNextMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { if (root.spotifyPlayer && root.spotifyPlayer.canGoNext) root.spotifyPlayer.next(); }
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                visible: !root.hasSpotify
                text: "Tap anywhere on this card to open the Spotify app — its music will appear here."
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(10)
                color: ThemeBackend.subtext0
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Quick Search ──
    RowLayout {
        Layout.fillWidth: true
        spacing: root.s(8)

        Rectangle {
            Layout.preferredWidth: root.s(28)
            Layout.preferredHeight: root.s(28)
            radius: root.s(9)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.85)
            Text {
                anchors.centerIn: parent
                text: "󰗃"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(14)
                color: ThemeBackend.mauve
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: root.s(1)
            Text {
                Layout.fillWidth: true
                text: "Quick Search"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.bold: true
                color: ThemeBackend.text
            }
            Text {
                Layout.fillWidth: true
                text: "Search on YouTube Music"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9)
                color: ThemeBackend.subtext0
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: root.s(6)

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(40)
            radius: root.s(12)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
            border.width: 1
            border.color: ytIn.activeFocus ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.7) : Qt.rgba(1, 1, 1, 0.08)

            TextInput {
                id: ytIn
                anchors.fill: parent
                anchors.leftMargin: root.s(12)
                anchors.rightMargin: root.s(12)
                verticalAlignment: TextInput.AlignVCenter
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                clip: true
                onAccepted: {
                    if (text.trim() !== "") Quickshell.execDetached(["xdg-open", "https://music.youtube.com/search?q=" + encodeURIComponent(text.trim())]);
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: parent.text === ""
                    text: "Search song or artist…"
                    color: ThemeBackend.subtext0
                    font: parent.font
                }
            }
        }

        Rectangle {
            width: root.s(40); height: root.s(40); radius: root.s(12)
            color: searchMa.containsMouse ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.25) : ThemeBackend.surface1
            Text { anchors.centerIn: parent; text: "󰍉"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(17); color: ThemeBackend.text }
            MouseArea {
                id: searchMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["xdg-open", ytIn.text.trim() !== "" ? ("https://music.youtube.com/search?q=" + encodeURIComponent(ytIn.text.trim())) : "https://music.youtube.com"])
            }
        }
    }

    Item { Layout.fillHeight: true }
}
