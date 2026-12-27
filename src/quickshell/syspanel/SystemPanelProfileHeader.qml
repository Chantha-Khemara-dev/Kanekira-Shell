import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/display"

Rectangle {
    id: card
    required property var panel

    readonly property real footerHeight: panel.s(52)
    readonly property real avatarSize: panel.s(50)
    readonly property real avatarOverlap: avatarSize * 0.42

    // Wallpaper cover: drag the image up/down to pan it; drag the bottom
    // handle to resize the cover height. Both positions are persisted.
    readonly property real minBannerHeight: panel.s(56)
    readonly property real maxBannerHeight: Math.max(minBannerHeight, Math.min(panel.s(360), (panel.height > 0 ? panel.height : panel.s(760)) * 0.45))
    readonly property real configuredBannerHeight: {
        let px = panel.s(Number(panel.bannerBaseHeight) || 74);
        return Math.max(minBannerHeight, Math.min(maxBannerHeight, px));
    }
    property bool resizingBanner: false
    property real dragBannerHeight: 0
    readonly property real bannerHeight: resizingBanner
        ? Math.max(minBannerHeight, Math.min(maxBannerHeight, dragBannerHeight))
        : configuredBannerHeight

    readonly property real configuredPanY: {
        let v = Number(panel.bannerBasePan);
        if (isNaN(v)) return 0.5;
        return Math.max(0, Math.min(1, v));
    }
    property bool panningBanner: false
    property real dragPanY: 0.5
    readonly property real effectivePanY: panningBanner ? dragPanY : configuredPanY

    function clampBannerHeight(v) {
        return Math.max(minBannerHeight, Math.min(maxBannerHeight, v));
    }

    function clampPanY(v) {
        return Math.max(0, Math.min(1, v));
    }

    function bannerScaleFactor() {
        let ref = panel.s(100) / 100.0;
        return ref > 0.01 ? ref : 1.0;
    }

    readonly property string displayName: {
        let u = SystemInfo.username || "User";
        return u.charAt(0).toUpperCase() + u.slice(1);
    }

    readonly property string distroTag: {
        let os = (SystemInfo.osName || "cachyos").toLowerCase().replace(/\s+linux$/i, "").replace(/\s+/g, "");
        return os || "linux";
    }

    property int bannerRevision: 0
    readonly property string bannerFilePath: {
        let wp = (typeof Wallpaper !== "undefined" && typeof Wallpaper.getWallpaperPath === "function")
            ? Wallpaper.getWallpaperPath("") : "";
        let lp = wp.toLowerCase();
        let isVideo = lp.endsWith(".mp4") || lp.endsWith(".mkv") || lp.endsWith(".mov") || lp.endsWith(".webm");
        if (!isVideo && wp !== "") return wp;
        return Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
    }

    Connections {
        target: typeof Wallpaper !== "undefined" ? Wallpaper : null
        ignoreUnknownSignals: true
        function onWallpaperChanged() {
            card.bannerRevision++;
        }
    }

    FileView {
        path: Caching.getCacheDir("wallpaper") + "/current_wallpaper.png"
        preload: false
        watchChanges: true
        onFileChanged: {
            card.bannerRevision++;
        }
    }

    Layout.fillWidth: true
    Layout.preferredHeight: bannerHeight + footerHeight
    Layout.minimumHeight: bannerHeight + footerHeight
    Layout.maximumHeight: bannerHeight + footerHeight
    radius: panel.boxRadius
    color: panel.isBrutal ? ThemeBackend.brutalCreamAlt : (headerGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06)))
    border.width: panel.isBrutal ? ThemeBackend.brutalBorderWidth : 0
    border.color: ThemeBackend.brutalInk
    clip: true
    layer.enabled: panel.isBrutal && (panel.visible || panel.introContent > 0.001)
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: ThemeBackend.brutalInk
        shadowOpacity: 1.0
        shadowBlur: 0.0
        shadowVerticalOffset: panel.s(3)
        shadowHorizontalOffset: panel.s(3)
    }
    opacity: panel.introTop
    transform: Translate {
        x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introTop)
    }

    GlassFill {
        id: headerGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.35
    }

    // Banner image area with rounded top corners
    Item {
        id: bannerWrap
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: card.bannerHeight

        Rectangle {
            id: bannerMask
            anchors.fill: parent
            topLeftRadius: card.radius
            topRightRadius: card.radius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            visible: false
            layer.enabled: (panel.visible || panel.introContent > 0.001)
        }

        Item {
            anchors.fill: parent
            layer.enabled: (panel.visible || panel.introContent > 0.001)
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: bannerMask
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.darker(ThemeBackend.blue, 1.8) }
                    GradientStop { position: 1.0; color: Qt.darker(ThemeBackend.mauve, 1.8) }
                }
            }

            Item {
                id: bannerViewport
                anchors.fill: parent
                clip: true

                Image {
                    id: bannerImg
                    readonly property real naturalW: implicitWidth > 0 ? implicitWidth : 1920
                    readonly property real naturalH: implicitHeight > 0 ? implicitHeight : 1080
                    readonly property real coverScale: Math.max(bannerViewport.width / naturalW, bannerViewport.height / naturalH)
                    width: naturalW * coverScale
                    height: naturalH * coverScale
                    x: (bannerViewport.width - width) / 2
                    y: {
                        let overflow = Math.max(0, height - bannerViewport.height);
                        return -overflow * card.effectivePanY;
                    }
                    source: card.bannerFilePath !== "" ? ("file://" + card.bannerFilePath + "?rev=" + card.bannerRevision) : ""
                    fillMode: Image.Stretch
                    asynchronous: true
                    cache: false
                    smooth: true
                    opacity: status === Image.Ready ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 250 } }
                }
            }

            // Soft bottom scrim fade into header footer
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: parent.height * 0.5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Qt.alpha(ThemeBackend.mantle, 0.55) }
                }
            }
        }

        // Resize handle pill at the bottom edge of the wallpaper cover
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: panel.s(5)
            width: panel.s(48) + ((bannerResizeMa.containsMouse || card.resizingBanner) ? panel.s(24) : 0)
            height: panel.s(4) + ((bannerResizeMa.containsMouse || card.resizingBanner) ? panel.s(1) : 0)
            radius: height / 2
            color: (bannerResizeMa.containsMouse || card.resizingBanner)
                ? (panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.blue)
                : Qt.rgba(1, 1, 1, 0.72)
            z: 10
            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            opacity: panel.editMode ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        // Drag the image up/down to pan the wallpaper inside the cover (edit mode only)
        MouseArea {
            id: bannerPanMa
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: bannerResizeMa.top
            enabled: panel.editMode
            hoverEnabled: panel.editMode
            acceptedButtons: Qt.LeftButton
            cursorShape: panel.editMode ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
            z: 6

            property real startY: 0
            property real startPan: 0.5

            onPressed: (mouse) => {
                let p = mapToItem(card, mouse.x, mouse.y);
                startY = p.y;
                startPan = card.effectivePanY;
                card.dragPanY = startPan;
                card.panningBanner = true;
            }
            onPositionChanged: (mouse) => {
                if (!pressed || !card.panningBanner) return;
                let overflow = Math.max(0, bannerImg.height - bannerViewport.height);
                if (overflow < 0.5) return;
                let p = mapToItem(card, mouse.x, mouse.y);
                let dy = p.y - startY;
                // Image y = -overflow * pan; dragging downward (dy > 0)
                // reveals more of the top, i.e. decreases pan.
                card.dragPanY = card.clampPanY(startPan - dy / overflow);
            }
            onReleased: {
                if (!card.panningBanner) return;
                let finalPan = card.clampPanY(card.dragPanY);
                card.panningBanner = false;
                if (Math.abs(finalPan - card.configuredPanY) >= 0.002) {
                    panel.updateSyspanelSetting("bannerPanY", Math.round(finalPan * 1000) / 1000);
                }
            }
            onCanceled: card.panningBanner = false
            onDoubleClicked: panel.updateSyspanelSetting("bannerPanY", 0.5)
            onEnabledChanged: if (!enabled) card.panningBanner = false
        }

        // Drag the bottom strip to resize the cover height (edit mode only)
        MouseArea {
            id: bannerResizeMa
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: panel.s(18)
            enabled: panel.editMode
            hoverEnabled: panel.editMode
            acceptedButtons: Qt.LeftButton
            cursorShape: panel.editMode ? Qt.SizeVerCursor : Qt.ArrowCursor
            z: 7

            property real startY: 0
            property real startHeight: 0

            onPressed: (mouse) => {
                let p = mapToItem(card, mouse.x, mouse.y);
                startY = p.y;
                startHeight = card.bannerHeight;
                card.dragBannerHeight = startHeight;
                card.resizingBanner = true;
            }
            onPositionChanged: (mouse) => {
                if (!pressed || !card.resizingBanner) return;
                let p = mapToItem(card, mouse.x, mouse.y);
                card.dragBannerHeight = card.clampBannerHeight(startHeight + (p.y - startY));
            }
            onReleased: {
                if (!card.resizingBanner) return;
                let finalH = card.clampBannerHeight(card.dragBannerHeight);
                card.resizingBanner = false;
                if (Math.abs(finalH - card.configuredBannerHeight) >= 1) {
                    let base = Math.round(finalH / card.bannerScaleFactor());
                    panel.updateSyspanelSetting("bannerHeight", Math.max(56, Math.min(360, base)));
                }
            }
            onCanceled: card.resizingBanner = false
            onDoubleClicked: panel.updateSyspanelSetting("bannerHeight", 74)
            onEnabledChanged: if (!enabled) card.resizingBanner = false
        }
    }

    // Footer bar below banner
    Item {
        id: footerRow
        anchors.top: bannerWrap.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        ColumnLayout {
            anchors.left: parent.left
            anchors.leftMargin: panel.s(14) + card.avatarSize + panel.s(10)
            anchors.right: actionIcons.left
            anchors.rightMargin: panel.s(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: panel.s(1)

            Text {
                Layout.fillWidth: true
                text: card.displayName
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: panel.s(14)
                color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: panel.s(5)

                Text {
                    text: "󰣇"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: panel.s(11)
                    color: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue
                }

                Text {
                    Layout.fillWidth: true
                    text: (SystemInfo.username || "user") + "@" + card.distroTag
                        + (SystemInfo.uptime !== "" ? (" · Up " + SystemInfo.uptime) : "")
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: panel.s(10)
                    color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                    elide: Text.ElideRight
                }
            }
        }

        // Right-side action icon row (Edit/Wallpaper, Settings, Power, Media/More)
        RowLayout {
            id: actionIcons
            anchors.right: parent.right
            anchors.rightMargin: panel.s(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: panel.s(4)

            IconButton {
                size: panel.s(30)
                cornerRadius: panel.s(15)
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                buttonIcon: "󰏫"
                iconFontSize: panel.s(14)
                accentColor: panel.editMode ? ThemeBackend.blue : ThemeBackend.surface1
                bgOpacity: panel.editMode ? 0.3 : 0.0
                textColor: panel.editMode ? ThemeBackend.blue : (isHoveredOrHighlighted ? ThemeBackend.text : (panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0))
                onClicked: panel.editMode = !panel.editMode
                onRightClicked: panel.switchAppWidget("wallpaper", "")
            }

            IconButton {
                size: panel.s(30)
                cornerRadius: panel.s(15)
                buttonIcon: "󰒓"
                iconFontSize: panel.s(14)
                accentColor: ThemeBackend.surface1
                bgOpacity: 0.0
                textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0
                onClicked: panel.switchAppWidget("settings", "")
            }

            IconButton {
                size: panel.s(30)
                cornerRadius: panel.s(15)
                buttonIcon: "󰐥"
                iconFontSize: panel.s(14)
                accentColor: ThemeBackend.surface1
                bgOpacity: 0.0
                textColor: isHoveredOrHighlighted ? ThemeBackend.red : ThemeBackend.subtext0
                onClicked: {
                    Quickshell.execDetached(["serpantinum", "msg", "close"]);
                    Quickshell.execDetached(["serpantinum", "ipc", "call", "session", "open"]);
                }
            }

            IconButton {
                size: panel.s(30)
                cornerRadius: panel.s(15)
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                buttonIcon: "󰇘"
                iconFontSize: panel.s(14)
                accentColor: panel.showMediaCard ? ThemeBackend.blue : ThemeBackend.surface1
                bgOpacity: panel.showMediaCard ? 0.25 : 0.0
                textColor: panel.showMediaCard ? ThemeBackend.blue : (isHoveredOrHighlighted ? ThemeBackend.text : (panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0))
                onClicked: panel.openDialog("more")
                onRightClicked: panel.showMediaCard = !panel.showMediaCard
            }
        }
    }

    // Overlapping circular Avatar
    Rectangle {
        id: avatarRing
        x: panel.s(12)
        y: card.bannerHeight - card.avatarOverlap
        width: card.avatarSize
        height: card.avatarSize
        radius: width / 2
        color: panel.isBrutal ? "#ffffff" : ThemeBackend.surface0
        border.width: panel.s(2)
        border.color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.blue

        Rectangle {
            id: avatarMask
            anchors.fill: parent
            anchors.margins: panel.s(2)
            radius: width / 2
            visible: false
            layer.enabled: (panel.visible || panel.introContent > 0.001)
        }

        Item {
            anchors.fill: parent
            anchors.margins: panel.s(2)
            layer.enabled: (panel.visible || panel.introContent > 0.001)
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: avatarMask
            }

            Image {
                id: avatarImg
                anchors.fill: parent
                source: SystemInfo.avatarPath !== "" ? ("file://" + SystemInfo.avatarPath) : ""
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                opacity: status === Image.Ready ? 1.0 : 0.0
            }

            Text {
                anchors.centerIn: parent
                text: "󰀄"
                font.family: ThemeBackend.iconFont
                font.pixelSize: panel.s(22)
                color: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue
                visible: avatarImg.status !== Image.Ready
            }
        }
    }
}
