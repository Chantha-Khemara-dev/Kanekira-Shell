import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: provider

    property var hostScreen: null
    property bool active: true
    // When false on a live video wallpaper, keep the last frame warm in GPU
    // memory without decoding live video frames while hidden.
    property bool followLiveUpdates: true

    readonly property bool isWallpaperLayerProvider: true
    readonly property bool liquid: ThemeBackend.liquidGlass
    readonly property bool effCrystal: ThemeBackend.liquidGlassStyle === "crystal" || ThemeBackend.liquidGlassStyle === "prism"
    readonly property string screenName: hostScreen && hostScreen.name ? hostScreen.name : ""
    readonly property var engine: screenName !== "" ? (Wallpaper.engines[screenName] || null) : null
    readonly property bool transitioning: engine ? (engine.transitionProgress > 0.0 && engine.transitionProgress < 1.0) : false
    readonly property bool needsOldLayer: engine !== null && (transitioning || engine.isPreloading || engine.transitionProgress < 1.0)
    readonly property int incomingSlot: engine ? engine.activeLayer : 0
    readonly property bool liveVideoA: engine ? (engine.liveVideoPlayingA === true) : false
    readonly property bool liveVideoB: engine ? (engine.liveVideoPlayingB === true) : false
    readonly property bool liveVideo: incomingSlot === 0 ? liveVideoA : liveVideoB
    readonly property real screenWidth: hostScreen ? hostScreen.width : 1
    readonly property real screenHeight: hostScreen ? hostScreen.height : 1
    readonly property real baseTexDiv: liveVideo ? 4 : (effCrystal ? 1 : (liquid ? 2 : 4))
    readonly property real texDiv: Math.max(baseTexDiv, screenWidth / 1920.0)
    readonly property size textureSize: Qt.size(Math.max(1, Math.round(screenWidth / texDiv)), Math.max(1, Math.round(screenHeight / texDiv)))

    readonly property bool live: active && hostScreen !== null && ThemeBackend.liquidGlass

    property int revision: 0
    readonly property string snapshotDir: Caching.getCacheDir("wallpaper")
    readonly property string snapshotPath: snapshotDir + (screenName !== "" ? "/current_wallpaper_" + screenName + ".png" : "/current_wallpaper.png")
    readonly property string snapshotUrl: "file://" + snapshotPath + "?rev=" + revision

    signal textureReady()

    function isVideoPath(p) {
        return /\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(String(p || ""));
    }

    function layerSource(slot) {
        if (!provider.live) return "";
        if (!provider.engine) return slot === 0 ? provider.snapshotUrl : "";
        const e = provider.engine;
        if (slot === 0) {
            if (e.isVideoA || isVideoPath(e.pathA)) {
                const liveUrl = e.liveFrameUrlA ? String(e.liveFrameUrlA) : "";
                if (liveUrl !== "") return liveUrl;
                if (e.layerFrameUrlA && String(e.layerFrameUrlA) !== "") return String(e.layerFrameUrlA);
                if (e.snapReadyA) return "file://" + e.layerSnapshotPathA + "?rev=" + e.snapRevA;
                if (e.posterPathA && e.posterPathA !== "") return "file://" + e.posterPathA + "?rev=" + e.posterRevA;
                return provider.snapshotUrl;
            }
            return e.pathA !== "" ? "file://" + e.pathA : "";
        }
        if (e.isVideoB || isVideoPath(e.pathB)) {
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

    readonly property bool keepA: incomingSlot === 0 || needsOldLayer
    readonly property bool keepB: incomingSlot === 1 || needsOldLayer

    readonly property string rawSourceA: keepA ? layerSource(0) : ""
    readonly property string rawSourceB: keepB ? layerSource(1) : ""
    property string _frozenA: ""
    property string _frozenB: ""
    readonly property string sourceA: (!liveVideoA || followLiveUpdates) ? rawSourceA : _frozenA
    readonly property string sourceB: (!liveVideoB || followLiveUpdates) ? rawSourceB : _frozenB

    onRawSourceAChanged: {
        if (!liveVideoA || followLiveUpdates || _frozenA === "" || rawSourceA === "" || (_frozenA.startsWith("itemgrabber:") && !rawSourceA.startsWith("itemgrabber:"))) {
            _frozenA = rawSourceA;
        }
    }
    onRawSourceBChanged: {
        if (!liveVideoB || followLiveUpdates || _frozenB === "" || rawSourceB === "" || (_frozenB.startsWith("itemgrabber:") && !rawSourceB.startsWith("itemgrabber:"))) {
            _frozenB = rawSourceB;
        }
    }
    onFollowLiveUpdatesChanged: {
        if (followLiveUpdates) {
            _frozenA = rawSourceA;
            _frozenB = rawSourceB;
            if (layerLoader.item) layerLoader.item.snapLiveNow();
        }
    }

    readonly property Item newLayer: layerLoader.item ? (incomingSlot === 0 ? layerLoader.item.slotA : layerLoader.item.slotB) : null
    readonly property Item oldLayer: layerLoader.item ? (incomingSlot === 0 ? layerLoader.item.slotB : layerLoader.item.slotA) : null
    readonly property bool ready: {
        if (!live) return true;
        if (!layerLoader.item) return false;
        const newR = incomingSlot === 0 ? layerLoader.item.readyA : layerLoader.item.readyB;
        const oldR = incomingSlot === 0 ? layerLoader.item.readyB : layerLoader.item.readyA;
        return newR || (needsOldLayer && oldR);
    }

    visible: false
    width: 0
    height: 0

    // Persistent A/B slot layer component: outgoing wallpaper stays in its own
    // GPU FBO during transition (zero re-decode!), incoming loads cleanly off-thread.
    component SlotLayer: Item {
        id: slotRoot
        property bool activeSlot: false
        property bool keepLayer: false
        property bool isLiveVideo: false
        property string wantedSource: ""
        property string shownSource: wantedSource
        property string _pendingSource: ""
        property string _preloadedUrl: ""
        readonly property bool ready: mainImg.status === Image.Ready && shownSource !== ""

        width: provider.screenWidth
        height: provider.screenHeight
        visible: false
        layer.enabled: keepLayer
        layer.textureSize: provider.textureSize
        layer.smooth: true

        function snapLiveNow() {
            if (wantedSource !== "" && wantedSource !== shownSource) {
                shownSource = wantedSource;
                _pendingSource = "";
            }
        }

        onKeepLayerChanged: {
            if (!keepLayer) {
                shownSource = "";
                _pendingSource = "";
            } else if (wantedSource !== "" && shownSource === "") {
                if (provider.needsOldLayer && activeSlot) {
                    _pendingSource = wantedSource;
                } else {
                    shownSource = wantedSource;
                }
            }
        }

        onWantedSourceChanged: {
            if (wantedSource === "") {
                if (!keepLayer) shownSource = "";
                _pendingSource = "";
            } else if (wantedSource.startsWith("itemgrabber:")) {
                // Already decoded in RAM by grabToImage(); avoid duplicate preload load.
                shownSource = wantedSource;
                _pendingSource = "";
            } else if (shownSource === "" || mainImg.status === Image.Error) {
                // During a wallpaper transition, decode the incoming new wallpaper
                // asynchronously in preloadImg so the main thread never stalls;
                // on initial frame 0 (no old layer), load synchronously so glass
                // appears instantaneously.
                if (provider.needsOldLayer && activeSlot) {
                    _pendingSource = wantedSource;
                } else {
                    shownSource = wantedSource;
                    _pendingSource = "";
                }
            } else if (wantedSource !== shownSource) {
                _pendingSource = wantedSource;
            }
        }

        Image {
            id: mainImg
            anchors.fill: parent
            source: slotRoot.keepLayer ? slotRoot.shownSource : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: !String(source).startsWith("itemgrabber:") && String(source) !== slotRoot._preloadedUrl
            cache: !slotRoot.isLiveVideo
            smooth: true
            sourceSize: String(source).startsWith("itemgrabber:") ? undefined : provider.textureSize
            onStatusChanged: {
                if (status === Image.Error && slotRoot.wantedSource !== "" && slotRoot.wantedSource !== slotRoot.shownSource) {
                    slotRoot.shownSource = slotRoot.wantedSource;
                }
                provider.textureReady();
            }
        }
        Image {
            id: preloadImg
            anchors.fill: parent
            visible: false
            source: slotRoot._pendingSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: !slotRoot.isLiveVideo
            smooth: true
            sourceSize: String(source).startsWith("itemgrabber:") ? undefined : provider.textureSize
            function promoteIfReady() {
                if (status === Image.Ready && slotRoot._pendingSource !== "") {
                    const readySrc = slotRoot._pendingSource;
                    slotRoot._preloadedUrl = readySrc;
                    slotRoot.shownSource = readySrc;
                    slotRoot._pendingSource = "";
                }
            }
            onStatusChanged: {
                if (status === Image.Ready) Qt.callLater(promoteIfReady);
                provider.textureReady();
            }
            Component.onCompleted: if (status === Image.Ready) Qt.callLater(promoteIfReady)
        }
    }

    Loader {
        id: layerLoader
        active: provider.live
        onLoaded: provider.textureReady()
        sourceComponent: Component {
            Item {
                property alias slotA: layerSlotA
                property alias slotB: layerSlotB
                readonly property bool readyA: layerSlotA.ready
                readonly property bool readyB: layerSlotB.ready

                function snapLiveNow() {
                    if (provider.incomingSlot === 0) layerSlotA.snapLiveNow();
                    else layerSlotB.snapLiveNow();
                }

                SlotLayer {
                    id: layerSlotA
                    activeSlot: provider.incomingSlot === 0
                    keepLayer: provider.keepA
                    isLiveVideo: provider.liveVideoA
                    wantedSource: provider.sourceA
                }

                SlotLayer {
                    id: layerSlotB
                    activeSlot: provider.incomingSlot === 1
                    keepLayer: provider.keepB
                    isLiveVideo: provider.liveVideoB
                    wantedSource: provider.sourceB
                }
            }
        }
    }
}
