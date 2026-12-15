import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../"
import "../"
import "glassNesting.js" as Nesting

Item {
    id: root

    property real radius: ThemeBackend.borderRadius
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property real blurStrength: 1.0
    property real tint: 0.0
    property real rim: 0.45
    property bool forceEnabled: false
    // Per-surface override: -1 follows ThemeBackend.liquidGlass (the panel
    // default, unchanged), 0 forces the frosted blur path, 1 forces liquid.
    // Desktop widgets set this from their own wLiquid so one widget's liquid
    // glass never affects its neighbours.
    property int liquidOverride: -1
    // Widget-host inheritance: faces carry their own WallpaperBlur/GlassFill
    // surfaces, which would otherwise only follow the global theme and cover
    // the host plate with an opaque card. When this surface has no override
    // of its own, inherit the enclosing widget's wLiquid (panels: none).
    property var widgetHost: null
    readonly property int inheritedLiquidOverride: widgetHost ? widgetHost.liquidOverride : -1
    readonly property int effectiveLiquidOverride: liquidOverride >= 0 ? liquidOverride : inheritedLiquidOverride
    // True when the enclosing widget host forces Liquid Glass on (per-widget).
    // Inner face blurs should not render their own liquid/card on top of the
    // host's liquid plate; they go transparent so the host shows through.
    readonly property bool hostLiquidForced: liquidOverride < 0 && inheritedLiquidOverride === 1
    property real fillAlpha: 0.0
    property Item maskItem: null
    property Item field: null
    property real bezelSize: Math.max(5, Math.min(15, Math.min(width, height) * 0.22))

    // Own override wins; otherwise follow global theme unless an ancestor
    // forced glass off (inheritedGlassOff, Settings window mode). (Do NOT
    // inherit the host's liquid here - that made faces paint a second
    // liquid card.)
    readonly property bool liquid: liquidOverride >= 0 ? liquidOverride === 1 : (!inheritedGlassOff && ThemeBackend.liquidGlass)
    readonly property real blurPad: liquid ? 0 : 64 * Math.max(1, blurStrength)
    readonly property bool isGlassBackdrop: true
    readonly property Item texture: sceneLoader.item ? sceneLoader.item.texture : null
    readonly property Item blurTexture: (!root.liquid && sceneLoader.item) ? sceneLoader.item.blurTexture : null
    property int consumers: 0
    property int nestLevel: 0
    readonly property real nest: Math.min(1, nestLevel * 0.5)

    property bool standalone: false
    property bool interactiveHover: true
    property bool staticGeometry: false
    property bool surfaceEnabled: true
    property bool alwaysOn: false
    property bool crystalLens: false
    readonly property string glassStyle: ThemeBackend.liquidGlassStyle
    readonly property bool effCrystal: glassStyle === "crystal" || glassStyle === "prism"
    readonly property real effPrism: glassStyle === "prism" ? 1.0 : 0.0
    property bool hideVisual: false
    property real motionAmount: 0

    property bool completed: false

    Component.onCompleted: {
        widgetHost = Nesting.findWidgetLiquidHost(root);
        inheritedOwner = findInheritedOwner();
        glassOverrideOwner = findGlassOverrideOwner();
        coordOwner = findCoordOwner();
        sharedProvider = findSharedProvider();
        parentBlur = findParentBlur();
        scrollOwner = findScrollOwner();
        nestLevel = (standalone || inheritedOwner !== null) ? 0 : Nesting.nestLevel(root, null, true);
        completed = true;
        syncLiveRegistration();
        if (active) refreshGeometry();
    }
    Component.onDestruction: {
        if (root._liveRegistered) {
            root._liveRegistered = false;
            ThemeBackend.liveLiquidSurfaces = Math.max(0, ThemeBackend.liveLiquidSurfaces - 1);
        }
    }
    readonly property bool transitioning: engine ? (engine.transitionProgress > 0.0 && engine.transitionProgress < 1.0) : false
    readonly property bool needsOldLayer: engine !== null && (transitioning || engine.isPreloading || engine.transitionProgress < 1.0)
    property int frame: 0

    property var screenOverride: null
    property bool useSnapshot: false
    property Item inheritedOwner: null
    property Item coordOwner: null
    property Item sharedProvider: null
    property Item parentBlur: null
    property Item scrollOwner: null
    property rect sharedCropRect: Qt.rect(0, 0, 1, 1)
    readonly property var inheritedScreen: inheritedOwner ? inheritedOwner.glassScreen : null
    readonly property Item inheritedSpace: (inheritedOwner && inheritedOwner.glassSpace) ? inheritedOwner.glassSpace : null
    // Snapshot owners can pin their glass to the still wallpaper instead of
    // the engine's live frames (the redactor stage does this). Default stays
    // live for lock/notifications.
    readonly property bool inheritedLiveSnapshot: inheritedOwner ? (inheritedOwner.glassLiveSnapshot !== undefined ? inheritedOwner.glassLiveSnapshot === true : true) : true

    // Ancestor forcing glass off (Settings window mode: Liquid Glass is
    // popup-only, see GuidePopup.glassLiquidOverride). Followed only when
    // this surface has no explicit liquidOverride of its own, so content
    // like widget previews keeps its own glass setting.
    property Item glassOverrideOwner: null
    readonly property int inheritedGlassLiquidOverride: glassOverrideOwner ? glassOverrideOwner.glassLiquidOverride : -1
    readonly property bool inheritedGlassOff: liquidOverride < 0 && inheritedGlassLiquidOverride === 0

    function findInheritedOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassScreen !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findGlassOverrideOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 96) {
            if (e.glassLiquidOverride !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findCoordOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassCoordSpace !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findSharedProvider() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassWallpaperProvider !== undefined) return e.glassWallpaperProvider;
            e = e.parent;
            d++;
        }
        return null;
    }

    function findParentBlur() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassBackdropItem !== undefined && e.glassBackdropItem !== root) {
                return e.glassBackdropItem;
            }
            e = e.parent;
            d++;
        }
        return null;
    }

    function findScrollOwner() {
        let e = root.parent;
        let d = 0;
        while (e && d < 64) {
            if (e.glassScrollY !== undefined) return e;
            // A Flickable (or ListView/GridView) ancestor: scrolling moves
            // this surface in its window without changing its own x/y, so
            // geometry must refresh on scroll or the sampled wallpaper
            // stays anchored to the old rect and streaks behind the
            // moving surface.
            if (e.flickableDirection !== undefined && e.contentY !== undefined) return e;
            e = e.parent;
            d++;
        }
        return null;
    }

    onParentChanged: {
        widgetHost = Nesting.findWidgetLiquidHost(root);
        inheritedOwner = findInheritedOwner();
        glassOverrideOwner = findGlassOverrideOwner();
        coordOwner = findCoordOwner();
        sharedProvider = findSharedProvider();
        parentBlur = findParentBlur();
        scrollOwner = findScrollOwner();
    }
    readonly property var effectiveScreenOverride: screenOverride ? screenOverride : inheritedScreen
    readonly property bool snapshotMode: useSnapshot || inheritedOwner !== null

    readonly property var hostWindow: QsWindow.window
    readonly property var hostScreen: effectiveScreenOverride ? effectiveScreenOverride : (hostWindow ? hostWindow.screen : null)
    readonly property string screenName: hostScreen && hostScreen.name ? hostScreen.name : ""
    readonly property bool parentVisible: parent ? parent.visible : true
    // Neo-Brutalism: wallpaper blur causes grey/muddy tinting behind cream
    // cards, so it is disabled while brutalUi is on. Unchanged otherwise.
    readonly property bool brutalUi: ThemeBackend.brutalUi
    readonly property bool active: !root.brutalUi && !root.hostLiquidForced && completed && surfaceEnabled && !inheritedGlassOff && parentVisible && (alwaysOn || liquidOverride === 1 || ThemeBackend.liquidGlass) && width > 0 && height > 0 && hostScreen !== null && (hostWindow ? hostWindow.visible : true)
    // Native compositor macOS blur: zero FBOs, zero shaders, zero wallpaper textures.
    // Actual backdrop blur is provided by the Wayland compositor (Niri/Hyprland);
    // MacosGlassSurface paints only the calibrated tint + 1px specular rim + sheen.
    readonly property bool macosActive: !root.brutalUi && !root.hostLiquidForced && completed && surfaceEnabled && !inheritedGlassOff && parentVisible && !root.liquid && !root.hideVisual && root.field === null && ThemeBackend.macosBlur && width > 0 && height > 0 && (hostWindow ? hostWindow.visible : true)

    readonly property var engine: snapshotMode ? null : (Wallpaper.engines[screenName] || null)
    // Snapshot surfaces (redactor stage, lock screen, notifications) used to
    // sample the static current_wallpaper PNG, which never changes while a
    // video plays - their liquid glass froze on one frame. The engine still
    // publishes live layer JPGs for that screen; files are safe to read from
    // another window, so snapshot surfaces can follow them in realtime too.
    readonly property var snapshotEngine: (snapshotMode && root.inheritedLiveSnapshot) ? (screenName !== "" ? (Wallpaper.engines[screenName] || null) : null) : null
    readonly property bool snapshotLiveVideo: snapshotEngine ? (snapshotEngine.activeLayer === 0 ? snapshotEngine.isVideoA === true : snapshotEngine.isVideoB === true) : false
    readonly property bool useSharedBlur: !root.liquid && root.tint === 0 && root.field === null && root.maskItem === null && !root.snapshotMode && root.parentBlur !== null && root.parentBlur.active && !root.parentBlur.liquid && root.parentBlur.tint === 0 && root.parentBlur.blurStrength === root.blurStrength && root.parentBlur.blurTexture !== null
    readonly property bool useSharedProvider: !root.useSharedBlur && sharedProvider !== null && sharedProvider.live && !snapshotMode && sharedProvider.screenName === screenName && sharedProvider.newLayer !== null

    property real imageX: 0
    property real imageY: 0
    property real imageScale: 1
    property real imageRotation: 0
    property rect validRect: Qt.rect(0, 0, 1, 1)
    property int revision: 0

    readonly property string snapshotDir: Caching.getCacheDir("wallpaper")
    readonly property string snapshotPath: snapshotDir + (screenName !== "" ? "/current_wallpaper_" + screenName + ".png" : "/current_wallpaper.png")
    readonly property string snapshotUrl: "file://" + snapshotPath + "?rev=" + revision

    function isVideoPath(p) {
        return /\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(String(p || ""));
    }

    function engineLayerSource(e, slot) {
        if (slot === 0) {
            if (e.isVideoA || isVideoPath(e.pathA)) {
                const liveUrl = e.liveFrameUrlA ? String(e.liveFrameUrlA) : "";
                if (liveUrl !== "") return liveUrl;
                if (e.layerFrameUrlA && String(e.layerFrameUrlA) !== "") return String(e.layerFrameUrlA);
                if (e.snapReadyA) return "file://" + e.layerSnapshotPathA + "?rev=" + e.snapRevA;
                if (e.posterPathA && e.posterPathA !== "") return "file://" + e.posterPathA + "?rev=" + e.posterRevA;
                return root.snapshotUrl;
            }
            return e.pathA !== "" ? "file://" + e.pathA : "";
        }
        if (e.isVideoB || isVideoPath(e.pathB)) {
            const liveUrl = e.liveFrameUrlB ? String(e.liveFrameUrlB) : "";
            if (liveUrl !== "") return liveUrl;
            if (e.layerFrameUrlB && String(e.layerFrameUrlB) !== "") return String(e.layerFrameUrlB);
            if (e.snapReadyB) return "file://" + e.layerSnapshotPathB + "?rev=" + e.snapRevB;
            if (e.posterPathB && e.posterPathB !== "") return "file://" + e.posterPathB + "?rev=" + e.posterRevB;
            return root.snapshotUrl;
        }
        return e.pathB !== "" ? "file://" + e.pathB : "";
    }

    function layerSource(slot) {
        if (!root.active) return "";
        if (!root.engine) {
            // Snapshot surfaces prefer the engine's live layer snapshots
            // when they exist, falling back to the static PNG.
            if (root.snapshotEngine) {
                const live = root.engineLayerSource(root.snapshotEngine, slot);
                if (live !== "") return live;
            }
            // Static PNG fallback for either slot: during a wallpaper change
            // the incoming live layer may not have a frame yet, and a blank
            // source would blank the glass until the next grab.
            return root.snapshotUrl;
        }
        return root.engineLayerSource(root.engine, slot);
    }

    readonly property int incomingSlot: engine ? engine.activeLayer : (snapshotEngine ? snapshotEngine.activeLayer : 0)
    // True while the engine's active layer is a playing video wallpaper.
    // The engine grabs fresh frames into the layer snapshot (bumping
    // snapRev); surfaces must repaint then or the glass stays frozen on
    // the first frame while the video moves behind it.
    readonly property bool liveVideo: engine ? (incomingSlot === 0 ? engine.liveVideoPlayingA === true : engine.liveVideoPlayingB === true) : false

    property bool _liveRegistered: false
    function syncLiveRegistration() {
        // Snapshot surfaces (redactor) count too: while the redactor stage is
        // up, its live glass must keep the engine's grab timer running even
        // if every desktop widget window is hidden behind the overlay.
        const want = root.active && root.liquid && (root.snapshotMode ? root.snapshotLiveVideo : root.liveVideo);
        if (want === root._liveRegistered) return;
        root._liveRegistered = want;
        ThemeBackend.liveLiquidSurfaces = Math.max(0, ThemeBackend.liveLiquidSurfaces + (want ? 1 : -1));
    }
    // Self-heal the shared counter: if any transition was ever missed, the
    // count could sit at 0 while surfaces are registered, stopping the
    // engine's grab timer and freezing every widget's glass mid-video.
    // Force a deregister+register cycle once a second to reconcile.
    function resyncLiveRegistration() {
        if (root._liveRegistered) {
            root._liveRegistered = false;
            ThemeBackend.liveLiquidSurfaces = Math.max(0, ThemeBackend.liveLiquidSurfaces - 1);
        }
        root.syncLiveRegistration();
    }

    Timer {
        id: liveResyncTimer
        interval: 10000
        repeat: true
        running: root.active && root.liquid && (root.liveVideo || root.snapshotLiveVideo)
        onTriggered: root.syncLiveRegistration()
    }
    readonly property bool keepSlotA: !root.useSharedProvider && !root.useSharedBlur && root.active && (root.incomingSlot === 0 || root.needsOldLayer)
    readonly property bool keepSlotB: !root.useSharedProvider && !root.useSharedBlur && root.active && (root.incomingSlot === 1 || root.needsOldLayer)
    readonly property string slotSourceA: keepSlotA ? layerSource(0) : ""
    readonly property string slotSourceB: keepSlotB ? layerSource(1) : ""
    readonly property string newSource: incomingSlot === 0 ? slotSourceA : slotSourceB
    readonly property string oldSource: needsOldLayer ? (incomingSlot === 0 ? slotSourceB : slotSourceA) : ""
    readonly property real screenWidth: hostScreen ? hostScreen.width : 1
    readonly property real screenHeight: hostScreen ? hostScreen.height : 1
    // Live standalone surfaces sample the engine's /4 grab (480x270).
    // Static Crystal/Prism stays crisp up to 1920px wide and caps HiDPI/4K
    // screens automatically so weak laptop iGPUs never allocate 4K FBOs.
    readonly property real baseTexDiv: (root.snapshotMode && root.snapshotEngine) ? root.snapshotEngine.grabDivisor : ((root.liveVideo && root.standalone) ? 4 : (root.effCrystal && !root.liveVideo && !root.snapshotLiveVideo ? 1 : (liquid ? 2 : 4)))
    readonly property real texDiv: Math.max(baseTexDiv, screenWidth / 1920.0)
    readonly property size textureSize: Qt.size(Math.max(1, Math.round(screenWidth / texDiv)), Math.max(1, Math.round(screenHeight / texDiv)))

    visible: active
    clip: false

    signal blurUpdateNeeded()

    function refreshTexture() {
        // Video frames update the texture in-place without moving geometry;
        // do NOT call pokeTrack() here or every live grab spins FrameAnimation.
        if (root.liquid) {
            if (root.consumers > 0 && root.texture) root.texture.scheduleUpdate();
        } else if (root.active) {
            root.blurUpdateNeeded();
        }
    }

    onWidthChanged: {
        refreshTexture();
        pokeTrack();
    }
    onHeightChanged: {
        refreshTexture();
        pokeTrack();
    }
    onNewSourceChanged: refreshTexture()
    onOldSourceChanged: refreshTexture()
    onGlassStyleChanged: refreshTexture()
    onUseSharedProviderChanged: refreshTexture()
    onUseSharedBlurChanged: {
        refreshGeometry();
        refreshTexture();
    }
    onRevisionChanged: {
        refreshTexture();
        pokeTrack();
    }
    onConsumersChanged: refreshTexture()
    onLiquidChanged: { syncLiveRegistration(); refreshTexture(); }
    onLiveVideoChanged: syncLiveRegistration()
    onEngineChanged: syncLiveRegistration()
    onSnapshotEngineChanged: syncLiveRegistration()
    onSnapshotLiveVideoChanged: syncLiveRegistration()
    onTintChanged: refreshTexture()
    onBlurStrengthChanged: refreshTexture()

    property var geoSig: [NaN, 0, 0, 0, 0, 0, 0, 0]

    function refreshGeometry() {
        if (root.useSharedBlur && root.parentBlur) {
            const sp = root.parentBlur.mapFromItem(root, 0, 0);
            const rw = root.width;
            const rh = root.height;
            const cr = root.sharedCropRect;
            if (sp.x === cr.x && sp.y === cr.y && rw === cr.width && rh === cr.height) return false;
            root.sharedCropRect = Qt.rect(sp.x, sp.y, rw, rh);
            root.refreshTexture();
            return true;
        }
        const scr = root.hostScreen;
        if (!scr) return false;
        const w = root.hostWindow;
        let wx = 0;
        let wy = 0;
        if (w && !root.effectiveScreenOverride) {
            const o = SurfaceRegistry.windowOrigin(w, scr);
            wx = o.x;
            wy = o.y;
        }
        let space = root.inheritedSpace;
        let ox = wx;
        let oy = wy;
        if (!space && root.coordOwner && root.coordOwner.glassCoordSpace) {
            space = root.coordOwner.glassCoordSpace;
            const co = root.coordOwner.glassCoordOffset;
            if (co) {
                ox += co.x;
                oy += co.y;
            }
        }
        const p0 = root.mapFromItem(space, -ox, -oy);
        const px = root.mapFromItem(space, 1 - ox, -oy);
        const gs = root.geoSig;
        const rw = root.width;
        const rh = root.height;
        const sw = scr.width;
        const sh = scr.height;
        if (p0.x === gs[0] && p0.y === gs[1] && px.x === gs[2] && px.y === gs[3] && sw === gs[4] && sh === gs[5] && rw === gs[6] && rh === gs[7]) return false;
        gs[0] = p0.x; gs[1] = p0.y; gs[2] = px.x; gs[3] = px.y; gs[4] = sw; gs[5] = sh; gs[6] = rw; gs[7] = rh;
        const dx = px.x - p0.x;
        const dy = px.y - p0.y;
        const len = Math.sqrt(dx * dx + dy * dy);
        if (!isFinite(len) || len <= 0) return false;
        root.imageX = p0.x;
        root.imageY = p0.y;
        root.imageScale = len;
        root.imageRotation = Math.atan2(dy, dx) * 180 / Math.PI;
        const p1 = root.mapFromItem(space, sw - ox, sh - oy);
        const iw = Math.max(1, rw);
        const ih = Math.max(1, rh);
        const x0 = Math.max(0, Math.min(1, Math.min(p0.x, p1.x) / iw));
        const y0 = Math.max(0, Math.min(1, Math.min(p0.y, p1.y) / ih));
        const x1 = Math.max(x0, Math.min(1, Math.max(p0.x, p1.x) / iw));
        const y1 = Math.max(y0, Math.min(1, Math.max(p0.y, p1.y) / ih));
        if (x0 !== root.validRect.x || y0 !== root.validRect.y || x1 - x0 !== root.validRect.width || y1 - y0 !== root.validRect.height)
            root.validRect = Qt.rect(x0, y0, x1 - x0, y1 - y0);
        root.refreshTexture();
        return true;
    }

    property bool trackingGeometry: false

    function pokeTrack() {
        if (!root.active) {
            root.trackingGeometry = false;
            trackSettle.stop();
            return;
        }
        root.trackingGeometry = true;
        trackSettle.restart();
    }

    Timer {
        id: trackSettle
        interval: 120
        repeat: false
        onTriggered: root.trackingGeometry = false
    }

    // Consecutive frames where geometry did not change while tracking.
    // Live pokes arrive every grab (~100ms); without this, every surface
    // ran mapFromItem + a `frame++` repaint tick at vsync through each
    // 40ms settle window even though nothing had moved.
    property int _geoStableFrames: 0

    FrameAnimation {
        running: root.active && root.trackingGeometry
        onTriggered: {
            if (root.refreshGeometry()) {
                root._geoStableFrames = 0;
                trackSettle.restart();
                // frame++ only signals shared-blur children to re-check
                // their crop; with unchanged geometry they would too.
                if (root.consumers > 0) root.frame++;
            } else {
                // 4 stable frames (~65ms) instead of 2: slow easing curves
                // (OutExpo/OutQuint) can produce two near-identical frames
                // mid-animation, and stopping tracking there froze the glass
                // until the next poke. The 80ms probe still re-arms quickly
                // once everything really settled.
                if (++root._geoStableFrames >= 4) {
                    root._geoStableFrames = 0;
                    root.trackingGeometry = false;
                    trackSettle.stop();
                }
            }
        }
    }

    onXChanged: pokeTrack()
    onYChanged: pokeTrack()
    onRotationChanged: pokeTrack()
    onScaleChanged: pokeTrack()

    // Low-frequency geometry probe for movement that does not change any of
    // the properties above: ancestor Translate transforms (panel slide/drop,
    // bar pill animations), Flickable scrolling and layout shifts. Those used
    // to leave the glass backdrop anchored to the old position until the
    // animation ended, which showed as a jerk/snap of the blurred background.
    // Checking a few times per second is cheap (mapFromItem + comparisons);
    // as soon as movement is detected, hand over to the per-frame tracker.
    Timer {
        id: geometryProbe
        interval: 200
        repeat: true
        running: root.active && !root.staticGeometry && !root.trackingGeometry
        onTriggered: {
            if (root.refreshGeometry()) root.pokeTrack();
        }
    }

    onActiveChanged: {
        syncLiveRegistration();
        if (active) {
            geoSig[0] = NaN;
            refreshGeometry();
            pokeTrack();
        } else {
            trackingGeometry = false;
            trackSettle.stop();
        }
    }
    // (active registration is handled here; do not add a second
    // onActiveChanged handler - QML ignores one of them.)

    Connections {
        target: root.hostWindow
        ignoreUnknownSignals: true
        function onWidthChanged() { root.pokeTrack(); }
        function onHeightChanged() { root.pokeTrack(); }
        function onVisibleChanged() { root.pokeTrack(); }
    }

    Connections {
        target: root.useSharedProvider ? root.sharedProvider : null
        function onTextureReady() { root.refreshTexture(); }
    }

    Connections {
        target: root.useSharedBlur ? root.parentBlur : null
        ignoreUnknownSignals: true
        function onBlurUpdateNeeded() { root.refreshTexture(); }
        function onFrameChanged() { root.refreshGeometry(); }
    }

    // Live layer snapshots on snapshot surfaces (redactor): repaint as the
    // engine publishes each new video frame.
    Connections {
        target: root.snapshotEngine
        ignoreUnknownSignals: true
        function onSnapRevAChanged() { root.refreshTexture(); }
        function onSnapRevBChanged() { root.refreshTexture(); }
        function onActiveLayerChanged() { root.refreshTexture(); }
    }

    Connections {
        target: root.active ? root.scrollOwner : null
        ignoreUnknownSignals: true
        function onGlassScrollYChanged() { root.refreshGeometry(); }
        function onContentYChanged() { root.refreshGeometry(); }
        function onContentXChanged() { root.refreshGeometry(); }
    }

    FileView {
        path: (root.active && !root.engine && !root.useSharedProvider && !root.useSharedBlur) ? root.snapshotPath : ""
        preload: false
        watchChanges: true
        onFileChanged: root.revision++
    }

    Loader {
        id: sceneLoader
        anchors.fill: parent
        active: root.active
        onLoaded: root.refreshTexture()
        sourceComponent: Component {
            Item {
                id: sceneItem
                property alias texture: glassTexture
                readonly property Item blurTexture: standardBlurLoader.item ? standardBlurLoader.item.blurTexture : null
                readonly property bool sourceReady: root.useSharedBlur
                    ? true
                    : (root.useSharedProvider
                        ? (root.sharedProvider !== null && root.sharedProvider.ready)
                        : (localLayers.item !== null && (localLayers.item.newReady || (root.needsOldLayer && localLayers.item.oldReady))))
                onSourceReadyChanged: if (sourceReady) root.refreshTexture()

                // Persistent A/B slot layer for standalone surfaces: outgoing
                // wallpaper stays decoded in its own GPU FBO during transitions
                // (zero re-decode!), incoming decodes asynchronously off-thread.
                component LocalSlotLayer: Item {
                    id: slotItem
                    property bool activeSlot: false
                    property bool keepLayer: false
                    property string wantedSource: ""
                    property string shownSource: wantedSource
                    property string _pendingSource: ""
                    property string _preloadedUrl: ""
                    readonly property bool ready: slotMainImg.status === Image.Ready && shownSource !== ""

                    width: root.screenWidth
                    height: root.screenHeight
                    visible: false
                    layer.enabled: keepLayer
                    layer.textureSize: root.textureSize
                    layer.smooth: true

                    onKeepLayerChanged: {
                        if (!keepLayer) {
                            shownSource = "";
                            _pendingSource = "";
                        } else if (wantedSource !== "" && shownSource === "") {
                            if (root.needsOldLayer && activeSlot && !wantedSource.startsWith("itemgrabber:")) {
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
                            // itemgrabber: URLs are already decoded QImages in RAM;
                            // apply straight to slotMainImg without double-loading in preload.
                            shownSource = wantedSource;
                            _pendingSource = "";
                        } else if (shownSource === "" || slotMainImg.status === Image.Error) {
                            if (root.needsOldLayer && activeSlot) {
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
                        id: slotMainImg
                        anchors.fill: parent
                        source: slotItem.keepLayer ? slotItem.shownSource : ""
                        fillMode: Image.PreserveAspectCrop
                        // Decode static initial loads off-thread so toggling Liquid Glass
                        // never stalls the GUI thread; keep itemgrabber:/preloaded instant.
                        asynchronous: !String(source).startsWith("itemgrabber:") && String(source) !== slotItem._preloadedUrl
                        cache: !(root.liveVideo || root.snapshotLiveVideo)
                        smooth: true
                        sourceSize: String(source).startsWith("itemgrabber:") ? undefined : root.textureSize
                        onStatusChanged: {
                            if (status === Image.Error && slotItem.wantedSource !== "" && slotItem.wantedSource !== slotItem.shownSource) {
                                slotItem.shownSource = slotItem.wantedSource;
                            }
                            root.refreshTexture();
                        }
                    }
                    Image {
                        anchors.fill: parent
                        visible: false
                        source: slotItem._pendingSource
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: !(root.liveVideo || root.snapshotLiveVideo)
                        smooth: true
                        sourceSize: String(source).startsWith("itemgrabber:") ? undefined : root.textureSize
                        function promoteIfReady() {
                            if (status === Image.Ready && slotItem._pendingSource !== "") {
                                const readySrc = slotItem._pendingSource;
                                slotItem._preloadedUrl = readySrc;
                                slotItem.shownSource = readySrc;
                                slotItem._pendingSource = "";
                            }
                        }
                        onStatusChanged: {
                            if (status === Image.Ready) Qt.callLater(promoteIfReady);
                            root.refreshTexture();
                        }
                        Component.onCompleted: if (status === Image.Ready) Qt.callLater(promoteIfReady)
                    }
                }

                Loader {
                    id: localLayers
                    active: !root.useSharedProvider && !root.useSharedBlur
                    sourceComponent: Component {
                        Item {
                            readonly property Item newLayer: root.incomingSlot === 0 ? slotA : slotB
                            readonly property Item oldLayer: root.incomingSlot === 0 ? slotB : slotA
                            readonly property bool newReady: root.incomingSlot === 0 ? slotA.ready : slotB.ready
                            readonly property bool oldReady: root.incomingSlot === 0 ? slotB.ready : slotA.ready

                            LocalSlotLayer {
                                id: slotA
                                activeSlot: root.incomingSlot === 0
                                keepLayer: root.keepSlotA
                                wantedSource: root.slotSourceA
                            }

                            LocalSlotLayer {
                                id: slotB
                                activeSlot: root.incomingSlot === 1
                                keepLayer: root.keepSlotB
                                wantedSource: root.slotSourceB
                            }
                        }
                    }
                }

                Item {
                    id: content
                    anchors.fill: parent
                    anchors.margins: -root.blurPad
                    visible: false
                    readonly property real contentDiv: root.liquid ? (root.effCrystal && !root.liveVideo && !root.snapshotLiveVideo ? Math.max(1, width / 1920.0) : 2) : 2
                    layer.enabled: !root.useSharedBlur
                    layer.textureSize: Qt.size(Math.max(1, Math.round(width / contentDiv)), Math.max(1, Math.round(height / contentDiv)))
                    // Crystal & Prism always sample lod 0.0; skipping GPU mipmap
                    // pyramid generation saves substantial iGPU bandwidth per frame.
                    layer.mipmap: root.liquid && !root.effCrystal
                    layer.smooth: true

                    Loader {
                        anchors.fill: parent
                        active: !root.useSharedBlur
                        sourceComponent: Component {
                            Item {
                                anchors.fill: parent

                                ShaderEffect {
                                    id: blend
                                    x: root.imageX + root.blurPad
                                    y: root.imageY + root.blurPad
                                    width: root.screenWidth
                                    height: root.screenHeight
                                    scale: root.imageScale
                                    transformOrigin: Item.TopLeft
                                    rotation: root.imageRotation

                                    readonly property Item activeNewLayer: root.useSharedProvider ? root.sharedProvider.newLayer : (localLayers.item ? localLayers.item.newLayer : null)
                                    readonly property Item activeOldLayer: root.needsOldLayer ? (root.useSharedProvider ? root.sharedProvider.oldLayer : (localLayers.item ? localLayers.item.oldLayer : null)) : activeNewLayer
                                    property variant oldTex: activeOldLayer
                                    property variant newTex: activeNewLayer
                                    property vector2d itemSize: Qt.vector2d(width, height)
                                    property real progress: root.engine ? (root.engine.isPreloading ? -1.0 : root.engine.transitionProgress) : 1.0
                                    property real transitionType: root.engine ? root.engine.activeTransitionType : 0
                                    property vector2d origin: Qt.vector2d(root.engine ? root.engine.transitionOriginX : 0.5, root.engine ? root.engine.transitionOriginY : 0.5)
                                    property vector4d params: Qt.vector4d(root.engine ? (root.engine.activeTransitionType === 8 ? root.engine.hexSize : (root.engine.wipeIsVertical ? 1.0 : 0.0)) : 0.0, root.engine ? root.engine.swipeDirection : 0, root.engine ? root.engine.transitionSeed : 0.0, 0.0)

                                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/transitions/wallpaper_blend.frag.qsb"
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    visible: root.tint > 0
                                    color: Qt.alpha(ThemeBackend.base, root.tint)
                                }
                            }
                        }
                    }
                }

                Item {
                    id: rendered
                    anchors.fill: parent
                    visible: !root.hideVisual && sceneItem.sourceReady
                    // Cache small Liquid Glass pills (Navbar pills, Dock, small
                    // popups) in a tiny GPU texture so unrelated 30-60fps window
                    // repaints (snow, marquee, clock ticks) blit in 0.01ms instead
                    // of re-running liquid_glass.frag on every pill every frame.
                    readonly property real layerDpr: (root.hostScreen && root.hostScreen.devicePixelRatio > 0) ? Math.min(2, root.hostScreen.devicePixelRatio) : 1
                    readonly property bool canCacheRendered: root.liquid && root.field === null && root.consumers === 0 && !root.hideVisual && sceneItem.sourceReady && !root.transitioning && !root.trackingGeometry && root.width > 0 && root.height > 0 && (root.width * root.height) <= 262144
                    layer.enabled: canCacheRendered
                    layer.textureSize: Qt.size(Math.max(1, Math.round(width * layerDpr)), Math.max(1, Math.round(height * layerDpr)))
                    layer.smooth: false

                    Loader {
                        id: sharedBlurLoader
                        anchors.fill: parent
                        active: !root.liquid && root.useSharedBlur
                        sourceComponent: Component {
                            Item {
                                anchors.fill: parent

                                ShaderEffectSource {
                                    id: sharedCrop
                                    anchors.fill: parent
                                    visible: false
                                    sourceItem: root.parentBlur ? root.parentBlur.blurTexture : null
                                    sourceRect: root.sharedCropRect
                                    textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
                                    live: root.transitioning || root.trackingGeometry || (root.parentBlur !== null && (root.parentBlur.transitioning || root.parentBlur.trackingGeometry))
                                    smooth: true
                                    onSourceItemChanged: if (sourceItem) scheduleUpdate()
                                    onSourceRectChanged: scheduleUpdate()
                                    Component.onCompleted: scheduleUpdate()
                                }

                                Connections {
                                    target: root
                                    function onBlurUpdateNeeded() {
                                        sharedCrop.scheduleUpdate();
                                    }
                                }

                                ShaderEffect {
                                    anchors.fill: parent
                                    property variant src: sharedCrop
                                    property vector2d itemSize: Qt.vector2d(width, height)
                                    property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
                                    property real fillAlpha: Math.min(0.98, ThemeBackend.elementOpacity)
                                    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_mask.frag.qsb"
                                }
                            }
                        }
                    }

                    Loader {
                        id: standardBlurLoader
                        anchors.fill: parent
                        active: !root.liquid && !root.useSharedBlur
                        sourceComponent: Component {
                            Item {
                                anchors.fill: parent
                                property alias blurTexture: blurCrop

                                MultiEffect {
                                    id: blurred
                                    x: -root.blurPad
                                    y: -root.blurPad
                                    width: root.width + 2 * root.blurPad
                                    height: root.height + 2 * root.blurPad
                                    visible: false
                                    source: content
                                    autoPaddingEnabled: false
                                    blurEnabled: true
                                    blurMax: 64
                                    blur: Math.min(1.0, root.blurStrength)
                                    blurMultiplier: Math.max(0, root.blurStrength - 1.0)
                                }

                                ShaderEffectSource {
                                    id: blurCrop
                                    anchors.fill: parent
                                    visible: false
                                    sourceItem: blurred
                                    sourceRect: Qt.rect(root.blurPad, root.blurPad, root.width, root.height)
                                    textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
                                    live: root.transitioning || root.trackingGeometry
                                    smooth: true
                                    onSourceItemChanged: if (sourceItem) scheduleUpdate()
                                    onSourceRectChanged: scheduleUpdate()
                                    Component.onCompleted: scheduleUpdate()
                                }

                                Connections {
                                    target: root
                                    function onBlurUpdateNeeded() {
                                        blurCrop.scheduleUpdate();
                                    }
                                }

                                Loader {
                                    anchors.fill: parent
                                    sourceComponent: root.field !== null ? fieldMaskComp : (root.maskItem !== null ? itemMaskComp : roundedMaskComp)
                                }

                                Component {
                                    id: itemMaskComp
                                    MultiEffect {
                                        anchors.fill: parent
                                        source: blurCrop
                                        maskEnabled: true
                                        maskSource: root.maskItem
                                    }
                                }

                                Component {
                                    id: roundedMaskComp
                                    ShaderEffect {
                                        anchors.fill: parent
                                        property variant src: blurCrop
                                        property vector2d itemSize: Qt.vector2d(width, height)
                                        property vector4d radii: Qt.vector4d(root.topLeftRadius, root.topRightRadius, root.bottomRightRadius, root.bottomLeftRadius)
                                        property real fillAlpha: Math.min(0.98, ThemeBackend.elementOpacity)
                                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/rounded_mask.frag.qsb"
                                    }
                                }

                                Component {
                                    id: fieldMaskComp
                                    ShaderEffect {
                                        anchors.fill: parent
                                        property variant src: blurCrop
                                        property vector2d itemSize: Qt.vector2d(width, height)
                                        property real fillAlpha: Math.min(0.98, ThemeBackend.elementOpacity)
                                        property vector2d origin: root.field ? root.field.origin : Qt.vector2d(0, 0)
                                        property real smoothing: root.field ? root.field.smoothing : 0
                                        property real dpr: root.field ? root.field.dpr : 0
                                        property vector4d s0: root.field ? root.field.s0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s1: root.field ? root.field.s1 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s2: root.field ? root.field.s2 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s3: root.field ? root.field.s3 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s4: root.field ? root.field.s4 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d s5: root.field ? root.field.s5 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r0: root.field ? root.field.r0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r1: root.field ? root.field.r1 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r2: root.field ? root.field.r2 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r3: root.field ? root.field.r3 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r4: root.field ? root.field.r4 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d r5: root.field ? root.field.r5 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d k0: root.field ? root.field.k0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d k1: root.field ? root.field.k1 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d o0: root.field ? root.field.o0 : Qt.vector4d(0, 0, 0, 0)
                                        property vector4d o1: root.field ? root.field.o1 : Qt.vector4d(0, 0, 0, 0)
                                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/surface_field_tex.frag.qsb"
                                    }
                                }
                            }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: root.liquid
                        onLoaded: root.refreshTexture()
                        sourceComponent: Component {
                            LiquidGlass {
                                id: glassEffect
                                anchors.fill: parent
                                src: content
                                topLeftRadius: root.topLeftRadius
                                topRightRadius: root.topRightRadius
                                bottomLeftRadius: root.bottomLeftRadius
                                bottomRightRadius: root.bottomRightRadius
                                tintColor: ThemeBackend.base
                                tintAmount: root.effCrystal
                                    ? Math.max(root.tint, root.effPrism > 0.5 ? 0.05 : 0.07) * (1 - 0.5 * root.nest)
                                    : Math.max(root.tint, 0.08) * (1 - 0.5 * root.nest)
                                frost: root.effCrystal
                                    ? 0.0
                                    : Math.max(0.35, root.blurStrength * 1.1) * 1.08 * (1 - 0.5 * root.nest)
                                ior: root.effPrism > 0.5 ? 1.54 : 1.50
                                dispersion: root.effPrism > 0.5 ? 0.36 : (root.effCrystal ? 0.08 : 0.11)
                                prism: root.effPrism
                                saturation: root.effPrism > 0.5 ? 1.16 : (root.effCrystal ? 1.06 : 1.25)
                                rim: (root.effCrystal
                                    ? Math.min(0.58, Math.max(root.rim, root.effPrism > 0.5 ? 0.54 : 0.50))
                                    : root.rim) * (1 - 0.35 * root.nest)
                                nest: root.nest
                                bezel: root.bezelSize
                                motion: root.motionAmount
                                field: root.field
                                validRect: root.validRect
                                unpremul: 1
                                clear: root.nestLevel >= 1 ? 1 : 0
                                cursorPos: Qt.point(root.cursorX, root.cursorY)
                                hover: root.hoverAmount
                            }
                        }
                    }
                }

                ShaderEffectSource {
                    id: glassTexture
                    anchors.fill: parent
                    sourceItem: (root.liquid && root.consumers > 0) ? rendered : null
                    textureSize: Qt.size(Math.max(1, Math.round(width / 2)), Math.max(1, Math.round(height / 2)))
                    live: false
                    mipmap: true
                    visible: false
                    smooth: true
                    format: ShaderEffectSource.RGBA8
                    onSourceItemChanged: if (sourceItem) scheduleUpdate()
                }

                Timer {
                    interval: 33
                    repeat: true
                    running: root.active && root.liquid && root.consumers > 0 && root.transitioning
                    onTriggered: glassTexture.scheduleUpdate()
                    onRunningChanged: {
                        if (!running && root.active && root.liquid && root.consumers > 0) {
                            glassTexture.scheduleUpdate();
                        }
                    }
                }
            }
        }
    }

    MacosGlassSurface {
        anchors.fill: parent
        visible: root.macosActive
        radius: root.radius
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
    }

    HoverHandler {
        id: pointer
        enabled: root.interactiveHover && root.liquid && root.active
    }

    property real hoverAmount: (root.interactiveHover && pointer.hovered) ? 1.0 : 0.0
    Behavior on hoverAmount { enabled: root.interactiveHover; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

    property real cursorX: width / 2
    property real cursorY: height / 2
    Behavior on cursorX { enabled: root.interactiveHover; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
    Behavior on cursorY { enabled: root.interactiveHover; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

    Connections {
        target: root.interactiveHover ? pointer : null
        function onPointChanged() {
            if (pointer.hovered) {
                root.cursorX = pointer.point.position.x;
                root.cursorY = pointer.point.position.y;
            }
        }
    }
}
