import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import "../"
import "../reusables"

Item {
    id: root
    required property var pickerRoot
    required property var wallModel
    property int currentIndex: 0

    function s(val) { return pickerRoot ? pickerRoot.s(val) : val; }

    readonly property int focusIndex: {
        let max = wallModel ? wallModel.count - 1 : 0;
        return Math.max(0, Math.min(currentIndex, max));
    }

    readonly property var currentItemData: (wallModel && focusIndex >= 0 && focusIndex < wallModel.count)
        ? wallModel.get(focusIndex) : null
    readonly property string currentFileName: currentItemData ? String(currentItemData.fileName || "") : ""
    readonly property bool currentIsVideo: currentItemData
        ? (!!currentItemData.isVideo || currentFileName.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null || currentFileName.startsWith("000_"))
        : false
    readonly property string currentPreviewSource: {
        if (!currentItemData) return "";
        if (currentIsVideo) return String(currentItemData.posterUrl || "");
        return String(currentItemData.fileUrl || "");
    }
    readonly property bool currentIsFavorite: currentFileName !== "" && pickerRoot
        && !!pickerRoot.favoriteKeys[pickerRoot.getCleanBaseName(currentFileName)]

    readonly property real thumbWidth: root.s(224)
    readonly property real thumbStep: thumbWidth + root.s(14)
    property bool _snapping: false
    property real _scrollAccum: 0
    readonly property real _scrollThreshold: root.s(45)
    Timer { id: scrollThrottle; interval: 140 }

    function handleWheel(wheel) {
        if (scrollThrottle.running) { wheel.accepted = true; return; }
        let dx = wheel.angleDelta.x;
        let dy = wheel.angleDelta.y;
        let delta = Math.abs(dx) > Math.abs(dy) ? dx : dy;
        root._scrollAccum += delta;
        if (Math.abs(root._scrollAccum) >= root._scrollThreshold) {
            root.step(root._scrollAccum > 0 ? -1 : 1);
            root._scrollAccum = 0;
            scrollThrottle.start();
        }
        wheel.accepted = true;
    }

    function step(delta) {
        if (!wallModel || wallModel.count === 0) return;
        let next = Math.max(0, Math.min(wallModel.count - 1, focusIndex + delta));
        root.currentIndex = next;
        stripView.currentIndex = next;
    }

    function applyCurrent() {
        if (!currentItemData || !pickerRoot || pickerRoot.isApplying) return;
        pickerRoot.applyWallpaper(currentFileName, currentIsVideo);
    }

    onCurrentIndexChanged: {
        if (currentIndex >= 0 && wallModel && currentIndex < wallModel.count) {
            if (stripView.currentIndex !== currentIndex)
                stripView.currentIndex = currentIndex;
        }
    }

    Connections {
        target: root.wallModel
        function onCountChanged() {
            if (!root.wallModel || root.wallModel.count === 0) {
                root.currentIndex = 0;
            } else if (root.currentIndex >= root.wallModel.count) {
                root.currentIndex = root.wallModel.count - 1;
            }
            Qt.callLater(stripView.snapToCurrent);
        }
    }

    readonly property string currentVideoUrl: {
        if (!currentItemData || !currentIsVideo) return "";
        let fu = String(currentItemData.fileUrl || "");
        if (fu !== "") return fu;
        if (pickerRoot && pickerRoot.srcDir) {
            return "file://" + pickerRoot.srcDir + "/" + pickerRoot.getOriginalFileName(currentFileName);
        }
        return "";
    }

    onCurrentVideoUrlChanged: liveHeroDebounce.restart()

    Timer {
        id: liveHeroDebounce
        interval: 80
        onTriggered: {
            if (root.currentIsVideo && root.currentVideoUrl !== "" && pickerRoot && pickerRoot.visible) {
                if (liveHeroPlayer.source.toString() !== root.currentVideoUrl) {
                    liveHeroPlayer.source = root.currentVideoUrl;
                }
                liveHeroPlayer.play();
            } else {
                liveHeroPlayer.stop();
                liveHeroPlayer.source = "";
            }
        }
    }

    Connections {
        target: pickerRoot
        function onVisibleChanged() {
            if (!pickerRoot || !pickerRoot.visible) {
                liveHeroDebounce.stop();
                liveHeroPlayer.stop();
                liveHeroPlayer.source = "";
            } else if (root.currentIsVideo) {
                liveHeroDebounce.restart();
            }
        }
    }

    Component.onDestruction: {
        liveHeroPlayer.stop();
        liveHeroPlayer.source = "";
    }

    MediaPlayer {
        id: liveHeroPlayer
        audioOutput: AudioOutput { muted: true }
        loops: MediaPlayer.Infinite
        videoOutput: liveHeroOutput
    }

    // Background wheel browses; a click above the full-width guard band
    // closes the picker (see WallpaperPicker.backdropReleased).
    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton
        onWheel: (wheel) => root.handleWheel(wheel)
        onPressed: (mouse) => { if (pickerRoot) pickerRoot.backdropPressed(mouse.x, mouse.y); }
        onClicked: (mouse) => {
            if (pickerRoot) pickerRoot.backdropReleased(mouse.x, mouse.y);
        }
    }

    // Main Gallery Layout
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: (pickerRoot && pickerRoot.barPosition === "bottom") ? root.s(42) : root.s(118)
        anchors.bottomMargin: (pickerRoot && pickerRoot.barPosition === "bottom") ? root.s(92) : root.s(36)
        Behavior on anchors.topMargin { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        spacing: root.s(24)

        // Hero Preview Card
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
                id: heroFrame
                readonly property real maxW: Math.min(parent.width * 0.70, root.s(1020))
                readonly property real maxH: Math.min(parent.height - root.s(48), root.s(540))
                width: Math.min(maxW, maxH * (16 / 9))
                height: Math.min(maxH, width * (9 / 16))
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -root.s(16)
                radius: Math.max(root.s(18), ThemeBackend.borderRadius)
                color: Qt.alpha(ThemeBackend.surface0, 0.85)
                border.width: root.s(2)
                border.color: Qt.alpha(ThemeBackend.mauve, 0.85)

                scale: pickerRoot && pickerRoot.isReady ? 1.0 : 0.94
                opacity: pickerRoot && pickerRoot.isReady ? 1.0 : 0.0
                Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                Rectangle {
                    id: heroMask
                    anchors.fill: parent
                    anchors.margins: root.s(2)
                    radius: Math.max(0, heroFrame.radius - root.s(2))
                    visible: false
                    layer.enabled: true
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: root.s(2)
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: heroMask
                    }

                    Image {
                        id: heroImage
                        anchors.fill: parent
                        source: root.currentPreviewSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        smooth: true
                        sourceSize.width: width > 0 ? Math.min(1280, Math.ceil(width)) : 960
                        sourceSize.height: height > 0 ? Math.min(720, Math.ceil(height)) : 540
                        opacity: status === Image.Ready ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }

                    VideoOutput {
                        id: liveHeroOutput
                        anchors.fill: parent
                        fillMode: VideoOutput.PreserveAspectCrop
                        visible: root.currentIsVideo && liveHeroPlayer.hasVideo
                    }

                    // Click hero to apply
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.applyCurrent()
                    }
                }

                // Top-left Favorite button
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.margins: root.s(14)
                    width: root.s(36)
                    height: root.s(36)
                    radius: width / 2
                    color: Qt.alpha(ThemeBackend.base, 0.72)
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.text, 0.14)

                    Text {
                        anchors.centerIn: parent
                        text: root.currentIsFavorite ? "󰓎" : "󰓒"
                        color: root.currentIsFavorite ? ThemeBackend.yellow : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(17)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (pickerRoot && root.currentFileName !== "")
                                pickerRoot.toggleFavorite(root.currentFileName);
                        }
                    }
                }

                // Top-right Video badge
                Rectangle {
                    visible: root.currentIsVideo
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: root.s(14)
                    height: root.s(30)
                    width: videoBadgeRow.implicitWidth + root.s(20)
                    radius: height / 2
                    color: Qt.alpha(ThemeBackend.base, 0.76)
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.text, 0.16)

                    Row {
                        id: videoBadgeRow
                        anchors.centerIn: parent
                        spacing: root.s(6)
                        Text {
                            text: "󰐊"
                            color: ThemeBackend.mauve
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(13)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Video"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

            }

            // Filename, count & Apply button below heroFrame (no background)
            Item {
                id: heroMetaRow
                anchors.top: heroFrame.bottom
                anchors.topMargin: root.s(12)
                anchors.left: heroFrame.left
                anchors.right: heroFrame.right
                height: root.s(36)

                opacity: pickerRoot && pickerRoot.isReady ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.s(10)

                    Text {
                        text: pickerRoot ? pickerRoot.getCleanName(root.currentFileName) : root.currentFileName
                        color: "#ffffff"
                        style: Text.Outline
                        styleColor: Qt.alpha("#000000", 0.65)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(14)
                        font.bold: true
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, heroFrame.width * 0.65)
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        text: root.wallModel && root.wallModel.count > 0
                            ? ((root.focusIndex + 1) + " / " + root.wallModel.count) : "0 / 0"
                        color: Qt.alpha("#ffffff", 0.85)
                        style: Text.Outline
                        styleColor: Qt.alpha("#000000", 0.65)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: root.s(34)
                    width: applyPillRow.implicitWidth + root.s(22)
                    radius: height / 2
                    color: applyMouse.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.88)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Row {
                        id: applyPillRow
                        anchors.centerIn: parent
                        spacing: root.s(6)
                        Text {
                            text: "󰄬"
                            color: ThemeBackend.crust
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(14)
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: "Apply"
                            color: ThemeBackend.crust
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            font.bold: true
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: applyMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.applyCurrent()
                    }
                }
            }
        }

        // Bottom Thumbnail Strip
        Item {
            id: thumbStrip
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(148)

            ListView {
                id: stripView
                anchors.fill: parent
                orientation: ListView.Horizontal
                spacing: root.s(14)
                clip: false
                interactive: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.wallModel
                highlightRangeMode: ListView.StrictlyEnforceRange
                preferredHighlightBegin: (width - root.thumbWidth) / 2
                preferredHighlightEnd: (width + root.thumbWidth) / 2
                highlightMoveDuration: root._snapping ? 0 : 400
                cacheBuffer: root.s(600)

                onCurrentIndexChanged: {
                    if (currentIndex >= 0 && currentIndex !== root.currentIndex)
                        root.currentIndex = currentIndex;
                }

                header: Item { width: Math.max(0, (stripView.width - root.thumbWidth) / 2) }
                footer: Item { width: Math.max(0, (stripView.width - root.thumbWidth) / 2) }

                function snapToCurrent() {
                    if (count > 0 && root.currentIndex >= 0 && root.currentIndex < count) {
                        root._snapping = true;
                        stripView.currentIndex = root.currentIndex;
                        stripView.positionViewAtIndex(root.currentIndex, ListView.Center);
                        root._snapping = false;
                    }
                }

                Component.onCompleted: Qt.callLater(snapToCurrent)
                onCountChanged: Qt.callLater(snapToCurrent)
                onWidthChanged: Qt.callLater(snapToCurrent)

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: (wheel) => root.handleWheel(wheel)
                }

                delegate: Item {
                    id: thumbDelegate
                    width: root.thumbWidth
                    height: root.s(128)
                    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

                    readonly property string safeName: model.fileName !== undefined ? String(model.fileName) : ""
                    readonly property bool isVid: (model.isVideo !== undefined && model.isVideo !== null)
                        ? !!model.isVideo
                        : (safeName.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null || safeName.startsWith("000_"))
                    readonly property string thumbSrc: String(model.posterUrl || (isVid ? "" : model.fileUrl) || "")
                    readonly property bool isSelected: ListView.isCurrentItem
                    readonly property int dist: Math.abs(index - stripView.currentIndex)

                    scale: isSelected ? 1.08 : (thumbMouse.containsMouse ? 1.02 : Math.max(0.76, Math.pow(0.94, dist)))
                    opacity: isSelected ? 1.0 : (thumbMouse.containsMouse ? 0.95 : (dist <= 2 ? 0.88 : (dist === 3 ? 0.65 : (dist === 4 ? 0.38 : 0.14))))
                    Behavior on scale {
                        enabled: !root._snapping
                        NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
                    }
                    Behavior on opacity {
                        enabled: !root._snapping
                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                    }

                    Rectangle {
                        id: thumbCard
                        anchors.fill: parent
                        radius: Math.max(root.s(12), ThemeBackend.borderRadius * 0.85)
                        color: ThemeBackend.surface0
                        border.width: thumbDelegate.isSelected ? root.s(2.5) : 1
                        border.color: thumbDelegate.isSelected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.14)

                        Rectangle {
                            id: thumbMask
                            anchors.fill: parent
                            anchors.margins: thumbCard.border.width
                            radius: Math.max(0, thumbCard.radius - thumbCard.border.width)
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            anchors.fill: parent
                            anchors.margins: thumbCard.border.width
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: thumbMask
                            }

                            Image {
                                anchors.fill: parent
                                source: thumbDelegate.thumbSrc
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 180
                            }
                        }

                        // Small video icon
                        Rectangle {
                            visible: thumbDelegate.isVid
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: root.s(7)
                            width: root.s(22)
                            height: root.s(22)
                            radius: width / 2
                            color: Qt.alpha(ThemeBackend.base, 0.78)
                            Text {
                                anchors.centerIn: parent
                                text: "󰐊"
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                            }
                        }

                        MouseArea {
                            id: thumbMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (thumbDelegate.isSelected) {
                                    root.applyCurrent();
                                } else {
                                    root.currentIndex = index;
                                    stripView.currentIndex = index;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
