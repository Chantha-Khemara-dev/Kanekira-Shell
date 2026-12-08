import QtQuick
import "../../../end4widgets/services" as End4Services

Item {
    id: root
    anchors.fill: parent
    clip: false

    property bool previewMode: false
    property real surfaceOpacity: 1.0
    property real minWidth: 160
    property real minHeight: 120
    property real maxWidth: 900
    property real maxHeight: 700
    property real minAspect: 0.35
    property real maxAspect: 4.0

    required property string widgetSource

    Item {
        id: dummyWallpaper
        anchors.fill: parent
        visible: false
    }

    Loader {
        id: innerLoader
        anchors.centerIn: parent
        opacity: root.surfaceOpacity

        function loadWidget() {
            if (!root.widgetSource) return;
            setSource(
                Qt.resolvedUrl("../../../end4widgets/widgets/" + root.widgetSource),
                {
                    screenWidth: Math.max(200, Math.round(root.width)),
                    screenHeight: Math.max(150, Math.round(root.height)),
                    scaledScreenWidth: Math.max(200, Math.round(root.width)),
                    scaledScreenHeight: Math.max(150, Math.round(root.height)),
                    wallpaperScale: 1
                }
            );
        }

        Component.onCompleted: loadWidget()
        Connections {
            target: root
            function onWidgetSourceChanged() { innerLoader.loadWidget(); }
        }

        onLoaded: {
            if (!item) return;
            if (item.screenWidth !== undefined) item.screenWidth = Qt.binding(() => Math.max(200, Math.round(root.width)));
            if (item.screenHeight !== undefined) item.screenHeight = Qt.binding(() => Math.max(150, Math.round(root.height)));
            if (item.scaledScreenWidth !== undefined) item.scaledScreenWidth = Qt.binding(() => Math.max(200, Math.round(root.width)));
            if (item.scaledScreenHeight !== undefined) item.scaledScreenHeight = Qt.binding(() => Math.max(150, Math.round(root.height)));
            if (item.wallpaperScale !== undefined) item.wallpaperScale = 1;
            if (item.wallpaperItem !== undefined) item.wallpaperItem = dummyWallpaper;
            if (item.draggable !== undefined) item.draggable = false;
            if (item.showSelectionBorder !== undefined) item.showSelectionBorder = false;
            if (item.pinnedBottom !== undefined) item.pinnedBottom = false;
            if (item.previewMode !== undefined) item.previewMode = Qt.binding(() => root.previewMode);
            // Override AbstractBackgroundWidget x/y bindings so Serpantinum Widget/WidgetProxy positions it
            item.x = Qt.binding(() => Math.round((innerLoader.width - item.width) / 2));
            item.y = Qt.binding(() => Math.round((innerLoader.height - item.height) / 2));
        }

        // Scale down nicely if the host box is smaller than the widget's natural size
        property real fitScale: (item && item.width > 0 && item.height > 0 && root.width > 0 && root.height > 0)
            ? Math.min(1.0, Math.min(root.width / item.width, root.height / item.height))
            : 1.0
        scale: fitScale
        transformOrigin: Item.Center
    }
}
