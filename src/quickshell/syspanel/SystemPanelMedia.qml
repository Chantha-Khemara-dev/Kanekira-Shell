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
    readonly property bool bentoMode: panel.layoutMode === "bento"
    readonly property bool cardExpanded: panel.showMedia && (isMediaActive || panel.showMediaCard || (bentoMode && panel.alwaysShowMediaCard))
    readonly property string resolvedArtUrl: (isMediaActive && MprisController.artUrl)
        ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http")
            ? MprisController.artUrl
            : "file://" + MprisController.artUrl)
        : ""
    readonly property color musicAccent: player && player.identity && String(player.identity).toLowerCase().indexOf("spotify") !== -1
        ? "#1DB954" : (panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)

    function formatTime(sec) {
        sec = Math.floor(sec || 0);
        let m = Math.floor(sec / 60);
        let s = Math.floor(sec % 60);
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    Layout.fillWidth: true
    Layout.fillHeight: bentoMode && cardExpanded
    Layout.preferredHeight: !cardExpanded ? 0 : (bentoMode ? panel.s(126) : panel.s(94))
    Layout.minimumHeight: !cardExpanded ? 0 : (bentoMode ? panel.s(116) : panel.s(94))
    Layout.maximumHeight: !cardExpanded ? 0 : (bentoMode ? panel.s(260) : panel.s(94))
    visible: cardExpanded
    clip: true
    radius: panel.cardRadius
    color: panel.isBrutal ? ThemeBackend.brutalCreamAlt : (mediaGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.72))
    border.width: panel.isBrutal ? ThemeBackend.brutalBorderWidth : 1
    border.color: panel.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.text, 0.12)
    layer.enabled: panel.isBrutal
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: ThemeBackend.brutalInk
        shadowOpacity: 1.0
        shadowBlur: 0.0
        shadowVerticalOffset: panel.s(3)
        shadowHorizontalOffset: panel.s(3)
    }
    opacity: cardExpanded ? panel.introSliders : 0.0

    transform: Translate {
        x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introSliders)
    }

    Behavior on opacity {
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    GlassFill {
        id: mediaGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.24
    }

    // Soft blurred artwork tint behind Bento song card
    Image {
        id: mediaBackdrop
        anchors.fill: parent
        source: mediaCard.resolvedArtUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: mediaCard.bentoMode && mediaCard.resolvedArtUrl !== "" && status === Image.Ready
        opacity: 0.24
        layer.enabled: visible
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 0.72
            blurMax: 32
        }
    }

    // Soft colour wash keeps album art present without competing with the
    // song title and controls, especially on bright wallpapers.
    Rectangle {
        anchors.fill: parent
        visible: mediaCard.bentoMode
        radius: mediaCard.radius
        clip: true
        gradient: Gradient {
            GradientStop { position: 0.0; color: panel.isBrutal ? Qt.alpha("#ffffff", 0.55) : Qt.alpha(ThemeBackend.surface1, 0.18) }
            GradientStop { position: 0.45; color: panel.isBrutal ? Qt.alpha(ThemeBackend.brutalCream, 0.65) : Qt.alpha(ThemeBackend.base, 0.42) }
            GradientStop { position: 1.0; color: panel.isBrutal ? Qt.alpha(ThemeBackend.brutalCreamAlt, 0.85) : Qt.alpha(ThemeBackend.crust, 0.72) }
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: panel.s(10)

        GridLayout {
            anchors.fill: parent
            columns: mediaCard.bentoMode ? 1 : 2
            columnSpacing: panel.s(10)
            rowSpacing: panel.s(6)

            // Artwork (+ Track title inline when Bento compact mode)
            RowLayout {
                Layout.fillWidth: !mediaCard.bentoMode ? false : true
                Layout.alignment: mediaCard.bentoMode ? Qt.AlignTop : Qt.AlignVCenter
                spacing: panel.s(8)

                Rectangle {
                    id: artBox
                    Layout.preferredWidth: mediaCard.bentoMode ? panel.s(54) : panel.s(74)
                    Layout.preferredHeight: mediaCard.bentoMode ? panel.s(54) : panel.s(74)
                    Layout.alignment: Qt.AlignVCenter
                    radius: mediaCard.bentoMode ? panel.s(12) : panel.cardRadius
                    color: panel.isBrutal ? "#ffffff" : ThemeBackend.surface1
                    clip: true
                    border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : panel.s(1)
                    border.color: panel.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(mediaCard.musicAccent, 0.6)

                    Text {
                        anchors.centerIn: parent
                        text: (player && player.identity && player.identity.toLowerCase().indexOf("spotify") !== -1) ? "󰓇" : "󰎈"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: mediaCard.bentoMode ? panel.s(22) : panel.s(28)
                        color: mediaCard.musicAccent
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
                            source: mediaCard.resolvedArtUrl
                            fillMode: Image.PreserveAspectCrop
                            opacity: (mediaCard.isMediaActive && status === Image.Ready && MprisController.artUrl !== "") ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: 250 } }
                        }
                    }
                }

                // Track info shown beside small artwork in Bento mode
                ColumnLayout {
                    visible: mediaCard.bentoMode
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: panel.s(1)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: panel.s(4)

                        MarqueeText {
                            Layout.fillWidth: true
                            text: mediaCard.isMediaActive ? (MprisController.trackTitle || "Unknown Track") : "Nothing Playing"
                            color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: panel.s(11)
                            marqueeSpacing: panel.s(20)
                            active: mediaCard.isMediaActive
                        }

                        Rectangle {
                            visible: !!(player && player.identity)
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            implicitWidth: sourceLabel.implicitWidth + panel.s(12)
                            implicitHeight: sourceLabel.implicitHeight + panel.s(4)
                            radius: height / 2
                            color: panel.isBrutal ? "#ffffff" : Qt.alpha(mediaCard.musicAccent, 0.14)
                            border.width: panel.isBrutal ? Math.max(1.5, panel.s(1.6)) : 1
                            border.color: panel.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(mediaCard.musicAccent, 0.28)

                            Text {
                                id: sourceLabel
                                anchors.centerIn: parent
                                text: (player && player.identity) ? player.identity : ""
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: panel.s(8)
                                font.weight: Font.DemiBold
                                color: panel.isBrutal ? ThemeBackend.brutalInk : mediaCard.musicAccent
                                elide: Text.ElideRight
                                maximumLineCount: 1
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: mediaCard.isMediaActive ? (MprisController.trackArtist || "Unknown Artist") : "Tap play or open music"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: panel.s(9)
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }
            }

            // Track details (hidden in Bento because already beside artBox), seek bar, and playback buttons
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: panel.s(4)

                RowLayout {
                    visible: !mediaCard.bentoMode
                    Layout.fillWidth: true
                    spacing: panel.s(6)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        MarqueeText {
                            Layout.fillWidth: true
                            text: mediaCard.isMediaActive ? (MprisController.trackTitle || "Unknown Track") : "Nothing Playing"
                            color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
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
                            color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                            elide: Text.ElideRight
                            visible: text !== ""
                        }
                    }

                    Text {
                        text: (player && player.identity) ? player.identity : ""
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: panel.s(8)
                        font.weight: Font.DemiBold
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay1
                        Layout.alignment: Qt.AlignRight | Qt.AlignTop
                        visible: text !== ""
                    }
                }

                Item {
                    visible: mediaCard.bentoMode && !(mediaCard.isMediaActive && player && player.length > 0)
                    Layout.fillHeight: true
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
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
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
                        waveColor: mediaCard.musicAccent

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
                        color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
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
                        textColor: panel.isBrutal ? (isHoveredOrHighlighted ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                        onClicked: {
                            MprisController.previousForPlayer(player);
                        }
                    }

                    IconButton {
                        Layout.preferredWidth: panel.s(28)
                        Layout.preferredHeight: panel.s(28)
                        cornerRadius: panel.s(8)
                        buttonIcon: (mediaCard.isMediaActive && MprisController.isPlaying) ? "󰏤" : "󰐊"
                        iconFontSize: panel.s(14)
                        accentColor: mediaCard.musicAccent
                        textColor: ThemeBackend.crust
                        onClicked: {
                            if (player) MprisController.safeTogglePlaying(player);
                            else Quickshell.execDetached(["spotify"]);
                        }
                    }

                    IconButton {
                        Layout.preferredWidth: panel.s(24)
                        Layout.preferredHeight: panel.s(24)
                        cornerRadius: panel.s(6)
                        buttonIcon: "󰒭"
                        iconFontSize: panel.s(12)
                        accentColor: ThemeBackend.surface1
                        textColor: panel.isBrutal ? (isHoveredOrHighlighted ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                        onClicked: {
                            MprisController.nextForPlayer(player);
                        }
                    }
                }
            }
        }
    }
}
