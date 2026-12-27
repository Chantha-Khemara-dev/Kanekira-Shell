import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import "../"
import "../reusables"

// Win11-style subtle-angle Skew Deck view for Serpantinum mode
Item {
    id: root
    required property var pickerRoot
    required property var wallModel
    property int currentIndex: 0

    function s(val) { return pickerRoot ? pickerRoot.s(val) : val; }

    readonly property int totalCount: wallModel ? wallModel.count : 0
    readonly property var currentItemData: (wallModel && currentIndex >= 0 && currentIndex < wallModel.count)
        ? wallModel.get(currentIndex) : null
    readonly property string currentFileName: currentItemData ? String(currentItemData.fileName || "") : ""
    readonly property bool currentIsVideo: currentItemData
        ? (!!currentItemData.isVideo || currentFileName.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null || currentFileName.startsWith("000_"))
        : false
    readonly property string currentPreviewSource: {
        if (!currentItemData) return "";
        return currentIsVideo ? String(currentItemData.posterUrl || "") : String(currentItemData.fileUrl || "");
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
    readonly property bool currentIsFavorite: currentFileName !== "" && pickerRoot
        && !!pickerRoot.favoriteKeys[pickerRoot.getCleanBaseName(currentFileName)]

    readonly property real cardHeight: Math.min(root.height * 0.42, root.s(390))
    readonly property real expandedWidth: Math.round(cardHeight * (16 / 9))
    readonly property real sliceWidth: root.s(76)
    readonly property real cardSpacing: root.s(10)
    readonly property real skewAngle: -0.065

    property bool _snapping: false
    property real _scrollAccum: 0
    readonly property real _scrollThreshold: root.s(45)
    Timer {
        id: scrollThrottle
        interval: 140
        onTriggered: root._scheduleLiveSkew()
    }

    property var _activeVideoOutput: null

    function _stopLiveSkew() {
        liveSkewDebounce.stop();
        liveSkewPlayer.stop();
        liveSkewPlayer.source = "";
    }

    function _scheduleLiveSkew() {
        liveSkewPlayer.stop();
        if (root.visible && pickerRoot && pickerRoot.visible && root.currentIsVideo && root.currentVideoUrl !== "" && !deckView.moving && !scrollThrottle.running) {
            liveSkewDebounce.restart();
        } else {
            liveSkewDebounce.stop();
            liveSkewPlayer.source = "";
        }
    }

    onCurrentVideoUrlChanged: _scheduleLiveSkew()
    onVisibleChanged: {
        if (!visible) _stopLiveSkew();
        else _scheduleLiveSkew();
    }

    Timer {
        id: liveSkewDebounce
        interval: 240
        repeat: false
        onTriggered: {
            if (root.visible && pickerRoot && pickerRoot.visible && root.currentIsVideo && root.currentVideoUrl !== "" && root._activeVideoOutput && !deckView.moving) {
                liveSkewPlayer.videoOutput = root._activeVideoOutput;
                if (liveSkewPlayer.source.toString() !== root.currentVideoUrl) {
                    liveSkewPlayer.source = root.currentVideoUrl;
                }
                liveSkewPlayer.play();
            } else {
                liveSkewPlayer.stop();
                liveSkewPlayer.source = "";
            }
        }
    }

    Connections {
        target: pickerRoot
        function onVisibleChanged() {
            if (!pickerRoot || !pickerRoot.visible) {
                root._stopLiveSkew();
            } else {
                root._scheduleLiveSkew();
            }
        }
    }

    Component.onDestruction: {
        liveSkewPlayer.stop();
        liveSkewPlayer.source = "";
    }

    MediaPlayer {
        id: liveSkewPlayer
        audioOutput: AudioOutput { muted: true }
        loops: MediaPlayer.Infinite
    }

    readonly property bool animationsSuppressed: root._snapping
        || (pickerRoot && (pickerRoot.isModelChanging || pickerRoot.isFilterAnimating))

    function jumpToIndex(idx) {
        if (!wallModel || wallModel.count === 0) return;
        let next = Math.max(0, Math.min(wallModel.count - 1, idx));
        root.currentIndex = next;
        deckView.currentIndex = next;
    }

    function step(delta) {
        if (!wallModel || wallModel.count === 0) return;
        let base = root.currentIndex >= 0 ? root.currentIndex : deckView.currentIndex;
        let next = Math.max(0, Math.min(wallModel.count - 1, base + delta));
        root.currentIndex = next;
        deckView.currentIndex = next;
    }

    function applyCurrent() {
        if (!currentItemData || !pickerRoot || pickerRoot.isApplying) return;
        pickerRoot.applyWallpaper(currentFileName, currentIsVideo);
    }

    Connections {
        target: root.wallModel
        function onCountChanged() {
            if (!root.wallModel || root.wallModel.count === 0) {
                root.currentIndex = 0;
            } else if (root.currentIndex >= root.wallModel.count) {
                root.currentIndex = root.wallModel.count - 1;
            }
            Qt.callLater(deckView.snapToCurrent);
        }
    }

    // Click outside to close; the guard band handles protection
    // (see WallpaperPicker.backdropReleased)
    MouseArea {
        anchors.fill: parent
        z: -1
        onPressed: (mouse) => { if (pickerRoot) pickerRoot.backdropPressed(mouse.x, mouse.y); }
        onClicked: (mouse) => {
            if (pickerRoot) pickerRoot.backdropReleased(mouse.x, mouse.y);
        }
    }

    // Wheel anywhere on screen steps cleanly & locks active card to center
    MouseArea {
        anchors.fill: parent
        z: 90
        acceptedButtons: Qt.NoButton
        onWheel: (wheel) => {
            if (scrollThrottle.running) { wheel.accepted = true; return; }
            let dx = wheel.angleDelta.x;
            let dy = wheel.angleDelta.y;
            let delta = Math.abs(dx) > Math.abs(dy) ? dx : dy;
            root._scrollAccum += delta;
            if (Math.abs(root._scrollAccum) >= root._scrollThreshold) {
                root.step(root._scrollAccum > 0 ? 1 : -1);
                root._scrollAccum = 0;
                scrollThrottle.start();
            }
            wheel.accepted = true;
        }
    }

    // Subtle-angle Skew Deck (vertical position follows the picker UI setting)
    Item {
        id: deckContainer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: pickerRoot
            ? (pickerRoot.barPosition === "bottom"
                ? Math.max(root.s(225), Math.abs(pickerRoot.pickerUiOffsetY) + root.s(50))
                : pickerRoot.pickerUiOffsetY)
            : 0
        Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
        height: root.cardHeight + root.s(20)

        opacity: pickerRoot && pickerRoot.isReady ? 1.0 : 0.0
        transform: Translate {
            y: pickerRoot && pickerRoot.isReady ? 0 : root.s(28)
            Behavior on y { NumberAnimation { duration: 340; easing.type: Easing.OutQuint } }
        }
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

        ListView {
            id: deckView
            anchors.fill: parent
            orientation: ListView.Horizontal
            spacing: root.cardSpacing
            clip: false
            interactive: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.wallModel
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: (width - root.expandedWidth) / 2
            preferredHighlightEnd: (width + root.expandedWidth) / 2
            highlightMoveDuration: root.animationsSuppressed ? 0 : 400
            cacheBuffer: root.s(450)

            onCurrentIndexChanged: {
                if (currentIndex >= 0 && currentIndex !== root.currentIndex)
                    root.currentIndex = currentIndex;
            }
            onMovingChanged: {
                if (moving) root._stopLiveSkew();
                else root._scheduleLiveSkew();
            }

            header: Item { width: Math.max(0, (deckView.width - root.expandedWidth) / 2) }
            footer: Item { width: Math.max(0, (deckView.width - root.expandedWidth) / 2) }

            function snapToCurrent() {
                if (count > 0 && root.currentIndex >= 0 && root.currentIndex < count) {
                    root._snapping = true;
                    deckView.currentIndex = root.currentIndex;
                    deckView.positionViewAtIndex(root.currentIndex, ListView.Center);
                    root._snapping = false;
                }
            }

            Component.onCompleted: Qt.callLater(snapToCurrent)
            onCountChanged: Qt.callLater(snapToCurrent)
            onWidthChanged: Qt.callLater(snapToCurrent)

            delegate: Item {
                id: sliceItem
                readonly property bool isCurrent: ListView.isCurrentItem
                readonly property int dist: Math.abs(index - deckView.currentIndex)
                readonly property string safeName: model.fileName !== undefined ? String(model.fileName) : ""
                readonly property bool isVid: (model.isVideo !== undefined && model.isVideo !== null)
                    ? !!model.isVideo
                    : (safeName.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null || safeName.startsWith("000_"))
                readonly property string imgSrc: String(model.posterUrl || (isVid ? "" : model.fileUrl) || "")
                readonly property bool isFav: pickerRoot && !!pickerRoot.favoriteKeys[pickerRoot.getCleanBaseName(safeName)]

                width: isCurrent ? root.expandedWidth : root.sliceWidth
                height: root.cardHeight
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                z: isCurrent ? 50 : Math.max(1, 20 - dist)

                opacity: dist === 0 ? 1.0 : (dist <= 3 ? 0.92 : (dist === 4 ? 0.65 : (dist === 5 ? 0.35 : 0.12)))
                Behavior on width {
                    enabled: !root.animationsSuppressed
                    NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    enabled: !root.animationsSuppressed
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }

                Item {
                    anchors.fill: parent
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(
                            1, root.skewAngle, 0, 0,
                            0, 1, 0, 0,
                            0, 0, 1, 0,
                            0, 0, 0, 1
                        )
                    }

                    Rectangle {
                        id: sliceFrame
                        anchors.fill: parent
                        color: ThemeBackend.surface0
                        border.width: sliceItem.isCurrent ? root.s(2) : 1
                        border.color: sliceItem.isCurrent ? ThemeBackend.mauve : Qt.alpha("#ffffff", 0.14)
                        clip: true

                        Image {
                            anchors.centerIn: parent
                            width: root.expandedWidth + root.s(40)
                            height: root.cardHeight
                            source: sliceItem.imgSrc
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 640
                            sourceSize.height: 360
                        }

                        // Live video preview inside active Skew card when scrolling stops
                        Loader {
                            id: sliceVideoLoader
                            anchors.centerIn: parent
                            width: root.expandedWidth + root.s(40)
                            height: root.cardHeight
                            active: sliceItem.isCurrent && sliceItem.isVid && root.visible
                            visible: active && liveSkewPlayer.hasVideo && liveSkewPlayer.playbackState === MediaPlayer.PlayingState
                            sourceComponent: VideoOutput {
                                fillMode: VideoOutput.PreserveAspectCrop
                            }
                            onLoaded: {
                                if (sliceItem.isCurrent && item) {
                                    root._activeVideoOutput = item;
                                    root._scheduleLiveSkew();
                                }
                            }
                            onActiveChanged: {
                                if (!active && root._activeVideoOutput === item) {
                                    root._activeVideoOutput = null;
                                }
                            }
                        }

                        // Subtle dark tint on unselected slices
                        Rectangle {
                            anchors.fill: parent
                            color: Qt.alpha("#000000", sliceItem.isCurrent ? 0.0 : (sliceMouse.containsMouse ? 0.12 : 0.28))
                            Behavior on color {
                                enabled: !root.animationsSuppressed
                                ColorAnimation { duration: 180 }
                            }
                        }

                        // Video badge (top-right on active card)
                        Rectangle {
                            visible: sliceItem.isCurrent && sliceItem.isVid
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: root.s(12)
                            height: root.s(26)
                            width: vRow.implicitWidth + root.s(16)
                            radius: height / 2
                            color: Qt.alpha(ThemeBackend.base, 0.78)
                            Row {
                                id: vRow
                                anchors.centerIn: parent
                                spacing: root.s(5)
                                Text {
                                    text: "󰐊"
                                    color: ThemeBackend.mauve
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: (liveSkewPlayer.playbackState === MediaPlayer.PlayingState && liveSkewPlayer.hasVideo) ? "Live" : "Video"
                                    color: ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                        }

                        // Favorite star (top-left on active card)
                        Rectangle {
                            visible: sliceItem.isCurrent
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.margins: root.s(12)
                            width: root.s(30)
                            height: root.s(30)
                            radius: width / 2
                            color: Qt.alpha(ThemeBackend.base, 0.75)
                            Text {
                                anchors.centerIn: parent
                                text: sliceItem.isFav ? "󰓎" : "󰓒"
                                color: sliceItem.isFav ? ThemeBackend.yellow : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(14)
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (pickerRoot) pickerRoot.toggleFavorite(sliceItem.safeName)
                            }
                        }

                        // Check / Apply circle badge (bottom-right on active card, matching Screenshot 2)
                        Rectangle {
                            visible: sliceItem.isCurrent
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: root.s(12)
                            width: root.s(32)
                            height: root.s(32)
                            radius: width / 2
                            color: checkMouse.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.9)
                            Text {
                                anchors.centerIn: parent
                                text: "󰄬"
                                color: ThemeBackend.crust
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(15)
                                font.bold: true
                            }
                            MouseArea {
                                id: checkMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.applyCurrent()
                            }
                        }

                        MouseArea {
                            id: sliceMouse
                            anchors.fill: parent
                            z: -1
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (sliceItem.isCurrent) {
                                    root.applyCurrent();
                                } else {
                                    deckView.currentIndex = index;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
