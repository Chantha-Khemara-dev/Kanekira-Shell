import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import QtMultimedia
import "../"
import "glyphs/GlyphArt.js" as Glyphs

ShellRoot {
    id: globalRoot

    Variants {
        id: root
        model: Quickshell.screens

        delegate: Component {
            PanelWindow {
                id: barWindow

                required property var modelData
                screen: modelData

                WlrLayershell.namespace: "wallpaper-bg"
                WlrLayershell.layer: WlrLayer.Background

                focusable: false
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"

                anchors { top: true; bottom: true; left: true; right: true }

                readonly property string wpCacheDir: Caching.getCacheDir("wallpaper")
                readonly property string wpStatePath: wpCacheDir + "/current_" + barWindow.screen.name
                readonly property string wpCopyDir: wpCacheDir + "/copy_" + barWindow.screen.name
                readonly property string wpSnapshotPath: wpCacheDir + "/current_wallpaper.png"
                readonly property string wpMonitorSnapshotPath: wpCacheDir + "/current_wallpaper_" + barWindow.screen.name + ".png"

                property string currentWallpaperPath: ""
                property string originalFileName: ""
                property int activeLayer: 0
                property string pathA: ""
                property bool isVideoA: false
                property string pathB: ""
                property bool isVideoB: false
                property bool playbackPaused: false

                // Game mode pauses the wallpaper video just like fullscreen does, so a live wallpaper
                // doesn't steal frames from the game.
                readonly property bool pausedByGameMode: typeof ThemeBackend !== "undefined" ? ThemeBackend.gameModeOverride : false

                readonly property bool hideInFullscreen: typeof Config !== "undefined" ? Boolean(Config.getSetting("wallpaper.hideInFullscreen", false)) : false
                readonly property bool wallpaperHiddenByApp: barWindow.hideInFullscreen && barWindow.hasFullscreenOrTiledApp

                property int hyprWindowRev: 0

                // Niri has no Quickshell.Hyprland singleton, so the fullscreen
                // detection below needs a Niri-specific state source.
                property int niriWindowRev: 0
                property bool niriHasCoveringApp: false
                property bool niriHasFullscreen: false
                property int niriAppCount: 0
                property int niriFullscreenCount: 0

                readonly property var pauseRules: {
                    if (typeof Config === "undefined") return [];
                    let saved = Config.getSetting("wallpaper.pauseRules", []);
                    if (typeof saved === "string") {
                        try { saved = JSON.parse(saved); } catch (e) { saved = []; }
                    }
                    if (Array.isArray(saved) && saved.length > 0) return saved;
                    // Backward compatibility with the old dropdown / On-Off toggle.
                    const mode = String(Config.getSetting("wallpaper.pauseMode", ""));
                    if (mode === "fullscreen") return ["fullscreen"];
                    if (mode === "covering") return ["covering"];
                    const n = Math.floor(Number(Config.getSetting("wallpaper.pauseAppCount", 2))) || 2;
                    if (mode === "appCount") return ["app:" + n];
                    if (mode === "fullscreenCount") return ["full:" + n];
                    return Config.getSetting("wallpaper.hideInFullscreen", false) ? ["fullscreen"] : [];
                }
                readonly property bool niriPauseCondition: {
                    const rev = barWindow.niriWindowRev;
                    const rules = barWindow.pauseRules;
                    for (const r of rules) {
                        if (r === "fullscreen" && barWindow.niriHasFullscreen) return true;
                        if (r === "covering" && barWindow.niriHasCoveringApp) return true;
                        if (typeof r === "string" && r.indexOf("app:") === 0 &&
                            barWindow.niriAppCount === Number(r.slice(4))) return true;
                        if (typeof r === "string" && r.indexOf("full:") === 0 &&
                            barWindow.niriFullscreenCount === Number(r.slice(5))) return true;
                    }
                    return false;
                }

                Connections {
                    target: typeof Hyprland !== "undefined" ? Hyprland : null
                    function onRawEvent(event) {
                        if (!event) return;
                        let n = event.name || "";
                        if (n === "fullscreen" || n === "changefloatingmode" || n === "openwindow" || n === "closewindow" || n === "movewindow" || n === "movewindowv2" || n === "workspace" || n === "workspacev2" || n === "activewindowv2" || n === "focusedmon") {
                            Hyprland.refreshToplevels();
                            Hyprland.refreshMonitors();
                            barWindow.hyprWindowRev++;
                        }
                    }
                }

                Connections {
                    target: (typeof Hyprland !== "undefined" && Hyprland.toplevels) ? Hyprland.toplevels : null
                    function onValuesChanged() {
                        barWindow.hyprWindowRev++;
                    }
                }

                Timer {
                    id: niriRefreshDebounce
                    interval: 180
                    repeat: false
                    onTriggered: {
                        if (!niriStateProbe.running) niriStateProbe.running = true;
                    }
                }

                Process {
                    id: niriEventWatcher
                    running: typeof Compositor !== "undefined" && Compositor.name === "niri"
                    command: ["niri", "msg", "event-stream"]
                    stdout: SplitParser {
                        onRead: (line) => {
                            if (line.indexOf("Window") !== -1 || line.indexOf("Workspace") !== -1)
                                niriRefreshDebounce.restart();
                        }
                    }
                }

                Process {
                    id: niriStateProbe
                    running: false
                    command: [
                        "bash", "-c",
                        "printf '{\"windows\":'; niri msg -j windows 2>/dev/null || printf '[]'; printf ',\"workspaces\":'; niri msg -j workspaces 2>/dev/null || printf '[]'; printf '}'"
                    ]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            try {
                                const data = JSON.parse(this.text);
                                const windows = Array.isArray(data.windows) ? data.windows : [];
                                const workspaces = Array.isArray(data.workspaces) ? data.workspaces : [];
                                let activeWs = null;
                                for (const w of workspaces) {
                                    if (w.is_active && w.is_focused) { activeWs = w; break; }
                                }
                                if (!activeWs) {
                                    for (const w of workspaces) { if (w.is_active) { activeWs = w; break; } }
                                }
                                let covering = false;
                                let fullscreen = false;
                                let appCount = 0;
                                let fullscreenCount = 0;
                                if (activeWs) {
                                    const scrW = barWindow.width > 0 ? barWindow.width : 1920;
                                    const scrH = barWindow.height > 0 ? barWindow.height : 1080;
                                    for (const win of windows) {
                                        if (win.workspace_id !== activeWs.id) continue;
                                        if (win.is_floating) continue;
                                        appCount++;
                                        const size = win.layout && win.layout.window_size;
                                        if (!size || size.length < 2) continue;
                                        if (size[0] >= scrW * 0.85 && size[1] >= scrH * 0.80) covering = true;
                                        if (size[0] >= scrW * 0.97 && size[1] >= scrH * 0.97) {
                                            fullscreen = true;
                                            fullscreenCount++;
                                        }
                                    }
                                }
                                barWindow.niriHasCoveringApp = covering;
                                barWindow.niriHasFullscreen = fullscreen;
                                barWindow.niriAppCount = appCount;
                                barWindow.niriFullscreenCount = fullscreenCount;
                                barWindow.niriWindowRev++;
                            } catch (e) {
                                // Keep the last known state if IPC output was partial.
                            }
                        }
                    }
                    Component.onCompleted: {
                        if (typeof Compositor !== "undefined" && Compositor.name === "niri")
                            niriStateProbe.running = true;
                    }
                }

                readonly property bool hasFullscreenOrTiledApp: {
                    let rev = barWindow.hyprWindowRev;
                    let niriRev = barWindow.niriWindowRev;
                    if (typeof Compositor !== "undefined" && Compositor.name === "niri")
                        return barWindow.niriPauseCondition;
                    if (typeof Hyprland === "undefined") return false;
                    let monName = barWindow.screen ? barWindow.screen.name : "";
                    let activeWsId = -1;
                    if (Hyprland.monitors && Hyprland.monitors.values) {
                        for (let i = 0; i < Hyprland.monitors.values.length; i++) {
                            let m = Hyprland.monitors.values[i];
                            if (m && m.name === monName && m.activeWorkspace) {
                                if (m.activeWorkspace.hasFullscreen) return true;
                                activeWsId = m.activeWorkspace.id;
                                break;
                            }
                        }
                    }
                    if (activeWsId < 0 && Hyprland.focusedWorkspace) {
                        if (Hyprland.focusedWorkspace.hasFullscreen) return true;
                        activeWsId = Hyprland.focusedWorkspace.id;
                    }
                    if (activeWsId < 0) return false;
                    if (Hyprland.toplevels && Hyprland.toplevels.values) {
                        let scrW = barWindow.width > 0 ? barWindow.width : 1920;
                        let scrH = barWindow.height > 0 ? barWindow.height : 1080;
                        for (let i = 0; i < Hyprland.toplevels.values.length; i++) {
                            let t = Hyprland.toplevels.values[i];
                            if (!t) continue;
                            let ipc = t.lastIpcObject;
                            let wsObj = t.workspace || (ipc ? ipc.workspace : null);
                            let wsId = (wsObj && wsObj.id !== undefined) ? wsObj.id : -1;
                            if (wsId !== activeWsId) continue;
                            if (ipc) {
                                if (ipc.hidden) continue;
                                if (ipc.fullscreen || ipc.fullscreenClient) return true;
                                if (!ipc.floating) return true;
                                if (ipc.size && ipc.size.length >= 2 && ipc.size[0] >= scrW * 0.85 && ipc.size[1] >= scrH * 0.80)
                                    return true;
                            } else {
                                return true;
                            }
                        }
                    }
                    return false;
                }

                // Pause the video for true fullscreen windows, or whenever hidden by app.
                readonly property bool autoPausedByFullscreen: {
                    if (barWindow.wallpaperHiddenByApp) return true;
                    let rev = barWindow.hyprWindowRev;
                    let niriRev = barWindow.niriWindowRev;
                    if (typeof Compositor !== "undefined" && Compositor.name === "niri")
                        return barWindow.niriPauseCondition;
                    if (typeof Hyprland === "undefined") return false;
                    let monName = barWindow.screen ? barWindow.screen.name : "";
                    if (Hyprland.monitors && Hyprland.monitors.values) {
                        for (let i = 0; i < Hyprland.monitors.values.length; i++) {
                            let m = Hyprland.monitors.values[i];
                            if (m && m.name === monName && m.activeWorkspace && m.activeWorkspace.hasFullscreen) {
                                return true;
                            }
                        }
                    }
                    if (Hyprland.focusedWorkspace && Hyprland.focusedWorkspace.hasFullscreen) {
                        return true;
                    }
                    return false;
                }

                onAutoPausedByFullscreenChanged: {
                    if (autoPausedByFullscreen) {
                        barWindow.pauseA();
                        barWindow.pauseB();
                    } else if (!barWindow.playbackPaused && !barWindow.pausedByGameMode) {
                        if (barWindow.activeLayer === 0 && barWindow.isVideoA) barWindow.playA();
                        if (barWindow.activeLayer === 1 && barWindow.isVideoB) barWindow.playB();
                    }
                }

                onPausedByGameModeChanged: {
                    if (pausedByGameMode) {
                        barWindow.pauseA();
                        barWindow.pauseB();
                    } else if (!barWindow.autoPausedByFullscreen && !barWindow.playbackPaused) {
                        if (barWindow.activeLayer === 0 && barWindow.isVideoA) barWindow.playA();
                        if (barWindow.activeLayer === 1 && barWindow.isVideoB) barWindow.playB();
                    }
                }
                property bool snapReadyA: false
                property bool snapReadyB: false
                property int snapRevA: 0
                property int snapRevB: 0
                // Poster revision for the underlay Images + Niri backdrop.
                // Bumps ONCE per wallpaper change (when the layer snapshot
                // first becomes ready), unlike snapRev which bumps on every
                // live frame grab. Pointing the full-screen poster/backdrop
                // Images at snapRev made them re-decode + re-upload a
                // full-screen texture (and re-run the backdrop blur pass)
                // ~5x/s underneath the opaque video -> the video juddered.
                property int posterRevA: 0
                property int posterRevB: 0
                // posterRev bumps only in the layer-snapshot processes'
                // onExited (ffmpeg frame copied to the static poster file).
                // It must NOT bump on snapReady flips: the live grab sets
                // snapReady on its first grab, which during preload still
                // captures a black frame - that poisoned poster/backdrop.
                // JPEG, not PNG: the live grab saves one of these every
                // 100ms, and JPEG encode/decode is far cheaper than PNG -
                // cheap enough to grab at /4 (480x270) instead of /8, which
                // keeps the glass sharp. JPEG artifacts are invisible under
                // the glass blur/refraction. (Posters stay PNG: the ffmpeg
                // snapshot processes convert/copy to posterPath*.)
                // Frame files are rotated through a small ring instead of
                // overwriting one JPEG. Readers (glass shaders, redactor
                // stage) decode these files on image threads while the next
                // grabs are being written; overwriting in place raced those
                // reads and produced torn/half-written frames - visible as
                // flicker and jitter in the glass and wallpaper. A ring
                // gives every published frame ~4 intervals of stable life.
                property string layerSnapshotPathA: barWindow.layerFramePathsA[0]
                property string layerSnapshotPathB: barWindow.layerFramePathsB[0]
                readonly property var layerFramePathsA: [
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_a_0.jpg",
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_a_1.jpg",
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_a_2.jpg",
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_a_3.jpg"
                ]
                readonly property var layerFramePathsB: [
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_b_0.jpg",
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_b_1.jpg",
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_b_2.jpg",
                    wpCacheDir + "/layer_" + barWindow.screen.name + "_b_3.jpg"
                ]
                property int _layerFrameSlotA: 0
                property int _layerFrameSlotB: 0
                // Published frame URLs: updated once per grab (path + rev in
                // one property) so Image bindings reload exactly one frame
                // instead of twice from separate path/rev notifications.
                property string layerFrameUrlA: ""
                property string layerFrameUrlB: ""

                function publishLayerFrameA(result) {
                    if (!result || !result.url || !barWindow.isVideoA) return false;
                    const paths = barWindow.layerFramePathsA;
                    const slot = (barWindow._layerFrameSlotA + 1) % paths.length;
                    const path = paths[slot];
                    if (!result.saveToFile("file://" + path)) return false;
                    barWindow._layerFrameSlotA = slot;
                    barWindow.layerSnapshotPathA = path;
                    barWindow.snapReadyA = true;
                    barWindow.snapRevA++;
                    barWindow.layerFrameUrlA = "file://" + path + "?rev=" + barWindow.snapRevA;
                    return true;
                }

                function publishLayerFrameB(result) {
                    if (!result || !result.url || !barWindow.isVideoB) return false;
                    const paths = barWindow.layerFramePathsB;
                    const slot = (barWindow._layerFrameSlotB + 1) % paths.length;
                    const path = paths[slot];
                    if (!result.saveToFile("file://" + path)) return false;
                    barWindow._layerFrameSlotB = slot;
                    barWindow.layerSnapshotPathB = path;
                    barWindow.snapReadyB = true;
                    barWindow.snapRevB++;
                    barWindow.layerFrameUrlB = "file://" + path + "?rev=" + barWindow.snapRevB;
                    return true;
                }
                // Static per-layer posters (ffmpeg first frame, copied once
                // per wallpaper change). The layer snapshots above are
                // rewritten by every live grab - including a black first
                // grab during preload, which used to poison the poster +
                // overview backdrop black until the next change. Posters
                // are never touched by grabs, so they can't go black or
                // race a half-written file.
                readonly property string posterPathA: wpCacheDir + "/poster_" + barWindow.screen.name + "_a.png"
                readonly property string posterPathB: wpCacheDir + "/poster_" + barWindow.screen.name + "_b.png"

                property url liveFrameUrlA: ""
                property url liveFrameUrlB: ""
                property var _liveGrabResultA: null
                property var _liveGrabResultB: null
                property bool _grabbingA: false
                property bool _grabbingB: false
                // Watchdog timestamps: if a grabToImage callback ever fails
                // to fire, the _grabbing flag would stay true forever and
                // live glass would freeze while the video keeps playing.
                property var _grabStartA: 0
                property var _grabStartB: 0
                // Force a JS/GC cycle only rarely. At 30fps the old
                // every-100-grabs rule ran every ~3s and froze the GUI for a
                // moment each time - read as periodic wallpaper/glass judder.
                property var _lastGcAt: 0
                readonly property bool liveVideoPlayingA: barWindow.isVideoA && barWindow.pathA !== "" && !barWindow.autoPausedByFullscreen && !barWindow.pausedByGameMode && !barWindow.playbackPaused && (barWindow.activeLayer === 0 || barWindow.transitionProgress < 1.0)
                readonly property bool liveVideoPlayingB: barWindow.isVideoB && barWindow.pathB !== "" && !barWindow.autoPausedByFullscreen && !barWindow.pausedByGameMode && !barWindow.playbackPaused && (barWindow.activeLayer === 1 || barWindow.transitionProgress < 1.0)

                onIsVideoAChanged: {
                    if (!isVideoA) {
                        liveFrameUrlA = "";
                        _liveGrabResultA = null;
                    }
                }
                onIsVideoBChanged: {
                    if (!isVideoB) {
                        liveFrameUrlB = "";
                        _liveGrabResultB = null;
                    }
                }
                onPathAChanged: {
                    liveFrameUrlA = "";
                    _liveGrabResultA = null;
                    layerFrameUrlA = "";
                }
                onPathBChanged: {
                    liveFrameUrlB = "";
                    _liveGrabResultB = null;
                    layerFrameUrlB = "";
                }

                // The redactor stage no longer asks for a boosted live grab:
                // it shows the still wallpaper, so desktop glass stays on the
                // normal /4 cadence whether the redactor is open or not.
                readonly property int grabDivisor: 4
                // While the redactor overlay fully covers the desktop, its
                // still stage has no live glass to feed. Skipping grabs then
                // frees the GUI thread for dragging/resizing the cards.
                property bool livePaused: false
                property double _lastDiskPublishA: 0
                property double _lastDiskPublishB: 0
                readonly property bool grabLiveFrames: !ThemeBackend.brutalUi && (barWindow.liveVideoPlayingA || barWindow.liveVideoPlayingB) && !barWindow.livePaused && !barWindow.transitionBusy && (ThemeBackend.liquidGlass || ThemeBackend.liveLiquidSurfaces > 0)
                // Keep the last grabbed in-RAM frame alive when pausing for a
                // covering/fullscreen app or mid-transition so bar/dock/popup
                // Liquid Glass stays uninterrupted with zero texture reload;
                // only release grab RAM when Liquid Glass itself is disabled.
                readonly property bool keepLiveGrabAlive: !ThemeBackend.brutalUi && (ThemeBackend.liquidGlass || ThemeBackend.liveLiquidSurfaces > 0)
                onKeepLiveGrabAliveChanged: {
                    if (!keepLiveGrabAlive) {
                        barWindow.liveFrameUrlA = "";
                        barWindow.liveFrameUrlB = "";
                        barWindow._liveGrabResultA = null;
                        barWindow._liveGrabResultB = null;
                    }
                }

                function grabLiveFrame() {
                    if (barWindow.width <= 0 || barWindow.height <= 0 || barWindow.transitionBusy) return;
                    const gw = Math.max(1, Math.round(barWindow.width / barWindow.grabDivisor));
                    const gh = Math.max(1, Math.round(barWindow.height / barWindow.grabDivisor));
                    if (barWindow.liveVideoPlayingA && (!barWindow._grabbingA || Date.now() - barWindow._grabStartA > 1000) && videoLoaderA.item) {
                        barWindow._grabbingA = true;
                        barWindow._grabStartA = Date.now();
                        layerA.grabToImage(function(result) {
                            barWindow._grabbingA = false;
                            barWindow._grabStartA = 0;
                            if (result && result.url && barWindow.isVideoA) {
                                barWindow._liveGrabResultA = result;
                                barWindow.liveFrameUrlA = result.url;
                                // Throttle disk JPEG writes to 15s (only needed for snapshot surfaces);
                                // in-process glass uses liveFrameUrlA directly from RAM.
                                const now = Date.now();
                                if (!barWindow.snapReadyA || now - barWindow._lastDiskPublishA > 15000) {
                                    barWindow._lastDiskPublishA = now;
                                    barWindow.publishLayerFrameA(result);
                                }
                                if (!barWindow.transitionBusy && now - barWindow._lastGcAt > 12000) {
                                    barWindow._lastGcAt = now;
                                    gc();
                                }
                            }
                        }, Qt.size(gw, gh));
                    }
                    if (barWindow.liveVideoPlayingB && (!barWindow._grabbingB || Date.now() - barWindow._grabStartB > 1000) && videoLoaderB.item) {
                        barWindow._grabbingB = true;
                        barWindow._grabStartB = Date.now();
                        layerB.grabToImage(function(result) {
                            barWindow._grabbingB = false;
                            barWindow._grabStartB = 0;
                            if (result && result.url && barWindow.isVideoB) {
                                barWindow._liveGrabResultB = result;
                                barWindow.liveFrameUrlB = result.url;
                                const now = Date.now();
                                if (!barWindow.snapReadyB || now - barWindow._lastDiskPublishB > 15000) {
                                    barWindow._lastDiskPublishB = now;
                                    barWindow.publishLayerFrameB(result);
                                }
                                if (!barWindow.transitionBusy && now - barWindow._lastGcAt > 12000) {
                                    barWindow._lastGcAt = now;
                                    gc();
                                }
                            }
                        }, Qt.size(gw, gh));
                    }
                }

                // 250ms keeps live glass smoothly tracking video while cutting
                // grabToImage GPU readbacks and QQuickItemGrabResult churn.
                Timer {
                    id: liveFrameGrabTimer
                    interval: 250
                    repeat: true
                    running: barWindow.grabLiveFrames
                    onTriggered: barWindow.grabLiveFrame()
                }

                property int activeDuration: 1000
                property var pendingChange: null
                property var _pendingPostSwitch: null
                property bool capturingFrame: false
                property bool frozenActive: false
                readonly property bool transitionBusy: transitionAnim.running || videoWarmUpTimer.running || imgWarmUpTimer.running || capturingFrame
                property real transitionProgress: 1.0
                property bool isPreloading: false
                property int activeTransitionType: 0
                property bool wipeIsVertical: false
                property int swipeDirection: 0
                property real hexSize: 80.0
                property real transitionOriginX: 0.5
                property real transitionOriginY: 0.5
                property real transitionSeed: 0.0
                property bool isInitialLoad: true

                Component.onCompleted: {
                    restorePoller.running = true;
                    Wallpaper.registerEngine(barWindow.screen ? barWindow.screen.name : "", barWindow);
                }

                Component.onDestruction: Wallpaper.unregisterEngine(barWindow.screen ? barWindow.screen.name : "", barWindow)

                onCurrentWallpaperPathChanged: {
                    if (barWindow.screen && barWindow.screen.name) {
                        let map = Object.assign({}, Wallpaper.screenWallpaperPaths);
                        map[barWindow.screen.name] = currentWallpaperPath;
                        Wallpaper.screenWallpaperPaths = map;
                    }
                }

                onOriginalFileNameChanged: {
                    if (barWindow.screen && barWindow.screen.name) {
                        let map = Object.assign({}, Wallpaper.screenWallpapers);
                        map[barWindow.screen.name] = originalFileName;
                        Wallpaper.screenWallpapers = map;
                    }
                }

                Connections {
                    target: Wallpaper

                    function onWallpaperChanged(screenName, path, transition) {
                        if (screenName === "all" || screenName === barWindow.screen.name)
                            barWindow.changeWallpaper(path, transition);
                    }

                    function onPlaybackChanged(screenName, state) {
                        if (screenName === "all" || screenName === barWindow.screen.name) {
                            if (state === "pause") {
                                barWindow.playbackPaused = true;
                                barWindow.pauseA();
                                barWindow.pauseB();
                            } else if (state === "play") {
                                barWindow.playbackPaused = false;
                                if (barWindow.activeLayer === 0 && barWindow.isVideoA) barWindow.playA();
                                if (barWindow.activeLayer === 1 && barWindow.isVideoB) barWindow.playB();
                            }
                        }
                    }

                    function onWallpaperCleared(screenName) {
                        if (screenName === "all" || screenName === barWindow.screen.name) {
                            barWindow.currentWallpaperPath = "";
                            barWindow.pathA = "";
                            barWindow.pathB = "";
                            barWindow.isVideoA = false;
                            barWindow.isVideoB = false;
                            barWindow.originalFileName = "";
                            barWindow.stopA();
                            barWindow.stopB();
                            Quickshell.execDetached(["bash", "-c", "rm -f '" + barWindow.wpStatePath + "' '" + barWindow.wpStatePath + "_name'"]);
                        }
                    }
                }

                Process {
                    id: restorePoller
                    running: false
                    command: [
                        "bash", "-c",
                        "F1='" + barWindow.wpStatePath + "'; F2='" + barWindow.wpStatePath + "_name'; [ -f \"$F1\" ] && cat \"$F1\" || true; echo '---SPLIT---'; [ -f \"$F2\" ] && cat \"$F2\" || true"
                    ]
                    stdout: StdioCollector {
                        onStreamFinished: {
                            let parts = this.text.split("---SPLIT---");
                            let savedPath = parts[0] ? parts[0].trim() : "";
                            let savedName = parts[1] ? parts[1].trim() : "";
                            if (savedPath !== "") {
                                barWindow.originalFileName = savedName;
                                barWindow._loadNew(savedPath, false);
                                if (barWindow.isVideo(savedPath)) {
                                    videoSnapshotProcess.targetPath = savedPath;
                                    videoSnapshotProcess.running = false;
                                    videoSnapshotProcess.running = true;
                                }
                                if (savedName !== "") {
                                    let histFile = barWindow.wpCacheDir + "/history.txt";
                                    Quickshell.execDetached(["bash", "-c",
                                        "HIST='" + histFile + "'; if [ -f \"$HIST\" ]; then if [ \"$(head -n 1 \"$HIST\" 2>/dev/null)\" != '" + savedName + "' ]; then grep -v -F -x '" + savedName + "' \"$HIST\" > \"$HIST.tmp\" 2>/dev/null || true; printf '%s\n' '" + savedName + "' | cat - \"$HIST.tmp\" > \"$HIST\"; rm -f \"$HIST.tmp\"; fi; else printf '%s\n' '" + savedName + "' > \"$HIST\"; fi"
                                    ]);
                                }
                            }
                        }
                    }
                }

                Timer {
                    id: videoWarmUpTimer
                    interval: 250
                    repeat: false
                    onTriggered: barWindow.triggerTransition()
                }

                // Safety cap while waiting for an incoming static wallpaper
                // Image to finish async decoding before starting transitionAnim.
                Timer {
                    id: imgWarmUpTimer
                    interval: 320
                    repeat: false
                    onTriggered: barWindow.triggerTransition()
                }

                // Runs heavy disk copies, lockscreen/awww sync, Matugen theme
                // regeneration, and video poster extraction AFTER the smooth
                // transition animation completes so nothing stalls mid-wipe.
                Timer {
                    id: postSwitchTimer
                    interval: 40
                    repeat: false
                    onTriggered: barWindow.flushPostSwitch()
                }

                function flushPostSwitch() {
                    const job = barWindow._pendingPostSwitch;
                    barWindow._pendingPostSwitch = null;
                    if (!job) return;
                    Quickshell.execDetached(["bash", "-c",
                        "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$3\" && printf '%s' \"$4\" > \"${3}_name\" && cp -f \"$2\" \"$5\"" +
                        " && if [ \"$9\" != 1 ]; then cp -f \"$2\" \"$6\" && cp -f \"$2\" \"$7\"; fi" +
                        " && ( HIST=\"$8\"; if [ -f \"$HIST\" ]; then grep -v -F -x -- \"$4\" \"$HIST\" > \"$HIST.tmp\" 2>/dev/null || true; printf '%s\\n' \"$4\" | cat - \"$HIST.tmp\" > \"$HIST\"; rm -f \"$HIST.tmp\"; else printf '%s\\n' \"$4\" > \"$HIST\"; fi )" +
                        " && if [ -n \"${NIRI_SOCKET:-}\" ] && pgrep -x awww-daemon >/dev/null 2>&1 && command -v awww >/dev/null 2>&1; then if [ \"$9\" != 1 ]; then awww img --transition-type none \"$2\" >/dev/null 2>&1 || true; fi; fi" +
                        " && python3 -c 'import json,os,sys; p=os.path.expanduser(\"~/.config/serpantinum/win11-config.json\"); wp=sys.argv[1]; d=json.load(open(p)); d.setdefault(\"background\",{})[\"wallpaperPath\"]=wp; wb=d.setdefault(\"waffles\",{}).setdefault(\"background\",{}); wb[\"useMainWallpaper\"]=True; wb[\"wallpaperPath\"]=wp; open(p,\"w\").write(json.dumps(d,indent=2,ensure_ascii=False))' \"$2\" 2>/dev/null || true" +
                        " && (\"$HOME/.local/bin/sync-lockscreen-wallpaper\" --once >/dev/null 2>&1 || \"$HOME/.local/bin/sync-lockscreen-wallpaper.py\" --once >/dev/null 2>&1 || true)",
                        "_", job.wpCopyDir, job.cleanPath, job.wpStatePath, job.origName, job.dest, job.snapshotPath, job.monSnapshotPath, job.histFile, job.vid ? "1" : "0"
                    ]);
                    if (job.vid) {
                        videoSnapshotProcess.targetPath = job.cleanPath;
                        videoSnapshotProcess.running = false;
                        videoSnapshotProcess.running = true;
                    } else if (typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                        Matugen.generate(job.cleanPath);
                    }
                }

                Process {
                    id: layerSnapshotA
                    running: false
                    property string targetPath: ""
                    command: [
                        "bash", "-c",
                        "ffmpeg -y -hide_banner -loglevel error -ss 00:00:01 -i \"$1\" -frames:v 1 -q:v 2 \"$2\" 2>/dev/null || ffmpeg -y -hide_banner -loglevel error -i \"$1\" -frames:v 1 -q:v 2 \"$2\" 2>/dev/null; ffmpeg -y -hide_banner -loglevel error -i \"$2\" -frames:v 1 \"$3\" 2>/dev/null || cp -f \"$2\" \"$3\" 2>/dev/null || true",
                        "_",
                        targetPath,
                        barWindow.layerSnapshotPathA,
                        barWindow.posterPathA
                    ]
                    onExited: exitCode => {
                        if (exitCode === 0) {
                            barWindow.snapReadyA = true;
                            barWindow.snapRevA++;
                            barWindow.posterRevA++;
                        }
                    }
                }

                Process {
                    id: layerSnapshotB
                    running: false
                    property string targetPath: ""
                    command: [
                        "bash", "-c",
                        "ffmpeg -y -hide_banner -loglevel error -ss 00:00:01 -i \"$1\" -frames:v 1 -q:v 2 \"$2\" 2>/dev/null || ffmpeg -y -hide_banner -loglevel error -i \"$1\" -frames:v 1 -q:v 2 \"$2\" 2>/dev/null; ffmpeg -y -hide_banner -loglevel error -i \"$2\" -frames:v 1 \"$3\" 2>/dev/null || cp -f \"$2\" \"$3\" 2>/dev/null || true",
                        "_",
                        targetPath,
                        barWindow.layerSnapshotPathB,
                        barWindow.posterPathB
                    ]
                    onExited: exitCode => {
                        if (exitCode === 0) {
                            barWindow.snapReadyB = true;
                            barWindow.snapRevB++;
                            barWindow.posterRevB++;
                        }
                    }
                }

                Process {
                    id: videoSnapshotProcess
                    running: false
                    property string targetPath: ""
                    command: [
                        "bash", "-c",
                        "ffmpeg -y -hide_banner -loglevel error -ss 00:00:01 -i \"$1\" -frames:v 1 -q:v 2 \"$2\" 2>/dev/null || ffmpeg -y -hide_banner -loglevel error -i \"$1\" -frames:v 1 -q:v 2 \"$2\" 2>/dev/null; cp -f \"$2\" \"$3\" 2>/dev/null || true",
                        "_",
                        targetPath,
                        barWindow.wpSnapshotPath,
                        barWindow.wpMonitorSnapshotPath
                    ]
                    onExited: exitCode => {
                        if (exitCode === 0 && typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                            Matugen.generate(barWindow.wpSnapshotPath);
                        }
                    }
                }

                function snapshotLayer(slot, path) {
                    let proc = slot === 0 ? layerSnapshotA : layerSnapshotB;
                    if (slot === 0) barWindow.snapReadyA = false;
                    else barWindow.snapReadyB = false;
                    proc.targetPath = path;
                    proc.running = false;
                    proc.running = true;
                }

                function isVideo(p) {
                    let lp = p.toLowerCase();
                    return lp.endsWith(".mp4") || lp.endsWith(".mkv") ||
                           lp.endsWith(".mov") || lp.endsWith(".webm");
                }

                function isSupportedMedia(p) {
                    if (!p) return false;
                    let lp = p.toLowerCase();
                    return lp.endsWith(".jpg") || lp.endsWith(".jpeg") || lp.endsWith(".png") ||
                           lp.endsWith(".webp") || lp.endsWith(".gif") || lp.endsWith(".bmp") ||
                           lp.endsWith(".avif") || barWindow.isVideo(p);
                }

                function playA() {
                    if (barWindow.autoPausedByFullscreen || barWindow.pausedByGameMode) return;
                    if (videoLoaderA.item && typeof videoLoaderA.item.play === "function") {
                        videoLoaderA.item.play();
                    }
                }

                function pauseA() {
                    if (videoLoaderA.item && typeof videoLoaderA.item.pause === "function") {
                        videoLoaderA.item.pause();
                    }
                }

                function stopA() {
                    if (videoLoaderA.item && typeof videoLoaderA.item.stop === "function") {
                        videoLoaderA.item.stop();
                    }
                }

                function playB() {
                    if (barWindow.autoPausedByFullscreen || barWindow.pausedByGameMode) return;
                    if (videoLoaderB.item && typeof videoLoaderB.item.play === "function") {
                        videoLoaderB.item.play();
                    }
                }

                function pauseB() {
                    if (videoLoaderB.item && typeof videoLoaderB.item.pause === "function") {
                        videoLoaderB.item.pause();
                    }
                }

                function stopB() {
                    if (videoLoaderB.item && typeof videoLoaderB.item.stop === "function") {
                        videoLoaderB.item.stop();
                    }
                }

                function triggerTransition() {
                    videoWarmUpTimer.stop();
                    imgWarmUpTimer.stop();
                    barWindow.isPreloading = false;
                    transitionAnim.restart();
                }

                function clearOutgoingLayer() {
                    if (barWindow.activeLayer === 0) {
                        barWindow.stopB();
                        barWindow.pathB = "";
                        barWindow.isVideoB = false;
                    } else {
                        barWindow.stopA();
                        barWindow.pathA = "";
                        barWindow.isVideoA = false;
                    }
                }

                function completeTransition() {
                    barWindow.clearOutgoingLayer();
                    barWindow.frozenActive = false;
                    if (barWindow._pendingPostSwitch) {
                        postSwitchTimer.restart();
                    }
                    if (barWindow.grabLiveFrames) {
                        Qt.callLater(barWindow.grabLiveFrame);
                    }
                }

                function applyFrozenFrame() {
                    captureWait.stop();
                    transitionAnim.stop();
                    videoWarmUpTimer.stop();
                    imgWarmUpTimer.stop();
                    barWindow.capturingFrame = false;
                    barWindow.frozenActive = true;
                    let next = barWindow.pendingChange;
                    barWindow.pendingChange = null;
                    if (!next) return;
                    barWindow.changeWallpaper(next.path, next.ttype);
                    barWindow.clearOutgoingLayer();
                }

                function interruptWith(path, ttype) {
                    if (typeof DesktopMenuController !== "undefined" && DesktopMenuController.isMenuShuffle) {
                        let isTargetScreen = !DesktopMenuController.screen || !DesktopMenuController.screen.name || (barWindow.screen && DesktopMenuController.screen.name === barWindow.screen.name);
                        if (isTargetScreen) {
                            ttype = { type: 2, originX: DesktopMenuController.menuOriginX, originY: DesktopMenuController.menuOriginY };
                        }
                    }
                    barWindow.pendingChange = { path: path, ttype: ttype };
                    if (barWindow.capturingFrame) return;
                    barWindow.capturingFrame = true;
                    frozenFrame.scheduleUpdate();
                    captureWait.frames = 0;
                    captureWait.restart();
                }

                function _loadNew(path, force) {
                    if (!path) return;
                    if (!force && path === barWindow.currentWallpaperPath) return;

                    let cleanPath = String(path).trim();
                    let vid = barWindow.isVideo(cleanPath);
                    if (vid) barWindow.snapshotLayer(barWindow.activeLayer === 1 ? 0 : 1, cleanPath);

                    let slash = cleanPath.lastIndexOf("/");
                    let filename = cleanPath.substring(slash + 1);
                    if (!filename.startsWith("wallpaper.")) {
                        barWindow.originalFileName = filename;
                    }

                    if (barWindow.isInitialLoad) {
                        barWindow.isInitialLoad = false;
                        barWindow.transitionProgress = 1.0;
                        barWindow.isPreloading = false;
                        if (barWindow.activeLayer === 1) {
                            barWindow.pathA = cleanPath;
                            barWindow.isVideoA = vid;
                            barWindow.activeLayer = 0;
                            if (vid) barWindow.playA();
                        } else {
                            barWindow.pathB = cleanPath;
                            barWindow.isVideoB = vid;
                            barWindow.activeLayer = 1;
                            if (vid) barWindow.playB();
                        }
                        barWindow.currentWallpaperPath = cleanPath;
                        return;
                    }

                    transitionAnim.stop();
                    videoWarmUpTimer.stop();
                    imgWarmUpTimer.stop();
                    barWindow.transitionProgress = 0.0;
                    barWindow.isPreloading = true;

                    if (barWindow.activeLayer === 1) {
                        barWindow.pathA = cleanPath;
                        barWindow.isVideoA = vid;
                        barWindow.activeLayer = 0;
                        if (vid) {
                            barWindow.playA();
                            videoWarmUpTimer.restart();
                        } else if (imgA.status === Image.Ready && String(imgA.source) === ("file://" + cleanPath)) {
                            barWindow.triggerTransition();
                        } else {
                            imgWarmUpTimer.restart();
                        }
                    } else {
                        barWindow.pathB = cleanPath;
                        barWindow.isVideoB = vid;
                        barWindow.activeLayer = 1;
                        if (vid) {
                            barWindow.playB();
                            videoWarmUpTimer.restart();
                        } else if (imgB.status === Image.Ready && String(imgB.source) === ("file://" + cleanPath)) {
                            barWindow.triggerTransition();
                        } else {
                            imgWarmUpTimer.restart();
                        }
                    }

                    barWindow.currentWallpaperPath = cleanPath;
                }

                function changeWallpaper(path, ttype) {
                    if (!path) return;
                    if (barWindow.transitionBusy) {
                        barWindow.interruptWith(path, ttype);
                        return;
                    }

                    barWindow.isInitialLoad = false;

                    let fromMenu = false;
                    let customOriginX = -1;
                    let customOriginY = -1;
                    let chosenType = -1;

                    if (typeof ttype === "object" && ttype !== null) {
                        if (ttype.type !== undefined) chosenType = Number(ttype.type);
                        if (ttype.originX !== undefined) customOriginX = Number(ttype.originX);
                        if (ttype.originY !== undefined) customOriginY = Number(ttype.originY);
                        fromMenu = true;
                    } else if (typeof ttype === "string" && ttype.indexOf("circle") !== -1) {
                        chosenType = 2;
                        let parts = ttype.split(":");
                        if (parts.length >= 3) {
                            customOriginX = parseFloat(parts[1]);
                            customOriginY = parseFloat(parts[2]);
                        }
                        fromMenu = true;
                    } else if (typeof ttype === "number" && ttype >= 0) {
                        chosenType = ttype;
                    }

                    if (typeof DesktopMenuController !== "undefined" && DesktopMenuController.isMenuShuffle) {
                        let isTargetScreen = !DesktopMenuController.screen || !DesktopMenuController.screen.name || (barWindow.screen && DesktopMenuController.screen.name === barWindow.screen.name);
                        if (isTargetScreen) {
                            fromMenu = true;
                            chosenType = 2;
                            customOriginX = DesktopMenuController.menuOriginX;
                            customOriginY = DesktopMenuController.menuOriginY;
                        }
                    }

                    let fx = Wallpaper.resolveTransition(chosenType);
                    barWindow.activeTransitionType = fx.type;
                    barWindow.activeDuration = fx.duration;
                    barWindow.wipeIsVertical = fx.vertical;
                    barWindow.swipeDirection = fx.direction;
                    barWindow.hexSize = fx.hexSize;
                    barWindow.transitionSeed = Math.random() * 100.0;

                    if (fromMenu && customOriginX >= 0 && customOriginY >= 0) {
                        barWindow.transitionOriginX = customOriginX;
                        barWindow.transitionOriginY = customOriginY;
                    } else if (fx.centered) {
                        barWindow.transitionOriginX = 0.5;
                        barWindow.transitionOriginY = 0.5;
                    } else {
                        barWindow.transitionOriginX = 0.15 + Math.random() * 0.70;
                        barWindow.transitionOriginY = 0.15 + Math.random() * 0.70;
                    }

                    if (typeof DesktopMenuController !== "undefined") {
                        DesktopMenuController.isMenuShuffle = false;
                    }

                    let cleanPath = String(path).trim();
                    let slash = cleanPath.lastIndexOf("/");
                    let origName = cleanPath.substring(slash + 1);
                    let dot = cleanPath.lastIndexOf(".");
                    let ext = (dot !== -1 && dot > slash) ? cleanPath.substring(dot) : "";
                    let dest = wpCopyDir + "/wallpaper" + ext;
                    let histFile = wpCacheDir + "/history.txt";
                    let vid = barWindow.isVideo(cleanPath);
                    let snapshotPath = barWindow.wpSnapshotPath;
                    let monSnapshotPath = barWindow.wpMonitorSnapshotPath;
                    postSwitchTimer.stop();
                    barWindow._pendingPostSwitch = {
                        wpCopyDir: wpCopyDir,
                        cleanPath: cleanPath,
                        wpStatePath: wpStatePath,
                        origName: origName,
                        dest: dest,
                        snapshotPath: snapshotPath,
                        monSnapshotPath: monSnapshotPath,
                        histFile: histFile,
                        vid: vid
                    };

                    barWindow._loadNew(cleanPath, true);
                    // If no transition was queued (e.g. same wallpaper or instant), flush now.
                    if (!barWindow.transitionBusy && barWindow._pendingPostSwitch) {
                        postSwitchTimer.restart();
                    }
                }

                function handleDrop(drop) {
                    let raw = "";
                    if (drop.hasUrls && drop.urls.length > 0) {
                        raw = drop.urls[0].toString();
                    } else if (drop.hasText && drop.text.length > 0) {
                        let lines = drop.text.trim().split("\n");
                        raw = lines[0].trim();
                    }
                    if (!raw) return;

                    let cleanPath = decodeURIComponent(raw.replace(/^file:\/\//, "")).trim();
                    if (!barWindow.isSupportedMedia(cleanPath)) return;

                    let scrW = barWindow.width > 0 ? barWindow.width : (barWindow.screen && barWindow.screen.geometry ? barWindow.screen.geometry.width : 1920);
                    let scrH = barWindow.height > 0 ? barWindow.height : (barWindow.screen && barWindow.screen.geometry ? barWindow.screen.geometry.height : 1080);
                    let normX = scrW > 0 ? Math.max(0.0, Math.min(1.0, drop.x / scrW)) : 0.5;
                    let normY = scrH > 0 ? Math.max(0.0, Math.min(1.0, drop.y / scrH)) : 0.5;

                    barWindow.changeWallpaper(cleanPath, {
                        type: 2,
                        originX: normX,
                        originY: normY
                    });
                }

                NumberAnimation {
                    id: transitionAnim
                    target: barWindow
                    property: "transitionProgress"
                    from: 0.0
                    to: 1.0
                    duration: barWindow.activeDuration
                    easing.type: Easing.InOutCubic
                    onFinished: barWindow.completeTransition()
                }

                FrameAnimation {
                    id: captureWait
                    property int frames: 0
                    onTriggered: {
                        captureWait.frames++;
                        if (captureWait.frames >= 60) barWindow.applyFrozenFrame();
                    }
                }


                Component {
                    id: videoLayerCompA
                    Item {
                        anchors.fill: parent
                        function play() { playerA.play(); }
                        function pause() { playerA.pause(); }
                        function stop() { playerA.stop(); }

                        Timer {
                            id: firstFramePauseA
                            interval: 120
                            repeat: false
                            onTriggered: {
                                if (barWindow.autoPausedByFullscreen || barWindow.pausedByGameMode || barWindow.playbackPaused) {
                                    playerA.pause();
                                }
                            }
                        }

                        MediaPlayer {
                            id: playerA
                            source: barWindow.isVideoA && barWindow.pathA ? "file://" + barWindow.pathA : ""
                            videoOutput: videoOutputA
                            loops: MediaPlayer.Infinite
                            onMediaStatusChanged: {
                                if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) && barWindow.activeLayer === 0 && barWindow.isVideoA) {
                                    playerA.play();
                                    if (barWindow.autoPausedByFullscreen || barWindow.pausedByGameMode || barWindow.playbackPaused) {
                                        firstFramePauseA.restart();
                                    }
                                }
                            }
                        }

                        VideoOutput {
                            id: videoOutputA
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }
                    }
                }

                Component {
                    id: videoLayerCompB
                    Item {
                        anchors.fill: parent
                        function play() { playerB.play(); }
                        function pause() { playerB.pause(); }
                        function stop() { playerB.stop(); }

                        Timer {
                            id: firstFramePauseB
                            interval: 120
                            repeat: false
                            onTriggered: {
                                if (barWindow.autoPausedByFullscreen || barWindow.pausedByGameMode || barWindow.playbackPaused) {
                                    playerB.pause();
                                }
                            }
                        }

                        MediaPlayer {
                            id: playerB
                            source: barWindow.isVideoB && barWindow.pathB ? "file://" + barWindow.pathB : ""
                            videoOutput: videoOutputB
                            loops: MediaPlayer.Infinite
                            onMediaStatusChanged: {
                                if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) && barWindow.activeLayer === 1 && barWindow.isVideoB) {
                                    playerB.play();
                                    if (barWindow.autoPausedByFullscreen || barWindow.pausedByGameMode || barWindow.playbackPaused) {
                                        firstFramePauseB.restart();
                                    }
                                }
                            }
                        }

                        VideoOutput {
                            id: videoOutputB
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectCrop
                        }
                    }
                }

                Item {
                    id: scene
                    anchors.fill: parent
                    clip: true

                    ShaderEffectSource {
                        id: frozenFrame
                        anchors.fill: parent
                        z: 0
                        sourceItem: (barWindow.capturingFrame || barWindow.frozenActive) ? scene : null
                        live: false
                        recursive: true
                        hideSource: false
                        visible: barWindow.capturingFrame || barWindow.frozenActive
                        onScheduledUpdateCompleted: {
                            if (barWindow.capturingFrame) barWindow.applyFrozenFrame();
                        }
                    }

                    ShaderEffect {
                        id: transitionShaderA
                        anchors.fill: parent
                        visible: false
                        layer.enabled: layerA.layer.enabled

                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real progress: barWindow.transitionProgress
                        property real transitionType: barWindow.activeTransitionType
                        property vector2d origin: Qt.vector2d(barWindow.transitionOriginX, barWindow.transitionOriginY)
                        property vector4d params: Qt.vector4d(barWindow.activeTransitionType === 8 ? barWindow.hexSize : (barWindow.wipeIsVertical ? 1.0 : 0.0), barWindow.swipeDirection, barWindow.transitionSeed, 0.0)
                        property color tint: "transparent"

                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/transitions/wallpaper_transition.frag.qsb"
                    }

                    Item {
                        id: layerA
                        width: parent.width
                        height: parent.height

                        readonly property bool isIncoming: barWindow.activeLayer === 0
                        readonly property real p: barWindow.transitionProgress

                        z: isIncoming ? 2 : 1
                        visible: isIncoming || (p < 1.0 && !barWindow.frozenActive)

                        opacity: {
                            if (barWindow.isPreloading && isIncoming) return 0.0;
                            if (barWindow.activeTransitionType !== 0) return 1.0;
                            return isIncoming ? p : 1.0 - p;
                        }

                        layer.enabled: barWindow.activeTransitionType !== 0 && isIncoming && !barWindow.isPreloading && p < 1.0
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: transitionShaderA
                            maskThresholdMin: 0.0
                            maskSpreadAtMin: 0.0
                        }

                        Image {
                            id: imgA
                            anchors.fill: parent
                            // The layer snapshot is rewritten by the live
                            // grab every ~200ms; a load landing mid-write
                            // fails to decode. Retry with a fresh URL until
                            // it lands (source is otherwise stable per
                            // wallpaper, so the error would stick forever).
                            property int retryRev: 0
                            source: barWindow.isVideoA
                                ? (barWindow.snapReadyA ? ("file://" + barWindow.posterPathA + "?rev=" + barWindow.posterRevA + "-" + retryRev) : ("file://" + barWindow.wpMonitorSnapshotPath + "?rev=m" + retryRev))
                                : (barWindow.pathA ? "file://" + barWindow.pathA : "")
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: barWindow.pathA !== ""
                            cache: !barWindow.isVideoA
                            sourceSize.width: Math.ceil((parent.width > 0 ? parent.width : Screen.width) * (Screen.devicePixelRatio || 1))
                            sourceSize.height: Math.ceil((parent.height > 0 ? parent.height : Screen.height) * (Screen.devicePixelRatio || 1))
                            onStatusChanged: {
                                if (barWindow.isPreloading && layerA.isIncoming && !barWindow.isVideoA && (status === Image.Ready || status === Image.Error)) {
                                    barWindow.triggerTransition();
                                }
                            }
                        }

                        Timer {
                            running: imgA.status === Image.Error
                            interval: 650
                            repeat: true
                            onTriggered: imgA.retryRev++
                        }

                        Loader {
                            id: videoLoaderA
                            anchors.fill: parent
                            active: barWindow.isVideoA && barWindow.pathA !== "" && !barWindow.autoPausedByFullscreen && !barWindow.pausedByGameMode && !barWindow.playbackPaused
                            asynchronous: false
                            sourceComponent: videoLayerCompA
                            visible: active
                            onLoaded: {
                                if (item && barWindow.activeLayer === 0 && barWindow.isVideoA && !barWindow.playbackPaused && !barWindow.autoPausedByFullscreen && !barWindow.pausedByGameMode) {
                                    item.play();
                                }
                            }
                        }
                    }

                    ShaderEffect {
                        id: transitionShaderB
                        anchors.fill: parent
                        visible: false
                        layer.enabled: layerB.layer.enabled

                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real progress: barWindow.transitionProgress
                        property real transitionType: barWindow.activeTransitionType
                        property vector2d origin: Qt.vector2d(barWindow.transitionOriginX, barWindow.transitionOriginY)
                        property vector4d params: Qt.vector4d(barWindow.activeTransitionType === 8 ? barWindow.hexSize : (barWindow.wipeIsVertical ? 1.0 : 0.0), barWindow.swipeDirection, barWindow.transitionSeed, 0.0)
                        property color tint: "transparent"

                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/transitions/wallpaper_transition.frag.qsb"
                    }

                    Item {
                        id: layerB
                        width: parent.width
                        height: parent.height

                        readonly property bool isIncoming: barWindow.activeLayer === 1
                        readonly property real p: barWindow.transitionProgress

                        z: isIncoming ? 2 : 1
                        visible: isIncoming || (p < 1.0 && !barWindow.frozenActive)

                        opacity: {
                            if (barWindow.isPreloading && isIncoming) return 0.0;
                            if (barWindow.activeTransitionType !== 0) return 1.0;
                            return isIncoming ? p : 1.0 - p;
                        }

                        layer.enabled: barWindow.activeTransitionType !== 0 && isIncoming && !barWindow.isPreloading && p < 1.0
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: transitionShaderB
                            maskThresholdMin: 0.0
                            maskSpreadAtMin: 0.0
                        }

                        Image {
                            id: imgB
                            anchors.fill: parent
                            property int retryRev: 0
                            source: barWindow.isVideoB
                                ? (barWindow.snapReadyB ? ("file://" + barWindow.posterPathB + "?rev=" + barWindow.posterRevB + "-" + retryRev) : ("file://" + barWindow.wpMonitorSnapshotPath + "?rev=m" + retryRev))
                                : (barWindow.pathB ? "file://" + barWindow.pathB : "")
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            visible: barWindow.pathB !== ""
                            cache: !barWindow.isVideoB
                            sourceSize.width: Math.ceil((parent.width > 0 ? parent.width : Screen.width) * (Screen.devicePixelRatio || 1))
                            sourceSize.height: Math.ceil((parent.height > 0 ? parent.height : Screen.height) * (Screen.devicePixelRatio || 1))
                            onStatusChanged: {
                                if (barWindow.isPreloading && layerB.isIncoming && !barWindow.isVideoB && (status === Image.Ready || status === Image.Error)) {
                                    barWindow.triggerTransition();
                                }
                            }
                        }

                        Timer {
                            running: imgB.status === Image.Error
                            interval: 650
                            repeat: true
                            onTriggered: imgB.retryRev++
                        }

                        Loader {
                            id: videoLoaderB
                            anchors.fill: parent
                            active: barWindow.isVideoB && barWindow.pathB !== "" && !barWindow.autoPausedByFullscreen && !barWindow.pausedByGameMode && !barWindow.playbackPaused
                            asynchronous: false
                            sourceComponent: videoLayerCompB
                            visible: active
                            onLoaded: {
                                if (item && barWindow.activeLayer === 1 && barWindow.isVideoB && !barWindow.playbackPaused && !barWindow.autoPausedByFullscreen && !barWindow.pausedByGameMode) {
                                    item.play();
                                }
                            }
                        }
                    }

                    ShaderEffect {
                        id: paintGlow
                        anchors.fill: parent
                        z: 3
                        visible: (barWindow.activeTransitionType === 4 || barWindow.activeTransitionType === 9) && !barWindow.isPreloading && barWindow.transitionProgress < 1.0

                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real progress: barWindow.transitionProgress
                        property real transitionType: barWindow.activeTransitionType
                        property vector2d origin: Qt.vector2d(barWindow.transitionOriginX, barWindow.transitionOriginY)
                        property vector4d params: Qt.vector4d(barWindow.activeTransitionType === 8 ? barWindow.hexSize : (barWindow.wipeIsVertical ? 1.0 : 0.0), barWindow.swipeDirection, barWindow.transitionSeed, 1.0)
                        property color tint: ThemeBackend.mauve

                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/transitions/wallpaper_transition.frag.qsb"
                    }
                }

                readonly property string _glyphSubjectKey: {
                    const src = String(Wallpaper.glyphSettings.source ?? "wallpaper");
                    const wd = String(Wallpaper.glyphSettings.word ?? "");
                    return src + "|" + barWindow.currentWallpaperPath + "|" + wd;
                }
                property string _lastGlyphSubjectKey: ""
                on_GlyphSubjectKeyChanged: {
                    if (Wallpaper.glyphsMode && glyphsLoader.item && _glyphSubjectKey !== _lastGlyphSubjectKey) {
                        _lastGlyphSubjectKey = _glyphSubjectKey;
                        glyphsLoader.item.appear();
                    }
                }

                Loader {
                    id: glyphsLoader
                    anchors.fill: parent
                    z: 5
                    active: Wallpaper.glyphsMode
                    source: Qt.resolvedUrl("glyphs/GlyphArt.qml")
                    onLoaded: {
                        if (!item) return;
                        item.picture = scene;
                        item.hidePicture = true;
                        item.cached = true;
                        item.fontFamily = Qt.binding(() => ThemeBackend.fontFamily || "monospace");
                        item.animated = Qt.binding(() => Boolean(barWindow.liveVideoPlayingA || barWindow.liveVideoPlayingB || /\.(gif|apng)$/i.test(barWindow.currentWallpaperPath)));
                        item.live = Qt.binding(() => {
                            if (barWindow.playbackPaused || barWindow.pausedByGameMode || barWindow.niriHasFullscreen)
                                return false;
                            if (barWindow.autoPausedByFullscreen && Boolean(barWindow.liveVideoPlayingA || barWindow.liveVideoPlayingB))
                                return false;
                            return true;
                        });
                        item.source = Qt.binding(() => {
                            let chosen = String(Wallpaper.glyphSettings.source ?? "wallpaper");
                            return chosen === "wallpaper" ? "picture" : chosen;
                        });
                        item.word = Qt.binding(() => String(Wallpaper.glyphSettings.word ?? ""));
                        item.settings = Qt.binding(() => Glyphs.settings(key => {
                            const stored = Wallpaper.glyphSettings[key];
                            if (stored !== undefined && stored !== null) return stored;
                            if (key === "intro") return "type";
                            if (key === "speed") return 50;
                            if (key === "sway") return false;
                            return undefined;
                        }));
                        item.theme = Qt.binding(() => [
                            Qt.darker(ThemeBackend.mauve, 2.2),
                            ThemeBackend.mauve,
                            Qt.lighter(ThemeBackend.mauve, 1.7),
                            ThemeBackend.text
                        ]);
                        barWindow._lastGlyphSubjectKey = barWindow._glyphSubjectKey;
                        Qt.callLater(() => {
                            if (glyphsLoader.item && typeof glyphsLoader.item.appear === "function") {
                                glyphsLoader.item.appear();
                            }
                        });
                    }
                }

                Connections {
                    target: Wallpaper
                    function onGlyphSettingsChanged() {
                        if (glyphsLoader.item && typeof glyphsLoader.item.redraw === "function") {
                            glyphsLoader.item.redraw();
                        }
                    }
                    function onGlyphSettingsWritten() {
                        if (glyphsLoader.item && typeof glyphsLoader.item.redraw === "function") {
                            glyphsLoader.item.redraw();
                        }
                    }
                }

                DropArea {
                    anchors.fill: parent

                    onEntered: drag => {
                        if (drag.hasUrls || drag.hasText) {
                            if (typeof drag.acceptProposedAction === "function") {
                                drag.acceptProposedAction();
                            } else if (typeof drag.accept === "function") {
                                drag.accept();
                            }
                            drag.accepted = true;
                        }
                    }

                    onDropped: drop => {
                        barWindow.handleDrop(drop);
                        if (typeof drop.acceptProposedAction === "function") {
                            drop.acceptProposedAction();
                        } else if (typeof drop.accept === "function") {
                            drop.accept();
                        }
                        drop.accepted = true;
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton | Qt.LeftButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                if (Wallpaper.glyphsMode && (mouse.modifiers & Qt.ShiftModifier)) {
                                    Wallpaper.glyphPanelToggleRequested();
                                } else {
                                    DesktopMenuController.toggle(barWindow.screen, mouse.x, mouse.y, "desktop");
                                }
                            } else {
                                DesktopMenuController.hide();
                            }
                        }
                    }
                }

                // Dedicated Niri overview backdrop surface (place-within-backdrop true in 80-layer-rules.kdl).
                // Keeps wallpaper-bg clickable for desktop right-click while auto-updating Overview on every wallpaper change.
                Loader {
                    id: niriBackdropLoader
                    active: Compositor.name === "niri"
                    sourceComponent: Component {
                        PanelWindow {
                            id: backdropWin
                            screen: barWindow.screen
                            WlrLayershell.namespace: "wallpaper-backdrop"
                            WlrLayershell.layer: WlrLayer.Background
                            focusable: false
                            exclusionMode: ExclusionMode.Ignore
                            color: "#0a0a0f"
                            anchors { top: true; bottom: true; left: true; right: true }

                            readonly property string activePath: barWindow.activeLayer === 0 ? barWindow.pathA : barWindow.pathB
                            readonly property bool activeIsVideo: barWindow.activeLayer === 0 ? barWindow.isVideoA : barWindow.isVideoB
                            readonly property bool activeSnapReady: barWindow.activeLayer === 0 ? barWindow.snapReadyA : barWindow.snapReadyB
                            // Poster rev, not the per-grab snapRev: the
                            // backdrop is a blurred still, it must not
                            // re-decode/re-blur on every live frame.
                            readonly property int activeSnapRev: barWindow.activeLayer === 0 ? barWindow.posterRevA : barWindow.posterRevB
                            readonly property string activeSnapPath: barWindow.activeLayer === 0 ? barWindow.posterPathA : barWindow.posterPathB

                            Image {
                                id: backdropImg
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: false
                                smooth: true
                                visible: false
                                // Retry on decode error: the snapshot file is
                                // rewritten every live grab, and a load
                                // landing mid-write fails ("Unable to read
                                // image data") leaving the overview backdrop
                                // black forever since the URL never changes.
                                property int retryRev: 0
                                sourceSize.width: parent.width > 0 ? Math.max(1, Math.round(parent.width / 2)) : 0
                                sourceSize.height: parent.height > 0 ? Math.max(1, Math.round(parent.height / 2)) : 0
                                source: backdropWin.activeIsVideo
                                    ? (backdropWin.activeSnapReady ? ("file://" + backdropWin.activeSnapPath + "?rev=" + backdropWin.activeSnapRev + "-" + retryRev) : ("file://" + barWindow.wpMonitorSnapshotPath + "?rev=m" + retryRev))
                                    : (backdropWin.activePath ? ("file://" + backdropWin.activePath) : "")
                            }

                            Timer {
                                running: backdropImg.status === Image.Error
                                interval: 650
                                repeat: true
                                onTriggered: backdropImg.retryRev++
                            }

                            MultiEffect {
                                anchors.fill: parent
                                source: backdropImg
                                blurEnabled: true
                                blur: 0.35
                                blurMax: 24
                                blurMultiplier: 1.0
                                autoPaddingEnabled: false
                            }

                            Rectangle {
                                anchors.fill: parent
                                color: Qt.rgba(0.04, 0.04, 0.07, 0.22)
                            }
                        }
                    }
                }
            }
        }
    }
}
