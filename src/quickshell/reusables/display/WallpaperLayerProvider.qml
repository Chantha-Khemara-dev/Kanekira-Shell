import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: provider

    property var hostScreen: null
    property bool active: true
    // When false on a live video wallpaper, keep the last frame warm in GPU
    // memory without decoding 10 video frames/sec while all popups are closed.
    property bool followLiveUpdates: true

    readonly property bool isWallpaperLayerProvider: true
    readonly property bool liquid: ThemeBackend.liquidGlass
    readonly property bool effCrystal: ThemeBackend.liquidGlassStyle === "crystal" || ThemeBackend.liquidGlassStyle === "prism"
    readonly property string screenName: hostScreen && hostScreen.name ? hostScreen.name : ""
    readonly property var engine: screenName !== "" ? (Wallpaper.engines[screenName] || null) : null
    readonly property bool transitioning: engine ? (engine.transitionProgress > 0.0 && engine.transitionProgress < 1.0) : false
    readonly property bool needsOldLayer: engine !== null && (transitioning || engine.isPreloading || engine.transitionProgress < 1.0)
    readonly property int incomingSlot: engine ? engine.activeLayer : 0
    readonly property bool liveVideo: engine ? (incomingSlot === 0 ? engine.liveVideoPlayingA === true : engine.liveVideoPlayingB === true) : false
    readonly property real screenWidth: hostScreen ? hostScreen.width : 1
    readonly property real screenHeight: hostScreen ? hostScreen.height : 1
    readonly property real texDiv: liveVideo ? 4 : (effCrystal ? 1 : (liquid ? 2 : 4))
    readonly property size textureSize: Qt.size(Math.max(1, Math.round(screenWidth / texDiv)), Math.max(1, Math.round(screenHeight / texDiv)))

    readonly property bool live: active && hostScreen !== null && ThemeBackend.liquidGlass

    property int revision: 0
    readonly property string snapshotDir: Caching.getCacheDir("wallpaper")
    readonly property string snapshotPath: snapshotDir + (screenName !== "" ? "/current_wallpaper_" + screenName + ".png" : "/current_wallpaper.png")
    readonly property string snapshotUrl: "file://" + snapshotPath + "?rev=" + revision

    signal textureReady()

    function layerSource(slot) {
        if (!provider.live) return "";
        if (!provider.engine) return slot === 0 ? provider.snapshotUrl : "";
        const e = provider.engine;
        if (slot === 0) {
            if (e.isVideoA) {
                const liveUrl = e.liveFrameUrlA ? String(e.liveFrameUrlA) : "";
                if (liveUrl !== "") return liveUrl;
                if (e.layerFrameUrlA && String(e.layerFrameUrlA) !== "") return String(e.layerFrameUrlA);
                if (e.snapReadyA) return "file://" + e.layerSnapshotPathA + "?rev=" + e.snapRevA;
                if (e.posterPathA && e.posterPathA !== "") return "file://" + e.posterPathA + "?rev=" + e.posterRevA;
                return provider.snapshotUrl;
            }
            return e.pathA !== "" ? "file://" + e.pathA : "";
        }
        if (e.isVideoB) {
            const liveUrl = e.liveFrameUrlB ? String(e.liveFrameUrlB) : "";
            if (liveUrl !== "") return liveUrl;
            if (e.layerFrameUrlB && String(e.layerFrameUrlB) !== "") return String(e.layerFrameUrlB);
            if (e.snapReadyB) return "file://" + e.layerSnapshotPathB + "?rev=" + e.snapRevB;
            if (e.posterPathB && e.posterPathB !== "") return "file://" + e.posterPathB + "?rev=" + e.posterRevB;
            return provider.snapshotUrl;
        }
        return e.pathB !== "" ? "file://" + e.pathB : "";
    }

    FileView {
        path: (provider.live && !provider.engine) ? provider.snapshotPath : ""
        preload: false
        watchChanges: true
        onFileChanged: provider.revision++
    }

    readonly property string rawNewSource: layerSource(incomingSlot)
    readonly property string newSource: (!liveVideo || followLiveUpdates) ? rawNewSource : _frozenNewSource
    property string _frozenNewSource: ""
    onRawNewSourceChanged: {
        if (!liveVideo || followLiveUpdates || _frozenNewSource === "" || (_frozenNewSource.startsWith("itemgrabber:") && !rawNewSource.startsWith("itemgrabber:"))) {
            _frozenNewSource = rawNewSource;
        }
    }
    onFollowLiveUpdatesChanged: {
        if (followLiveUpdates) {
            _frozenNewSource = rawNewSource;
            if (layerLoader.item) layerLoader.item.snapLiveNow();
        }
    }
    readonly property string oldSource: needsOldLayer ? layerSource(incomingSlot === 0 ? 1 : 0) : ""

    readonly property Item oldLayer: layerLoader.item ? layerLoader.item.oldLayer : null
    readonly property Item newLayer: layerLoader.item ? layerLoader.item.newLayer : null
    readonly property bool ready: !live || (layerLoader.item !== null && layerLoader.item.newReady)

    visible: false
    width: 0
    height: 0

    Loader {
        id: layerLoader
        active: provider.live
        onLoaded: provider.textureReady()
        sourceComponent: Component {
            Item {
                property alias oldLayer: oldLayerItem
                property alias newLayer: newLayerItem
                readonly property bool newReady: newLayerItem.ready

                function snapLiveNow() {
                    if (provider.newSource !== "" && provider.newSource !== newLayerItem.shownSource) {
                        newLayerItem.shownSource = provider.newSource;
                    }
                }

                Item {
                    id: oldLayerItem
                    width: provider.screenWidth
                    height: provider.screenHeight
                    visible: false
                    layer.enabled: provider.needsOldLayer
                    layer.textureSize: provider.textureSize
                    layer.smooth: true

                    property string shownSource: provider.needsOldLayer ? provider.oldSource : ""
                    property string _pendingSource: ""
                    readonly property string wantedSource: provider.needsOldLayer ? provider.oldSource : ""
                    onWantedSourceChanged: {
                        if (wantedSource === "") {
                            shownSource = "";
                            _pendingSource = "";
                        } else if (shownSource === "") {
                            shownSource = wantedSource;
                            _pendingSource = "";
                        } else if (wantedSource !== shownSource) {
                            _pendingSource = wantedSource;
                        }
                    }

                    Image {
                        anchors.fill: parent
                        source: provider.needsOldLayer ? oldLayerItem.shownSource : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: false
                        cache: !provider.liveVideo
                        smooth: true
                        sourceSize: String(source).startsWith("itemgrabber:") ? Qt.size(0, 0) : provider.textureSize
                        onStatusChanged: {
                            if (status === Image.Error && oldLayerItem.wantedSource !== "" && oldLayerItem.wantedSource !== oldLayerItem.shownSource) {
                                oldLayerItem.shownSource = oldLayerItem.wantedSource;
                            }
                            provider.textureReady();
                        }
                    }
                    Image {
                        anchors.fill: parent
                        visible: false
                        source: oldLayerItem._pendingSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: !provider.liveVideo
                        smooth: true
                        sourceSize: String(source).startsWith("itemgrabber:") ? Qt.size(0, 0) : provider.textureSize
                        function promoteIfReady() {
                            if (status === Image.Ready && oldLayerItem._pendingSource !== "") {
                                const readySrc = oldLayerItem._pendingSource;
                                oldLayerItem.shownSource = readySrc;
                                oldLayerItem._pendingSource = "";
                            }
                        }
                        onStatusChanged: {
                            if (status === Image.Ready) Qt.callLater(promoteIfReady);
                            provider.textureReady();
                        }
                        Component.onCompleted: if (status === Image.Ready) Qt.callLater(promoteIfReady)
                    }
                }

                Item {
                    id: newLayerItem
                    width: provider.screenWidth
                    height: provider.screenHeight
                    visible: false
                    layer.enabled: true
                    layer.textureSize: provider.textureSize
                    layer.smooth: true

                    property string shownSource: provider.newSource
                    property string _pendingSource: ""
                    readonly property string wantedSource: provider.newSource
                    readonly property bool ready: newMainImg.status === Image.Ready && shownSource !== ""
                    onWantedSourceChanged: {
                        if (wantedSource === "") {
                            _pendingSource = "";
                        } else if (shownSource === "" || newMainImg.status === Image.Error) {
                            shownSource = wantedSource;
                            _pendingSource = "";
                        } else if (wantedSource !== shownSource) {
                            _pendingSource = wantedSource;
                        }
                    }

                    Image {
                        id: newMainImg
                        anchors.fill: parent
                        source: newLayerItem.shownSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: false
                        cache: !provider.liveVideo
                        smooth: true
                        sourceSize: String(source).startsWith("itemgrabber:") ? Qt.size(0, 0) : provider.textureSize
                        onStatusChanged: {
                            if (status === Image.Error && newLayerItem.wantedSource !== "" && newLayerItem.wantedSource !== newLayerItem.shownSource) {
                                newLayerItem.shownSource = newLayerItem.wantedSource;
                            }
                            provider.textureReady();
                        }
                    }
                    Image {
                        anchors.fill: parent
                        visible: false
                        source: newLayerItem._pendingSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: !provider.liveVideo
                        smooth: true
                        sourceSize: String(source).startsWith("itemgrabber:") ? Qt.size(0, 0) : provider.textureSize
                        function promoteIfReady() {
                            if (status === Image.Ready && newLayerItem._pendingSource !== "") {
                                const readySrc = newLayerItem._pendingSource;
                                newLayerItem.shownSource = readySrc;
                                newLayerItem._pendingSource = "";
                            }
                        }
                        onStatusChanged: {
                            if (status === Image.Ready) Qt.callLater(promoteIfReady);
                            provider.textureReady();
                        }
                        Component.onCompleted: if (status === Image.Ready) Qt.callLater(promoteIfReady)
                    }
                }
            }
        }
    }
}
