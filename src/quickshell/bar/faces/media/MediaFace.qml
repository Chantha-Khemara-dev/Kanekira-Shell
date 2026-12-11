import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("media")

    readonly property string infoMode: String(readSetting("mediaInfoMode", "", "duration"))
    readonly property real configuredWidth: Number(readSetting("mediaWidth", "", 120))
    readonly property bool showControls: Boolean(readSetting("mediaShowControls", "", true))
    readonly property bool hideWhenIdle: Boolean(readSetting("mediaHideWhenIdle", "", false))
    readonly property bool idleHidden: hideWhenIdle && !isPreview && !isMediaActive
    readonly property bool isFaceVisible: !idleHidden
    readonly property bool showIcon: isVertical ? (Boolean(readSetting("mediaShowIcon", "", true)) || !showControls) : Boolean(readSetting("mediaShowIcon", "", true))
    readonly property string mediaStyle: String(readSetting("mediaStyle", "", "classic"))
    readonly property bool isAmbient: mediaStyle === "ambient"
    readonly property bool showArtBackground: isAmbient
    readonly property bool isChristmas: mediaStyle === "christmas"
    readonly property bool isBrutal: mediaStyle === "brutal"
    readonly property bool hatOnThumb: isChristmas && showIcon
    readonly property bool hatOnPlay: isChristmas && !showIcon && showControls
    readonly property real christmasUnit: s(isCompact ? 0.7 : 0.8)
    readonly property real hatRoom: (isChristmas && isVertical && hatOnThumb) ? s(isCompact ? 8 : 9) : 0
    readonly property color buttonFill: {
        let base = isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0;
        return isChristmas ? Qt.tint(base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.2)) : base;
    }
    readonly property bool christmasRunning: isChristmas && isFaceVisible && root.visible && moduleActive && (!barWindow || (barWindow.visible !== false && barWindow.isStartupReady !== false))
    readonly property var progressPlayer: isVertical ? targetPlayer : player
    readonly property real playProgress: {
        if (isPreview) return 0.42;
        if (!progressPlayer || !(progressPlayer.length > 0)) return 0;
        return Math.max(0, Math.min(1, MprisController.livePosition / progressPlayer.length));
    }

    // Neo-Brutalism layout & theme tokens
    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalSubText: "#4b4b55"
    readonly property color brutalHoverYellow: "#ffe97d"
    readonly property color brutalBtnBg: "#ffffff"
    readonly property color brutalTrackBg: "#e7ddd0"
    readonly property real brutalBorder: Math.max(1.6, s(2))
    readonly property real brutalShadow: Math.max(2, Math.round(s(isCompact ? 2 : 3)))
    readonly property real brutalRadius: s(isCompact ? 6 : 7)
    readonly property real brutalOuterMargin: s(isCompact ? 2 : 3)
    readonly property real brutalInnerPad: s(isCompact ? 4 : 5)
    readonly property real brutalThumbSize: s(isCompact ? 22 : 24)
    readonly property real brutalBtnSize: s(isCompact ? 22 : 24)
    readonly property real brutalBtnGap: s(isCompact ? 3 : 4)
    readonly property real brutalContentGap: s(isCompact ? 6 : 8)
    readonly property real brutalCardH: s(isCompact ? 32 : 35)
    readonly property real brutalVertCardW: s(isCompact ? 32 : 36)

    property var player: MprisController.activePlayer
    readonly property bool hasArt: !isPreview && isMediaActive && !!MprisController.artUrl

    readonly property var targetPlayer: MprisController.targetPlayer
    property bool hasTargetPlayer: targetPlayer !== null
    property bool isMediaActive: isVertical
        ? (targetPlayer !== null && targetPlayer.playbackState !== MprisPlaybackState.Stopped && targetPlayer.trackTitle !== "")
        : (isPreview || (player !== null && player.playbackState !== MprisPlaybackState.Stopped && player.trackTitle !== ""))
    readonly property bool isPlaying: isVertical
        ? (targetPlayer ? (targetPlayer.playbackState === MprisPlaybackState.Playing || targetPlayer.isPlaying) : false)
        : (isPreview || (isMediaActive && (player ? (player.playbackState === MprisPlaybackState.Playing || player.isPlaying) : MprisController.isPlaying)))

    property string rawArtUrl: {
        if (!targetPlayer) return "";
        if (targetPlayer === MprisController.activePlayer) {
            return MprisController.artUrl;
        }
        return targetPlayer.trackArtUrl || "";
    }

    property string activeArtUrl: {
        if (isPreview || !rawArtUrl) return "";
        if (rawArtUrl.startsWith("file://") || rawArtUrl.startsWith("http")) return rawArtUrl;
        return "file://" + rawArtUrl;
    }

    readonly property string ambientArtUrl: {
        if (isVertical) return isMediaActive ? activeArtUrl : "";
        if (!hasArt) return "";
        let url = MprisController.artUrl;
        return (url.startsWith("file://") || url.startsWith("http")) ? url : "file://" + url;
    }

    property real colWidth: s(configuredWidth - (isCompact ? 4 : 0))
    property real innerSpacing: s(isCompact ? 6 : 8)
    property real btnSpacing: s(isCompact ? 3 : 4)
    property real sidePadding: s(isCompact ? 6 : 8)

    readonly property real brutalVertContentH: {
        let h = 0;
        let parts = 0;
        if (showIcon) {
            h += brutalThumbSize;
            parts++;
        }
        if (isMediaActive) {
            if (parts > 0) h += s(4);
            h += s(4);
            parts++;
        }
        if (showControls) {
            if (parts > 0) h += s(5);
            h += brutalBtnSize * 3 + brutalBtnGap * 2;
        }
        return h;
    }

    property real baseHeight: {
        if (isBrutal) {
            return brutalVertContentH + (brutalInnerPad + brutalBorder) * 2 + brutalShadow + brutalOuterMargin * 2;
        }
        let h = s(isCompact ? 8 : 9) + hatRoom;
        if (showIcon) h += s(isCompact ? 26 : 28);
        if (showIcon && showControls) h += s(isCompact ? 4 : 5);
        if (showControls) h += s(isCompact ? 74 : 80) + s(isCompact ? 6 : 8);
        return h;
    }

    property real targetLength: {
        if (module && !module.moduleActive) return 0;
        if (idleHidden) return 0;
        if (isVertical) return baseHeight;
        if (isBrutal) {
            let thumbW = showIcon ? (brutalThumbSize + brutalContentGap) : 0;
            let btnW = showControls ? (brutalContentGap + brutalBtnSize * 3 + brutalBtnGap * 2) : 0;
            let framePad = (brutalInnerPad + brutalBorder) * 2;
            return framePad + thumbW + colWidth + btnW + brutalShadow + brutalOuterMargin * 2;
        }
        let iconW = 0;
        if (showIcon) {
            let thumbW = s(isCompact ? 26 : 28);
            let gapInfo = s(isCompact ? 8 : 10);
            iconW = thumbW + gapInfo;
        }
        let btnW = 0;
        if (showControls) {
            btnW = s(isCompact ? 28 : 30) * 3 + btnSpacing * 2 + innerSpacing;
        }
        let margins = sidePadding * 2;
        return iconW + colWidth + btnW + margins;
    }

    implicitWidth: isVertical ? (isPreview ? s(56) : (activeTarget ? activeTarget.width : 0)) : targetLength
    implicitHeight: isVertical ? targetLength : s(isCompact ? 40 : 44)

    Item {
        id: ambientBackground
        anchors.fill: parent
        readonly property bool artReady: root.ambientArtUrl !== "" && ambientArt.status === Image.Ready
        readonly property bool shown: root.showArtBackground && (root.isPreview || artReady)
        opacity: shown ? 1.0 : 0.0
        visible: opacity > 0 && width > 0 && height > 0

        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        layer.enabled: visible
        layer.effect: ShaderEffect {
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d feather: root.isVertical
                ? Qt.vector2d(0, Math.min(height * 0.5, width))
                : Qt.vector2d(Math.min(width * 0.5, height), 0)
            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/soft_edge_mask.frag.qsb"
        }

        Item {
            id: ambientSource
            anchors.fill: parent
            anchors.margins: -root.s(16)

            layer.enabled: ambientBackground.visible
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1.0
                blurMax: 16
            }

            Rectangle {
                anchors.fill: parent
                visible: root.isPreview
                gradient: Gradient {
                    orientation: root.isVertical ? Gradient.Vertical : Gradient.Horizontal
                    GradientStop { position: 0.0; color: ThemeBackend.mauve }
                    GradientStop { position: 1.0; color: ThemeBackend.blue }
                }
            }

            BoundedImage {
                id: ambientArt
                anchors.centerIn: parent
                width: root.isVertical ? parent.width : parent.width * 0.8
                height: root.isVertical ? parent.height * 0.8 : parent.height
                source: root.ambientArtUrl
                fillMode: Image.PreserveAspectCrop
            }

            ShaderEffectSource {
                anchors.left: parent.left
                anchors.top: parent.top
                width: root.isVertical ? parent.width : ambientArt.x + 1
                height: root.isVertical ? ambientArt.y + 1 : parent.height
                sourceItem: ambientArt
                sourceRect: root.isVertical ? Qt.rect(0, 0, ambientArt.width, 1) : Qt.rect(0, 0, 1, ambientArt.height)
            }

            ShaderEffectSource {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: root.isVertical ? parent.width : ambientArt.x + 1
                height: root.isVertical ? ambientArt.y + 1 : parent.height
                sourceItem: ambientArt
                sourceRect: root.isVertical ? Qt.rect(0, ambientArt.height - 1, ambientArt.width, 1) : Qt.rect(ambientArt.width - 1, 0, 1, ambientArt.height)
            }
        }

        Rectangle {
            anchors.fill: parent
            color: ThemeBackend.base
            opacity: 0.52
        }
    }

    Loader {
        active: root.isChristmas
        anchors.fill: parent
        sourceComponent: Component {
            MediaChristmasDecor {
                u: root.christmasUnit
                running: root.christmasRunning
                snowVisible: root.isMediaActive
                snowMoving: root.isPlaying
                showProgress: root.isMediaActive && !root.isVertical
                showGarland: !root.isVertical
                progress: root.playProgress
                cornerInset: Math.min(root.height / 2, (root.module && root.module.radius !== undefined) ? root.module.radius : ThemeBackend.borderRadius) * 0.8
                sideInset: root.s(8)
            }
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.isBrutal
            ? (root.isVertical ? brutalVerticalBody : brutalHorizontalBody)
            : (root.isVertical ? verticalBody : horizontalBody)
    }

    component ChristmasHat: SantaHat {
        u: root.christmasUnit * 0.75
        swaying: root.christmasRunning
        baseRotation: root.isVertical ? 6 : 14
        x: root.isVertical ? (root.s(root.isCompact ? 26 : 28) - width) / 2 + root.s(1) : -root.s(3)
        y: -height + root.s(root.isCompact ? 5 : 6)
        z: 5
    }

    component ButtonDecor: Loader {
        id: buttonDecor
        property color bulbColor: Festive.red
        property int seed: 1
        anchors.fill: parent
        active: root.isChristmas
        sourceComponent: FestivePillDecor {
            radius: buttonDecor.parent ? buttonDecor.parent.cornerRadius : 0
            u: root.s(1)
            compact: true
            hovered: buttonDecor.parent ? buttonDecor.parent.isHoveredOrHighlighted : false
            running: root.christmasRunning
            mirrored: I18n.rtl
            seed: buttonDecor.seed
            bulbColor: buttonDecor.bulbColor
            bulbPeriod: 1100 + buttonDecor.seed * 90
            showHolly: false
            showSparkle: false
            showGarland: false
            showHat: false
        }
    }

    // Reusable tactile Neo-Brutal control button
    component BrutalMediaBtn: Item {
        id: bBtn
        property string iconText: ""
        property real iconSize: root.s(root.isCompact ? 8 : 9)
        property color fillColor: root.brutalBtnBg
        property color hoverColor: root.brutalHoverYellow
        property color fgColor: root.brutalInk
        property real cornerRadius: root.s(4.5)
        property real shadowDist: 1.5
        signal clicked()

        readonly property real plateW: Math.max(0, width - shadowDist)
        readonly property real plateH: Math.max(0, height - shadowDist)
        readonly property real shift: bBtnMouse.pressed ? shadowDist : 0

        Rectangle {
            x: bBtn.shadowDist
            y: bBtn.shadowDist
            width: bBtn.plateW
            height: bBtn.plateH
            radius: bBtn.cornerRadius
            color: root.brutalInk
        }

        Rectangle {
            x: bBtn.shift
            y: bBtn.shift
            width: bBtn.plateW
            height: bBtn.plateH
            radius: bBtn.cornerRadius
            color: bBtnMouse.containsMouse ? bBtn.hoverColor : bBtn.fillColor
            border.width: 1.5
            border.color: root.brutalInk

            Behavior on x { NumberAnimation { duration: bBtnMouse.pressed ? 50 : 85; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: bBtnMouse.pressed ? 50 : 85; easing.type: Easing.OutCubic } }
            Behavior on color { ColorAnimation { duration: 120 } }

            Text {
                anchors.centerIn: parent
                text: bBtn.iconText
                font.family: ThemeBackend.iconFont
                font.pixelSize: bBtn.iconSize
                font.weight: Font.Black
                color: bBtn.fgColor
            }
        }

        MouseArea {
            id: bBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: bBtn.clicked()
        }
    }

    // Neo-Brutalism layout (Top / Bottom Bar)
    Component {
        id: brutalHorizontalBody

        Item {
            readonly property real cardW: Math.max(0, width - root.brutalOuterMargin * 2 - root.brutalShadow)
            readonly property real cardH: Math.min(root.brutalCardH, Math.max(0, height - root.brutalShadow - 2))
            readonly property real cardX: root.brutalOuterMargin
            readonly property real cardY: Math.round((height - (cardH + root.brutalShadow)) / 2)

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                x: parent.cardX + root.brutalShadow
                y: parent.cardY + root.brutalShadow
                width: parent.cardW
                height: parent.cardH
                radius: root.brutalRadius
                color: root.brutalInk
            }

            // Main cream card with bold black border
            Rectangle {
                id: brutalCard
                x: parent.cardX
                y: parent.cardY
                width: parent.cardW
                height: parent.cardH
                radius: root.brutalRadius
                color: root.brutalCream
                border.width: root.brutalBorder
                border.color: root.brutalInk

                Row {
                    id: brutalRow
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                    anchors.leftMargin: root.brutalInnerPad + root.brutalBorder
                    spacing: root.brutalContentGap

                    MouseArea {
                        id: brutalInfoMouse
                        width: brutalInfoRow.implicitWidth
                        height: brutalCard.height - root.brutalBorder * 2
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("music")

                        Row {
                            id: brutalInfoRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.brutalContentGap

                            // Album cover with crisp black border & mini hard shadow
                            Item {
                                visible: root.showIcon
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.brutalThumbSize
                                height: root.brutalThumbSize

                                readonly property real thumbShadow: 1.5
                                readonly property real thumbW: Math.max(0, width - thumbShadow)
                                readonly property real thumbH: Math.max(0, height - thumbShadow)
                                readonly property real thumbRadius: root.s(4.5)

                                Rectangle {
                                    x: parent.thumbShadow
                                    y: parent.thumbShadow
                                    width: parent.thumbW
                                    height: parent.thumbH
                                    radius: parent.thumbRadius
                                    color: root.brutalInk
                                }

                                Rectangle {
                                    id: brutalThumbPlate
                                    x: brutalInfoMouse.pressed ? parent.thumbShadow : 0
                                    y: brutalInfoMouse.pressed ? parent.thumbShadow : 0
                                    width: parent.thumbW
                                    height: parent.thumbH
                                    radius: parent.thumbRadius
                                    color: root.moduleAccent
                                    border.width: 1.5
                                    border.color: root.brutalInk

                                    Behavior on x { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
                                    Behavior on y { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰎈"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(root.isCompact ? 11 : 12)
                                        color: ThemeBackend.onColor(root.moduleAccent)
                                        visible: !root.hasArt || brutalArtImg.status !== Image.Ready
                                    }

                                    Item {
                                        anchors.fill: parent
                                        anchors.margins: 1.5
                                        visible: root.hasArt && brutalArtImg.status === Image.Ready

                                        BoundedImage {
                                            id: brutalArtImg
                                            anchors.fill: parent
                                            source: root.hasArt ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http") ? MprisController.artUrl : "file://" + MprisController.artUrl) : ""
                                            fillMode: Image.PreserveAspectCrop
                                            visible: false
                                        }

                                        MultiEffect {
                                            anchors.fill: brutalArtImg
                                            source: brutalArtImg
                                            maskEnabled: true
                                            maskSource: brutalArtMask
                                        }

                                        Item {
                                            id: brutalArtMask
                                            anchors.fill: parent
                                            layer.enabled: true
                                            visible: false

                                            Rectangle {
                                                anchors.fill: parent
                                                radius: Math.max(1, brutalThumbPlate.radius - 1.5)
                                                color: "black"
                                            }
                                        }
                                    }
                                }
                            }

                            // Track title, subtitle & crisp flat progress bar
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.colWidth
                                spacing: root.s(1)

                                MarqueeText {
                                    width: parent.width
                                    text: root.isPreview
                                        ? I18n.t("guide.bar.media.preview.title", "Song title")
                                        : (root.isMediaActive ? (player ? player.trackTitle : "") : I18n.t("music.nothing_playing"))
                                    color: root.brutalInk
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: root.s(root.isCompact ? 10.5 : 11.5)
                                    marqueeSpacing: root.s(40)
                                    speed: 30
                                    active: Boolean(root.visible && (!barWindow || barWindow.visible) && (!module || module.moduleActive) && root.isPlaying)
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    visible: root.isMediaActive
                                    text: root.infoMode === "author"
                                        ? (root.isPreview ? I18n.t("guide.bar.media.preview.author", "Song author") : (root.isMediaActive && player ? (player.trackArtist || "") : ""))
                                        : (root.isPreview ? "01:24 / 03:42" : (root.isMediaActive && player ? (MprisController.formatTime(MprisController.livePosition) + " / " + MprisController.formatTime(player.length)) : ""))
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Bold
                                    font.pixelSize: root.s(root.isCompact ? 8.5 : 9)
                                    color: root.brutalSubText
                                }

                                // Flat Neo-Brutal progress strip
                                Rectangle {
                                    visible: root.isMediaActive
                                    width: parent.width
                                    height: Math.max(3.5, root.s(3.5))
                                    radius: height / 2
                                    color: root.brutalTrackBg
                                    border.width: 1
                                    border.color: root.brutalInk
                                    clip: true

                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 1
                                        width: Math.max(0, (parent.width - 2) * root.playProgress)
                                        radius: height / 2
                                        color: root.moduleAccent

                                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                    }
                                }
                            }
                        }
                    }

                    // Tactile Neo-Brutal control buttons
                    Row {
                        visible: root.showControls
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.brutalBtnGap

                        BrutalMediaBtn {
                            width: root.brutalBtnSize
                            height: root.brutalBtnSize
                            iconText: "󰒮"
                            iconSize: root.s(root.isCompact ? 7 : 8)
                            fillColor: root.brutalBtnBg
                            hoverColor: root.brutalHoverYellow
                            fgColor: root.brutalInk
                            onClicked: MprisController.previousForPlayer(player)
                        }

                        BrutalMediaBtn {
                            width: root.brutalBtnSize
                            height: root.brutalBtnSize
                            iconText: root.isPlaying ? "󰏤" : "󰐊"
                            iconSize: root.s(root.isCompact ? 8.5 : 9.5)
                            fillColor: root.moduleAccent
                            hoverColor: Qt.lighter(root.moduleAccent, 1.08)
                            fgColor: ThemeBackend.onColor(root.moduleAccent)
                            onClicked: if (player && player.canTogglePlaying) player.togglePlaying()
                        }

                        BrutalMediaBtn {
                            width: root.brutalBtnSize
                            height: root.brutalBtnSize
                            iconText: "󰒭"
                            iconSize: root.s(root.isCompact ? 7 : 8)
                            fillColor: root.brutalBtnBg
                            hoverColor: root.brutalHoverYellow
                            fgColor: root.brutalInk
                            onClicked: MprisController.nextForPlayer(player)
                        }
                    }
                }
            }
        }
    }

    // Neo-Brutalism layout (Side / Vertical Bar)
    Component {
        id: brutalVerticalBody

        Item {
            readonly property real cardW: Math.min(root.brutalVertCardW, Math.max(root.s(26), width - root.brutalShadow - root.brutalOuterMargin * 2))
            readonly property real cardH: Math.max(0, height - root.brutalOuterMargin * 2 - root.brutalShadow)
            readonly property real cardX: Math.round((width - (cardW + root.brutalShadow)) / 2)
            readonly property real cardY: root.brutalOuterMargin

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                enabled: !root.isPreview
                hoverEnabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.itemEntered(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }
                onExited: {
                    SideMusicController.itemExited();
                }
                onClicked: {
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.toggle(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }
            }

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                x: parent.cardX + root.brutalShadow
                y: parent.cardY + root.brutalShadow
                width: parent.cardW
                height: parent.cardH
                radius: root.brutalRadius
                color: root.brutalInk
            }

            // Vertical cream card with bold black border
            Rectangle {
                id: brutalVertCard
                x: parent.cardX
                y: parent.cardY
                width: parent.cardW
                height: parent.cardH
                radius: root.brutalRadius
                color: root.brutalCream
                border.width: root.brutalBorder
                border.color: root.brutalInk

                Column {
                    anchors.centerIn: parent
                    spacing: root.s(4)

                    // Album thumbnail
                    Item {
                        visible: root.showIcon
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.brutalThumbSize
                        height: root.brutalThumbSize

                        readonly property real thumbShadow: 1.5
                        readonly property real thumbW: Math.max(0, width - thumbShadow)
                        readonly property real thumbH: Math.max(0, height - thumbShadow)
                        readonly property real thumbRadius: root.s(4.5)

                        Rectangle {
                            x: parent.thumbShadow
                            y: parent.thumbShadow
                            width: parent.thumbW
                            height: parent.thumbH
                            radius: parent.thumbRadius
                            color: root.brutalInk
                        }

                        Rectangle {
                            id: brutalSideThumbPlate
                            x: brutalSideThumbMouse.pressed ? parent.thumbShadow : 0
                            y: brutalSideThumbMouse.pressed ? parent.thumbShadow : 0
                            width: parent.thumbW
                            height: parent.thumbH
                            radius: parent.thumbRadius
                            color: root.moduleAccent
                            border.width: 1.5
                            border.color: root.brutalInk

                            Behavior on x { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 60; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰎈"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(root.isCompact ? 11 : 12)
                                color: ThemeBackend.onColor(root.moduleAccent)
                                visible: !root.isMediaActive || root.activeArtUrl === "" || brutalSideArtImg.status !== Image.Ready
                            }

                            Item {
                                anchors.fill: parent
                                anchors.margins: 1.5
                                visible: root.isMediaActive && root.activeArtUrl !== "" && brutalSideArtImg.status === Image.Ready

                                BoundedImage {
                                    id: brutalSideArtImg
                                    anchors.fill: parent
                                    source: root.isMediaActive ? root.activeArtUrl : ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: brutalSideArtImg
                                    source: brutalSideArtImg
                                    maskEnabled: true
                                    maskSource: brutalSideArtMask
                                }

                                Item {
                                    id: brutalSideArtMask
                                    anchors.fill: parent
                                    layer.enabled: true
                                    visible: false

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.max(1, brutalSideThumbPlate.radius - 1.5)
                                        color: "black"
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: brutalSideThumbMouse
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePanel("music")
                        }
                    }

                    // Mini flat progress bar
                    Rectangle {
                        visible: root.isMediaActive
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.brutalThumbSize
                        height: Math.max(3.5, root.s(4))
                        radius: height / 2
                        color: root.brutalTrackBg
                        border.width: 1
                        border.color: root.brutalInk
                        clip: true

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            anchors.margins: 1
                            width: Math.max(0, (parent.width - 2) * root.playProgress)
                            radius: height / 2
                            color: root.moduleAccent

                            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        }
                    }

                    // Stacked tactile controls
                    Column {
                        visible: root.showControls
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: root.brutalBtnGap

                        BrutalMediaBtn {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.brutalBtnSize
                            height: root.brutalBtnSize
                            iconText: "󰒮"
                            iconSize: root.s(root.isCompact ? 6.5 : 7.5)
                            fillColor: root.brutalBtnBg
                            hoverColor: root.brutalHoverYellow
                            fgColor: root.brutalInk
                            onClicked: MprisController.previousForPlayer(targetPlayer)
                        }

                        BrutalMediaBtn {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.brutalBtnSize
                            height: root.brutalBtnSize
                            iconText: (root.isMediaActive && root.isPlaying) ? "󰏤" : "󰐊"
                            iconSize: root.s(root.isCompact ? 8 : 9)
                            fillColor: root.moduleAccent
                            hoverColor: Qt.lighter(root.moduleAccent, 1.08)
                            fgColor: ThemeBackend.onColor(root.moduleAccent)
                            onClicked: if (targetPlayer && targetPlayer.canTogglePlaying) targetPlayer.togglePlaying()
                        }

                        BrutalMediaBtn {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: root.brutalBtnSize
                            height: root.brutalBtnSize
                            iconText: "󰒭"
                            iconSize: root.s(root.isCompact ? 6.5 : 7.5)
                            fillColor: root.brutalBtnBg
                            hoverColor: root.brutalHoverYellow
                            fgColor: root.brutalInk
                            onClicked: MprisController.nextForPlayer(targetPlayer)
                        }
                    }
                }
            }
        }
    }

    Component {
        id: horizontalBody

        Item {
            Item {
                id: mediaLayoutContainer
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: root.sidePadding
                anchors.right: parent.right
                anchors.rightMargin: root.sidePadding
                height: parent.height
                clip: true

                Row {
                    id: innerMediaLayout
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.innerSpacing

                    MouseArea {
                        id: mediaInfoMouse
                        width: infoLayout.implicitWidth
                        height: mediaLayoutContainer.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("music")

                        Row {
                            id: infoLayout
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.s(root.isCompact ? 8 : 10)
                            transformOrigin: Item.Left

                            scale: mediaInfoMouse.containsMouse ? 1.01 : 1.0
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

                            Rectangle {
                                id: mediaThumbBox
                                visible: root.showIcon
                                width: root.s(root.isCompact ? 26 : 28)
                                height: root.s(root.isCompact ? 26 : 28)
                                radius: root.s(root.isCompact ? 9 : 10)
                                color: mediaThumbGlass.active ? "transparent" : (root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface1, 1.1) : ThemeBackend.surface1)
                                clip: !mediaThumbGlass.active && !root.isChristmas
                                anchors.verticalCenter: parent.verticalCenter

                                GlassFill {
                                    id: mediaThumbGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: ThemeBackend.surface1
                                    tintAmount: 0.3
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰎈"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(root.isCompact ? 13 : 14)
                                    color: root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0
                                    visible: !root.hasArt
                                }

                                BoundedImage {
                                    id: mediaArtImg
                                    anchors.fill: parent
                                    source: root.hasArt ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http") ? MprisController.artUrl : "file://" + MprisController.artUrl) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: mediaArtImg
                                    source: mediaArtImg
                                    maskEnabled: true
                                    maskSource: mediaArtMask
                                    visible: root.hasArt && mediaArtImg.status === Image.Ready
                                }

                                Item {
                                    id: mediaArtMask
                                    anchors.fill: parent
                                    layer.enabled: true
                                    visible: false

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: mediaThumbBox.radius
                                        color: "black"
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: ThemeBackend.surface0
                                    opacity: 0.15
                                    visible: root.hasArt && mediaArtImg.status === Image.Ready
                                }

                                Loader {
                                    z: 5
                                    active: root.hatOnThumb
                                    sourceComponent: ChristmasHat {}
                                }
                            }

                            Column {
                                spacing: -2
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.colWidth

                                MarqueeText {
                                    width: parent.width
                                    text: root.isPreview ? I18n.t("guide.bar.media.preview.title", "Song title") : (isMediaActive ? (player ? player.trackTitle : "") : I18n.t("music.nothing_playing"))
                                    color: ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: root.s(root.isCompact ? 11 : 12)
                                    marqueeSpacing: root.s(40)
                                    speed: 30
                                    active: Boolean(root.visible && (!barWindow || barWindow.visible) && (!module || module.moduleActive) && root.isPlaying)
                                }

                                Text {
                                    text: root.infoMode === "author"
                                        ? (root.isPreview ? I18n.t("guide.bar.media.preview.author", "Song author") : (isMediaActive && player ? (player.trackArtist || "") : ""))
                                        : (root.isPreview ? "01:24 / 03:42" : (isMediaActive && player ? (MprisController.formatTime(MprisController.livePosition) + " / " + MprisController.formatTime(player.length)) : ""))
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: root.s(root.isCompact ? 9 : 10)
                                    color: root.isCompact ? ThemeBackend.overlay2 : ThemeBackend.subtext0
                                    width: parent.width
                                    elide: Text.ElideRight
                                    visible: isMediaActive
                                }
                            }
                        }
                    }

                    Row {
                        id: buttonRow
                        visible: root.showControls
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.btnSpacing

                        IconButton {
                            id: prevMediaButton
                            height: root.s(root.isCompact ? 28 : 30)
                            width: root.s(root.isCompact ? 28 : 30)
                            cornerRadius: root.s(root.isCompact ? 9 : 10)
                            buttonIcon: "󰒮"
                            iconFontSize: root.s(root.isCompact ? 7 : 8)
                            accentColor: root.buttonFill
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                            textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: MprisController.previousForPlayer(player)

                            ButtonDecor {
                                bulbColor: Festive.red
                                seed: 3
                            }
                        }

                        IconButton {
                            id: playMediaButton
                            height: root.s(root.isCompact ? 28 : 30)
                            width: root.s(root.isCompact ? 28 : 30)
                            cornerRadius: root.s(root.isCompact ? 9 : 10)
                            buttonIcon: root.isPlaying ? "󰏤" : "󰐊"
                            iconFontSize: root.s(root.isCompact ? 9 : 10)
                            accentColor: root.buttonFill
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                            textColor: isHoveredOrHighlighted ? ThemeBackend.green : (root.isCompact ? Qt.lighter(ThemeBackend.text, 1.1) : ThemeBackend.text)
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: if (player && player.canTogglePlaying) player.togglePlaying()

                            ButtonDecor {
                                bulbColor: Festive.gold
                                seed: 5
                            }

                            Loader {
                                z: 5
                                active: root.hatOnPlay
                                sourceComponent: ChristmasHat {}
                            }
                        }

                        IconButton {
                            id: nextMediaButton
                            height: root.s(root.isCompact ? 28 : 30)
                            width: root.s(root.isCompact ? 28 : 30)
                            cornerRadius: root.s(root.isCompact ? 9 : 10)
                            buttonIcon: "󰒭"
                            iconFontSize: root.s(root.isCompact ? 7 : 8)
                            accentColor: root.buttonFill
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                            textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: MprisController.nextForPlayer(player)

                            ButtonDecor {
                                bulbColor: Festive.green
                                seed: 7
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: verticalBody

        Item {
            MouseArea {
                id: widgetMouse
                anchors.fill: parent
                enabled: !root.isPreview
                hoverEnabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.itemEntered(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }
                onExited: {
                    SideMusicController.itemExited();
                }
                onClicked: {
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.toggle(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }
            }

            Column {
                id: baseCol
                anchors.centerIn: parent
                anchors.verticalCenterOffset: root.hatRoom / 2
                spacing: root.s(root.isCompact ? 4 : 5)

                Rectangle {
                    id: thumbBox
                    visible: root.showIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.s(root.isCompact ? 26 : 28)
                    height: root.s(root.isCompact ? 26 : 28)
                    radius: root.s(root.isCompact ? 7 : 8)
                    color: sideThumbGlass.active ? "transparent" : (root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface1, 1.1) : ThemeBackend.surface1)
                    clip: !sideThumbGlass.active && !root.isChristmas

                    GlassFill {
                        id: sideThumbGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface1
                        tintAmount: 0.3
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰎈"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(root.isCompact ? 12 : 13)
                        color: root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0
                        visible: !isMediaActive || root.activeArtUrl === ""
                    }

                    BoundedImage {
                        id: sideArtImg
                        anchors.fill: parent
                        source: isMediaActive ? root.activeArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: sideArtImg
                        source: sideArtImg
                        maskEnabled: true
                        maskSource: sideArtMask
                        visible: isMediaActive && root.activeArtUrl !== "" && sideArtImg.status === Image.Ready
                    }

                    Item {
                        id: sideArtMask
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false

                        Rectangle {
                            anchors.fill: parent
                            radius: thumbBox.radius
                            color: "black"
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: ThemeBackend.surface0
                        opacity: 0.15
                        visible: isMediaActive && root.activeArtUrl !== "" && sideArtImg.status === Image.Ready
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("music")
                    }

                    Loader {
                        z: 5
                        active: root.hatOnThumb
                        sourceComponent: ChristmasHat {}
                    }
                }

                Column {
                    visible: root.showControls
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.s(root.isCompact ? 3 : 4)

                    IconButton {
                        width: root.s(root.isCompact ? 24 : 26)
                        height: root.s(root.isCompact ? 24 : 26)
                        cornerRadius: root.s(root.isCompact ? 7 : 8)
                        buttonIcon: "󰒮"
                        iconFontSize: root.s(root.isCompact ? 6 : 7)
                        accentColor: root.buttonFill
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: MprisController.previousForPlayer(targetPlayer)

                        ButtonDecor {
                            bulbColor: Festive.red
                            seed: 3
                        }
                    }

                    IconButton {
                        width: root.s(root.isCompact ? 26 : 28)
                        height: root.s(root.isCompact ? 26 : 28)
                        cornerRadius: root.s(root.isCompact ? 7 : 8)
                        buttonIcon: (isMediaActive && isPlaying) ? "󰏤" : "󰐊"
                        iconFontSize: root.s(root.isCompact ? 8 : 9)
                        accentColor: root.buttonFill
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.green : (root.isCompact ? Qt.lighter(ThemeBackend.text, 1.1) : ThemeBackend.text)
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: if (targetPlayer && targetPlayer.canTogglePlaying) targetPlayer.togglePlaying()

                        ButtonDecor {
                            bulbColor: Festive.gold
                            seed: 5
                        }

                        Loader {
                            z: 5
                            active: root.hatOnPlay
                            sourceComponent: ChristmasHat {}
                        }
                    }

                    IconButton {
                        width: root.s(root.isCompact ? 24 : 26)
                        height: root.s(root.isCompact ? 24 : 26)
                        cornerRadius: root.s(root.isCompact ? 7 : 8)
                        buttonIcon: "󰒭"
                        iconFontSize: root.s(root.isCompact ? 6 : 7)
                        accentColor: root.buttonFill
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: MprisController.nextForPlayer(targetPlayer)

                        ButtonDecor {
                            bulbColor: Festive.green
                            seed: 7
                        }
                    }
                }
            }
        }
    }
}