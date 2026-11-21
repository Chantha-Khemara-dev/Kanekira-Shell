import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../"
import "../reusables"
import "../reusables/display"
import "../reusables/media"

Rectangle {
    id: mediaCard
    required property var panel

    readonly property var player: MprisController.activePlayer
    readonly property bool isMediaActive: player !== null && (MprisController.trackTitle !== "" || MprisController.isPlaying)
    readonly property bool cardExpanded: isMediaActive || panel.showMediaCard

    function formatTime(sec) {
        sec = Math.floor(sec || 0);
        let m = Math.floor(sec / 60);
        let s = Math.floor(sec % 60);
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    Layout.fillWidth: true
    Layout.preferredHeight: cardExpanded ? panel.s(94) : 0
    Layout.maximumHeight: cardExpanded ? panel.s(94) : 0
    visible: Layout.preferredHeight > 0
    clip: true
    radius: panel.boxRadius
    color: mediaGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))
    opacity: cardExpanded ? panel.introSliders : 0.0

    transform: Translate {
        x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introSliders)
    }

    Behavior on Layout.preferredHeight {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    GlassFill {
        id: mediaGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.3
    }

    Item {
        anchors.fill: parent
        anchors.margins: panel.s(10)

        RowLayout {
            anchors.fill: parent
            spacing: panel.s(10)

            // Album Artwork with rounded corners
            Rectangle {
                id: artBox
                Layout.preferredWidth: panel.s(74)
                Layout.preferredHeight: panel.s(74)
                Layout.alignment: Qt.AlignVCenter
                radius: panel.cardRadius
                color: ThemeBackend.surface1
                clip: true

                Text {
                    anchors.centerIn: parent
                    text: (player && player.identity && player.identity.toLowerCase().indexOf("spotify") !== -1) ? "󰓇" : "󰎈"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: panel.s(28)
                    color: ThemeBackend.mauve
                    visible: !mediaCard.isMediaActive || !MprisController.artUrl || artImg.status !== Image.Ready
                }

                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: parent.radius
                    visible: false
                    layer.enabled: true
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: artMask
                    }

                    BoundedImage {
                        id: artImg
                        anchors.fill: parent
                        source: (mediaCard.isMediaActive && MprisController.artUrl)
                            ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http")
                                ? MprisController.artUrl
                                : "file://" + MprisController.artUrl)
                            : ""
                        fillMode: Image.PreserveAspectCrop
                        opacity: (mediaCard.isMediaActive && status === Image.Ready && MprisController.artUrl !== "") ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }
                }
            }

            // Track details, seek bar, and playback buttons
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: panel.s(2)

                // Track title & artist
                RowLayout {
                    Layout.fillWidth: true
                    spacing: panel.s(6)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        MarqueeText {
                            Layout.fillWidth: true
                            text: mediaCard.isMediaActive ? (MprisController.trackTitle || "Unknown Track") : "Nothing Playing"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: panel.s(12)
                            marqueeSpacing: panel.s(24)
                            active: mediaCard.isMediaActive
                        }

                        Text {
                            Layout.fillWidth: true
                            text: mediaCard.isMediaActive ? (MprisController.trackArtist || "Unknown Artist") : ""
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: panel.s(9)
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                            visible: text !== ""
                        }
                    }

                    // MPRIS player source badge
                    Text {
                        text: (player && player.identity) ? player.identity : ""
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: panel.s(8)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.overlay1
                        Layout.alignment: Qt.AlignRight | Qt.AlignTop
                        visible: text !== ""
                    }
                }

                // Progress SeekBar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: panel.s(4)
                    visible: mediaCard.isMediaActive && player && player.length > 0

                    Text {
                        text: mediaCard.isMediaActive && player ? mediaCard.formatTime(MprisController.livePosition) : "00:00"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: panel.s(8)
                        color: ThemeBackend.subtext0
                        Layout.alignment: Qt.AlignVCenter
                    }

                    WavySeekBar {
                        id: progBar
                        Layout.fillWidth: true
                        Layout.preferredHeight: panel.s(14)
                        Layout.maximumHeight: panel.s(14)
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        from: 0.0
                        to: (player && player.length > 0) ? player.length : 100.0
                        value: MprisController.livePosition
                        playing: player ? player.isPlaying : false
                        waveColor: ThemeBackend.mauve

                        property bool seekPending: false

                        Timer {
                            id: seekTimer
                            interval: 1000
                            onTriggered: progBar.seekPending = false
                        }

                        Connections {
                            target: MprisController
                            function onLivePositionChanged() {
                                if (!progBar.isDragging && !progBar.seekPending) {
                                    progBar.value = MprisController.livePosition;
                                }
                            }
                        }

                        onMoved: val => {
                            if (player && player.canSeek) {
                                progBar.seekPending = true;
                                seekTimer.restart();
                                progBar.value = val;
                                player.position = val;
                            }
                        }
                    }

                    Text {
                        text: mediaCard.isMediaActive && player ? mediaCard.formatTime(player.length) : "00:00"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: panel.s(8)
                        color: ThemeBackend.subtext0
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                // Media Control Buttons Row
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: panel.s(12)

                    IconButton {
                        Layout.preferredWidth: panel.s(24)
                        Layout.preferredHeight: panel.s(24)
                        cornerRadius: panel.s(6)
                        buttonIcon: "󰒮"
                        iconFontSize: panel.s(12)
                        accentColor: ThemeBackend.surface1
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
                        onClicked: {
                            if (player && player.canGoPrevious) player.previous();
                        }
                    }

                    IconButton {
                        Layout.preferredWidth: panel.s(28)
                        Layout.preferredHeight: panel.s(28)
                        cornerRadius: panel.s(8)
                        buttonIcon: (mediaCard.isMediaActive && MprisController.isPlaying) ? "󰏤" : "󰐊"
                        iconFontSize: panel.s(14)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        onClicked: {
                            if (player && player.canTogglePlaying) player.togglePlaying();
                            else if (!player) Quickshell.execDetached(["spotify"]);
                        }
                    }

                    IconButton {
                        Layout.preferredWidth: panel.s(24)
                        Layout.preferredHeight: panel.s(24)
                        cornerRadius: panel.s(6)
                        buttonIcon: "󰒭"
                        iconFontSize: panel.s(12)
                        accentColor: ThemeBackend.surface1
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
                        onClicked: {
                            if (player && player.canGoNext) player.next();
                        }
                    }
                }
            }
        }
    }
}
