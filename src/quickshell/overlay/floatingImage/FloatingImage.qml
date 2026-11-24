pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import "../../"
import "../../reusables"
import "../"

StyledOverlayWidget {
    id: root
    resizable: root.known
    hudPlate: false
    aspectRatio: root.known ? root.imageWidth / root.imageHeight : 0
    minimumWidth: root.known ? Math.round(Math.max(200 * root.d, 96 * root.d * root.aspectRatio)) : frame.implicitWidth
    minimumHeight: root.known ? 0 : frame.implicitHeight

    readonly property string imageSource: String(Config.getSetting("overlay.floatingImage.imageSource", "")).trim()
    property int imageWidth: 0
    property int imageHeight: 0
    property string _requestedPath: ""
    property bool imageFailed: false

    readonly property bool known: root.imageWidth > 0 && root.imageHeight > 0
    readonly property bool hasImage: root.known && picture.status === Image.Ready
    readonly property bool loading: root.imageSource.length > 0 && !root.imageFailed && !root.hasImage
    readonly property string clipboardLink: {
        const text = String(Quickshell.clipboardText ?? "").trim();
        return /^https?:\/\/\S+$/.test(text) ? text : "";
    }

    readonly property real openingW: root.canvasW > 0
        ? Math.min(root.imageWidth, 0.36 * root.canvasW, 0.5 * root.canvasH * root.aspectRatio)
        : root.imageWidth

    fact: root.hasImage ? Math.round(root.contentW / root.imageWidth * 100) + "%" : ""
    titlebarActionSymbol: root.hasImage || root.imageFailed ? "image_search" : ""
    titlebarActionTooltip: "Change image"
    onTitlebarActionClicked: imagePicker.open()

    function use(source: string): void {
        Config.setSetting("overlay.floatingImage.imageSource", source);
    }

    function forgetSize(): void {
        OverlayContext.updateEntryProps(root.identifier, { width: 0, height: 0 });
    }

    function isValidImageName(path: string): bool {
        return /\.(png|jpe?g|webp|tiff?|gif|svg|bmp|avif)$/i.test(path);
    }

    function refreshImage(): void {
        fetchProc.running = false;
        probeSizeImg.source = "";
        picture.source = "";
        root.imageWidth = 0;
        root.imageHeight = 0;
        root._requestedPath = "";
        root.imageFailed = false;
        if (root.imageSource.length === 0) return;

        if (/^https?:\/\//i.test(root.imageSource)) {
            const cacheDir = Caching.getCacheDir("overlay_images");
            const localPath = cacheDir + "/" + Qt.md5(root.imageSource);
            root._requestedPath = "file://" + localPath;
            fetchProc.command = ["curl", "-fsSL", "--max-time", "15", "-o", localPath, root.imageSource];
            fetchProc.running = true;
        } else {
            const clean = root.imageSource.startsWith("file://") ? root.imageSource : ("file://" + root.imageSource);
            root._requestedPath = clean;
            probeSizeImg.source = clean;
        }
    }

    onImageSourceChanged: {
        root.forgetSize();
        root.refreshImage();
    }
    Component.onCompleted: refreshImage()

    Process {
        id: fetchProc
        onExited: code => {
            if (code === 0) {
                probeSizeImg.source = root._requestedPath;
            } else {
                root.imageFailed = true;
            }
        }
    }

    Image {
        id: probeSizeImg
        visible: false
        asynchronous: true
        onStatusChanged: {
            if (status === Image.Ready && implicitWidth > 0 && implicitHeight > 0) {
                root.imageWidth = implicitWidth;
                root.imageHeight = implicitHeight;
                root.imageFailed = false;
                picture.source = probeSizeImg.source;
            } else if (status === Image.Error) {
                root.imageWidth = 0;
                root.imageHeight = 0;
                root.imageFailed = true;
                picture.source = "";
            }
        }
    }

    contentItem: Item {
        id: frame
        anchors.fill: parent
        implicitWidth: root.known ? root.openingW : Math.round(300 * root.d)
        implicitHeight: root.known ? root.openingW / root.aspectRatio : Math.round(180 * root.d)

        WheelHandler {
            enabled: root.hasImage && !root.resizing
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                root.scaleBy(Math.pow(1.1, event.angleDelta.y / 120));
                wheelRest.restart();
            }
        }
        Timer { id: wheelRest; interval: 300 }

        DropArea {
            id: drop
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: drag => {
                const url = drag.urls?.[0] ? String(drag.urls[0]) : "";
                if (url.length === 0) return;
                const path = url.startsWith("file://") ? url.slice(7) : url;
                if (!url.startsWith("file://") || root.isValidImageName(path)) root.use(path);
            }
        }

        Item {
            id: rounded
            anchors.fill: parent
            visible: root.hasImage
            layer.enabled: root.hasImage
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: rounded.width
                    height: rounded.height
                    radius: root.contentRadius
                }
            }
            AnimatedImage {
                id: picture
                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                playing: root.visible && status === Image.Ready
                asynchronous: true
                source: ""
                onStatusChanged: {
                    if (status === Image.Error) {
                        root.imageFailed = true;
                        root.imageWidth = 0;
                        root.imageHeight = 0;
                    }
                }
            }
        }

        Binding {
            target: picture
            property: "sourceSize"
            when: root.known && !root.resizing && !wheelRest.running
            value: Qt.size(root.contentW, root.contentH)
            restoreMode: Binding.RestoreNone
        }

        Rectangle {
            anchors.fill: parent
            visible: !root.hasImage
            radius: root.contentRadius
            color: drop.containsDrag ? OverlayLook.colToggle : OverlayLook.colRecessed
            border.width: drop.containsDrag ? 2 : 0
            border.color: OverlayLook.colPrimary
            Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width - Math.round(32 * root.d)
                spacing: Math.round(6 * root.d)

                MaterialIcon {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.loading ? "progress_activity" : root.imageFailed ? "broken_image" : "add_photo_alternate"
                    iconSize: Math.round(30 * root.d)
                    color: drop.containsDrag ? OverlayLook.colOnToggle : root.imageFailed ? OverlayLook.colError : OverlayLook.colFaint
                    RotationAnimation on rotation {
                        running: root.loading && root.visible
                        loops: Animation.Infinite
                        from: 0
                        to: 360
                        duration: 1000
                    }
                }
                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: root.loading ? "Loading..."
                        : root.imageFailed ? "Couldn't load the image"
                        : "Drop an image here"
                    color: OverlayLook.colOnLayer1
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeBody
                    font.weight: Font.DemiBold
                }
                Text {
                    Layout.fillWidth: true
                    visible: root.imageFailed
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    text: root.imageSource
                    color: OverlayLook.colSubtext
                    font.family: OverlayLook.fontMain
                    font.pixelSize: OverlayLook.typeFootnote
                }
                Row {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Math.round(4 * root.d)
                    visible: !root.loading
                    spacing: Math.round(6 * root.d)
                    OverlayButton {
                        filled: true
                        glyph: "folder_open"
                        label: "Choose file"
                        onClicked: imagePicker.open()
                    }
                    OverlayButton {
                        visible: root.clipboardLink.length > 0 && root.clipboardLink !== root.imageSource
                        filled: true
                        glyph: "content_paste"
                        label: "Paste link"
                        tip: root.clipboardLink
                        onClicked: root.use(root.clipboardLink)
                    }
                }
            }
        }
    }

    FilePicker {
        id: imagePicker
        rootObj: QsWindow.window
        titleText: "Choose source image"
        nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp", "*.tif", "*.tiff", "*.gif", "*.svg"]
        lastVisitedFolder: (Quickshell.env("XDG_PICTURES_DIR") || ((Quickshell.env("HOME") || "") + "/Pictures"))
        onFileSelected: (filePath, fileName) => {
            if (filePath) root.use(filePath);
        }
    }
}
