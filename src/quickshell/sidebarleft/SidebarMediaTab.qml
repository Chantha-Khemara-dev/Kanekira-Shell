import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

ColumnLayout {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }
    spacing: s(12)

    readonly property var player: typeof MprisController !== "undefined" ? MprisController.activePlayer : null
    readonly property bool hasPlayer: typeof MprisController !== "undefined" && MprisController.hasActivePlayer

    // Now Playing Card
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: root.s(220)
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

    // Quick Search YouTube Music
    Text {
        text: "󰗃  Quick Search YouTube Music"
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.s(12)
        font.weight: Font.DemiBold
        color: ThemeBackend.subtext1
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: root.s(6)

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(36)
            radius: root.s(10)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
            border.width: 1
            border.color: ytIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

            TextInput {
                id: ytIn
                anchors.fill: parent
                anchors.leftMargin: root.s(10)
                anchors.rightMargin: root.s(10)
                verticalAlignment: TextInput.AlignVCenter
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                clip: true
                onAccepted: {
                    if (text.trim() !== "") Quickshell.execDetached(["xdg-open", "https://music.youtube.com/search?q=" + encodeURIComponent(text.trim())]);
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: parent.text === ""
                    text: "Search song or artist..."
                    color: ThemeBackend.overlay0
                    font: parent.font
                }
            }
        }

        Rectangle {
            width: root.s(36); height: root.s(36); radius: root.s(10)
            color: ThemeBackend.surface1
            Text { anchors.centerIn: parent; text: "󰍉"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(16); color: ThemeBackend.text }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["xdg-open", ytIn.text.trim() !== "" ? ("https://music.youtube.com/search?q=" + encodeURIComponent(ytIn.text.trim())) : "https://music.youtube.com"])
            }
        }
    }

    Item { Layout.fillHeight: true }
}
