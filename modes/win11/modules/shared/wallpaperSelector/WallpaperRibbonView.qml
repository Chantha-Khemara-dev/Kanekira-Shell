pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Effects

// Steep-angle slanted Ribbon wallpaper selector (Serpantinum Ribbon style) for Win11 mode.
FocusScope {
    id: root

    required property var folderModel
    required property string currentWallpaperPath
    readonly property bool useDarkMode: Appearance.m3colors.darkmode
    property bool contentReady: false

    signal wallpaperSelected(string filePath)
    signal directorySelected(string dirPath)
    signal closeRequested()
    signal switchToSkewRequested()
    signal switchToGalleryRequested()
    signal switchToGridRequested()
    signal switchToLauncherRequested()

    readonly property int totalCount: folderModel?.count ?? 0
    readonly property string currentFolderPath: String(folderModel?.folder ?? "")

    property var _imageIndexMap: []
    property var _folderItems: []
    property int currentImageIndex: 0
    property bool _initialized: false
    property real itemWidth: Math.min(root.width * 0.28, 440)
    property real itemHeight: Math.min(root.height * 0.42, 410)
    readonly property real skewFactor: -0.32

    readonly property int imageCount: _imageIndexMap.length
    readonly property bool hasImages: imageCount > 0

    function _rebuildIndexMaps(): void {
        const imgMap = []
        const folders = []
        for (let i = 0; i < totalCount; i++) {
            if (folderModel.get(i, "fileIsDir") ?? false)
                folders.push({ name: folderModel.get(i, "fileName") ?? "", path: folderModel.get(i, "filePath") ?? "" })
            else
                imgMap.push(i)
        }
        _imageIndexMap = imgMap
        _folderItems = folders
        if (currentImageIndex >= imgMap.length)
            currentImageIndex = Math.max(0, imgMap.length - 1)
        if (!_initialized && imgMap.length > 0)
            _syncToCurrentWallpaper()
    }

    function _imgFilePath(imgIdx: int): string {
        if (imgIdx < 0 || imgIdx >= _imageIndexMap.length) return ""
        return folderModel.get(_imageIndexMap[imgIdx], "filePath") ?? ""
    }

    function _syncToCurrentWallpaper(): void {
        const cleanCurrent = FileUtils.trimFileProtocol(String(root.currentWallpaperPath ?? ""))
        for (let i = 0; i < _imageIndexMap.length; i++) {
            const fp = FileUtils.trimFileProtocol(String(_imgFilePath(i)))
            if (fp === cleanCurrent) {
                currentImageIndex = i
                ribbonView.currentIndex = i
                ribbonView.positionViewAtIndex(i, ListView.Center)
                _initialized = true
                return
            }
        }
        _initialized = true
    }

    function updateThumbnails(): void {
        Wallpapers.generateThumbnail("x-large")
    }

    function step(delta: int): void {
        if (!hasImages) return
        const next = Math.max(0, Math.min(imageCount - 1, ribbonView.currentIndex + delta))
        ribbonView.currentIndex = next
        root.currentImageIndex = next
    }

    Timer {
        id: wheelThrottle
        interval: 80
    }

    onTotalCountChanged: _rebuildIndexMaps()
    Component.onCompleted: _rebuildIndexMaps()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            root.closeRequested()
            event.accepted = true
        } else if (event.key === Qt.Key_Left) {
            root.step(-1)
            event.accepted = true
        } else if (event.key === Qt.Key_Right) {
            root.step(1)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const p = root._imgFilePath(ribbonView.currentIndex)
            if (p) root.wallpaperSelected(p)
            event.accepted = true
        } else if (event.key === Qt.Key_Slash) {
            chrome.openSearch()
            event.accepted = true
        }
    }

    // Fullscreen live wallpaper backdrop (covers taskbar cleanly just like Skew & Gallery)
    WallpaperPickerBackdrop {
        id: backdrop
        anchors.fill: parent
        z: -1
        path: root.hasImages ? root._imgFilePath(ribbonView.currentIndex) : ""
        opacity: root.contentReady ? 1 : 0
        Behavior on opacity {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeRequested()
    }

    // Wheel anywhere on screen steps cleanly & snaps active card to center
    MouseArea {
        anchors.fill: parent
        z: 90
        acceptedButtons: Qt.NoButton
        onWheel: event => {
            if (wheelThrottle.running) {
                event.accepted = true
                return
            }
            const d = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y
            if (d !== 0) {
                root.step(d > 0 ? -1 : 1)
                wheelThrottle.restart()
            }
            event.accepted = true
        }
    }

    // Steep-angle Serpantinum Ribbon Deck
    ListView {
        id: ribbonView
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -16
        height: root.itemHeight + 80
        orientation: ListView.Horizontal
        spacing: 4
        clip: false
        interactive: true
        snapMode: ListView.SnapToItem
        model: root._imageIndexMap.length
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: (width - root.itemWidth * 1.48) / 2
        preferredHighlightEnd: (width + root.itemWidth * 1.48) / 2
        highlightMoveDuration: 300
        cacheBuffer: root.itemWidth * 3

        onCurrentIndexChanged: {
            if (currentIndex >= 0 && currentIndex !== root.currentImageIndex)
                root.currentImageIndex = currentIndex
        }

        opacity: root.contentReady ? 1 : 0
        scale: root.contentReady ? 1 : 0.94
        Behavior on opacity {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 360; easing.type: Easing.OutQuint }
        }

        header: Item { width: Math.max(0, (ribbonView.width - root.itemWidth * 1.48) / 2) }
        footer: Item { width: Math.max(0, (ribbonView.width - root.itemWidth * 1.48) / 2) }

        delegate: Item {
            id: cardDelegate
            required property int index
            readonly property string filePath: root._imgFilePath(index)
            readonly property bool isVideo: Wallpapers.isVideoFile(filePath)
            readonly property bool isCurrent: ListView.isCurrentItem
            readonly property int dist: Math.abs(index - ribbonView.currentIndex)
            readonly property real sideScale: Math.max(0.58, Math.pow(0.88, Math.max(0, dist - 1)))

            readonly property real targetW: isCurrent ? (root.itemWidth * 1.48) : (root.itemWidth * 0.44 * sideScale)
            readonly property real targetH: isCurrent ? (root.itemHeight + 28) : (root.itemHeight * Math.max(0.62, Math.pow(0.90, Math.max(0, dist - 1))))

            width: targetW + 6
            height: ribbonView.height
            z: isCurrent ? 50 : Math.max(1, 20 - dist)

            Behavior on width {
                enabled: Appearance.animationsEnabled
                NumberAnimation { duration: 260; easing.type: Easing.OutQuint }
            }

            readonly property string videoPosterSource: {
                if (!isVideo) return ""
                const ff = Wallpapers.videoFirstFrames[filePath]
                return ff ? (ff.startsWith("file://") ? ff : "file://" + ff) : ""
            }

            Component.onCompleted: {
                if (isVideo && filePath)
                    Wallpapers.ensureVideoFirstFrame(filePath)
            }
            onFilePathChanged: {
                if (isVideo && filePath)
                    Wallpapers.ensureVideoFirstFrame(filePath)
            }

            Item {
                id: skewedBox
                width: cardDelegate.targetW
                height: cardDelegate.targetH
                anchors.centerIn: parent
                Behavior on width {
                    enabled: Appearance.animationsEnabled
                    NumberAnimation { duration: 320; easing.type: Easing.OutQuint }
                }
                Behavior on height {
                    enabled: Appearance.animationsEnabled
                    NumberAnimation { duration: 320; easing.type: Easing.OutQuint }
                }

                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(
                        1, root.skewFactor, 0, 0,
                        0, 1, 0, 0,
                        0, 0, 1, 0,
                        0, 0, 0, 1
                    )
                }

                Rectangle {
                    id: cardMask
                    anchors.fill: parent
                    radius: cardDelegate.isCurrent ? 16 : 12
                    visible: false
                    layer.enabled: true
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: cardMask
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Appearance.colors.colLayer1
                    }

                    // Static image / GIF thumbnail (matches WallpaperSkewView)
                    ThumbnailImage {
                        visible: cardDelegate.filePath.length > 0 && !cardDelegate.isVideo
                        anchors.centerIn: parent
                        width: (root.itemWidth * 1.48) + ((root.itemHeight + 28) * Math.abs(root.skewFactor)) + 40
                        height: root.itemHeight + 28
                        fillMode: Image.PreserveAspectCrop
                        generateThumbnail: true
                        sourcePath: cardDelegate.filePath
                        thumbnailSizeName: "x-large"
                        cache: true
                        asynchronous: true
                        retainWhileLoading: true
                        smooth: true
                        mipmap: true
                        sourceSize.width: 960
                        sourceSize.height: 540
                    }

                    // Video first-frame poster
                    Image {
                        visible: cardDelegate.isVideo
                        anchors.centerIn: parent
                        width: (root.itemWidth * 1.48) + ((root.itemHeight + 28) * Math.abs(root.skewFactor)) + 40
                        height: root.itemHeight + 28
                        source: cardDelegate.videoPosterSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        smooth: true
                        sourceSize.width: 960
                        sourceSize.height: 540
                    }

                    // Dim side cards slightly
                    Rectangle {
                        anchors.fill: parent
                        color: ColorUtils.applyAlpha(Appearance.colors.colScrim,
                            cardDelegate.isCurrent ? 0 : (cardMouse.containsMouse ? 0.1 : 0.26))
                        Behavior on color { ColorAnimation { duration: 180 } }
                    }
                }

                // Active border ring
                Rectangle {
                    anchors.fill: parent
                    radius: cardMask.radius
                    color: "transparent"
                    border.width: cardDelegate.isCurrent ? 2 : 1
                    border.color: cardDelegate.isCurrent
                        ? Appearance.colors.colPrimary
                        : ColorUtils.applyAlpha(Appearance.colors.colOnSurface, 0.16)
                }

                // Center Play icon on video cards (matching Serpantinum Ribbon)
                Rectangle {
                    visible: cardDelegate.isVideo
                    anchors.centerIn: parent
                    width: cardDelegate.isCurrent ? 48 : 34
                    height: width
                    radius: width / 2
                    color: ColorUtils.applyAlpha(Appearance.colors.colScrim, 0.65)
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "play_arrow"
                        iconSize: cardDelegate.isCurrent ? 28 : 20
                        color: "#ffffff"
                    }
                }

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (cardDelegate.isCurrent) {
                            root.wallpaperSelected(cardDelegate.filePath)
                        } else {
                            ribbonView.currentIndex = cardDelegate.index
                        }
                    }
                }
            }
        }
    }

    // Unified Bottom Chrome (slanted chips with all 5 views)
    WallpaperPickerChrome {
        id: chrome
        anchors { bottom: parent.bottom; bottomMargin: 28; horizontalCenter: parent.horizontalCenter }
        width: Math.min(root.width - 64, 1260)
        slanted: true
        currentView: "ribbon"
        folderPath: root.currentFolderPath
        folderItems: root._folderItems
        onFolderRequested: path => Wallpapers.setDirectory(path)
        onFocusReturned: root.forceActiveFocus()
        onViewRequested: view => {
            if (view === "skew") root.switchToSkewRequested()
            else if (view === "gallery") root.switchToGalleryRequested()
            else if (view === "grid") root.switchToGridRequested()
            else if (view === "launcher") root.switchToLauncherRequested()
        }

        opacity: root.contentReady ? 1 : 0
        Behavior on opacity {
            enabled: Appearance.animationsEnabled
            NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
        }
    }
}
