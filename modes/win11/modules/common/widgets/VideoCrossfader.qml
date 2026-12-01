pragma ComponentBehavior: Bound

import qs.modules.common
import qs.services
import QtQuick
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Io

/**
 * Two-slot video player that crossfades between sources.
 *
 * A single player bound straight to a path tears down its pipeline on every
 * change, so the surface goes black while the new file loads and then pops in.
 * This keeps the outgoing video playing until the incoming one has actually
 * decoded a frame, then fades between them.
 *
 * Uses explicit MediaPlayer + VideoOutput pairs rather than the Video
 * convenience type, which does not expose the status change signals this needs.
 */
Item {
    id: root

    property string source: ""
    // Decoded no taller than this in device pixels; -1 follows the item's own height, 0 plays the file as it is.
    property int decodeHeight: -1
    readonly property int _decodeHeight: root.decodeHeight >= 0 ? root.decodeHeight
        : Math.ceil(root.height * (root.Window.window?.devicePixelRatio ?? 1))
    // Decoded no faster than this; 0 keeps the copy's own rate.
    property int decodeFps: 0
    // On, `frameShown()` comes with every frame the shown slot gets, for a reader that keeps pace with the video.
    property bool reportFrames: false
    signal frameShown()
    // Play the video file directly like Serpantinum's WallpaperEngine (no blocking ffmpeg transcode).
    readonly property string playbackSource: root.source ? root.source : ""
    property int fillMode: VideoOutput.PreserveAspectCrop
    property bool shouldPlay: true
    property bool enableTransitions: true
    property int transitionBaseDuration: 800

    readonly property int effectiveDuration: (root.enableTransitions && Appearance.animationsEnabled)
        ? Appearance.calcEffectiveDuration(root.transitionBaseDuration) : 0

    // Native MediaPlayer.Infinite loops in a single decoder with zero dual-decoder stutter.
    property bool seamlessLoop: false
    readonly property int loopBlend: Appearance.animationsEnabled ? 1100 : 0
    property bool _relapping: false
    readonly property int _fade: root._relapping ? root.loopBlend : root.effectiveDuration
    // While frames are reported and it plays, the blend steps with the shown slot's frames: an opacity animation ran
    // at the display's rate (75 frames a second for every loop's blend) under glyphs that read it fifteen times a second.
    readonly property bool _paced: root.reportFrames && root.shouldPlay && Appearance.animationsEnabled
    property real _blend: 1
    property double _swapAt: 0

    property int activeSlot: 0
    property string _loadingSource: ""
    property bool _slotAHasFrame: false
    property bool _slotBHasFrame: false
    readonly property bool hasFrame: root.activeSlot === 0
        ? root._slotAHasFrame : root._slotBHasFrame

    // Serpantinum shared wallpaper_transition.frag.qsb support
    readonly property bool _serpEnabled: root.enableTransitions && Appearance.animationsEnabled
        && (Config.options?.background?.transition?.type ?? "") === "serpantinum"
    readonly property var _serpTransitionIds: ["fade", "wipe", "circle", "swipe", "paint", "wave", "blinds", "clock", "hex", "ink"]
    readonly property var _serpSwipeDirections: ["left", "right", "top", "bottom", "top_left", "top_right", "bottom_left", "bottom_right"]
    readonly property var _serpDefaultSettings: ({
        "mode": "random",
        "pool": ["fade", "wipe", "circle", "swipe", "paint", "wave", "blinds", "clock", "hex", "ink"],
        "effects": {
            "fade": { "duration": 1000 },
            "wipe": { "duration": 1600, "orientation": "random" },
            "circle": { "duration": 1600, "origin": "random" },
            "swipe": { "duration": 1600, "direction": "random" },
            "paint": { "duration": 2400 },
            "wave": { "duration": 1800, "direction": "random" },
            "blinds": { "duration": 1600, "orientation": "random" },
            "clock": { "duration": 1800, "origin": "center" },
            "hex": { "duration": 2000, "size": 80 },
            "ink": { "duration": 3000 }
        }
    })
    property var _serpRawSettings: ({})
    property bool _serpTransitioning: false
    property real _serpProgress: 1.0
    property int _serpTransitionType: 0
    property int _serpDuration: 1600
    property bool _serpWipeVertical: false
    property int _serpSwipeDirection: 0
    property real _serpHexSize: 80.0
    property real _serpOriginX: 0.5
    property real _serpOriginY: 0.5
    property real _serpSeed: 0.0

    FileView {
        id: serpSettingsFile
        path: (Quickshell.env("HOME") || "") + "/.config/serpantinum/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text())
                if (parsed && typeof parsed.wallpaperTransition === "object")
                    root._serpRawSettings = parsed.wallpaperTransition
            } catch (e) {}
        }
    }

    function _resolveSerpTransition(): void {
        const d = root._serpDefaultSettings
        const s = (root._serpRawSettings && typeof root._serpRawSettings === "object") ? root._serpRawSettings : {}
        const effects = {}
        for (let i = 0; i < root._serpTransitionIds.length; i++) {
            const id = root._serpTransitionIds[i]
            effects[id] = Object.assign({}, d.effects[id], (s.effects && typeof s.effects[id] === "object") ? s.effects[id] : {})
        }
        const single = s.mode === "single" && root._serpTransitionIds.indexOf(s.type) !== -1
        let pool = single ? [s.type] : (Array.isArray(s.pool) ? s.pool.filter(id => root._serpTransitionIds.indexOf(id) !== -1) : d.pool.slice())
        if (pool.length === 0) pool = d.pool.slice()
        const mode = single ? "custom" : ((s.mode === "random" || s.mode === "custom") ? s.mode : d.mode)
        const candidates = mode === "custom" ? pool : root._serpTransitionIds
        const chosenId = candidates[Math.floor(Math.random() * candidates.length)]
        const fx = effects[chosenId] || d.effects[chosenId]
        const duration = Number(fx.duration)
        const dirIdx = root._serpSwipeDirections.indexOf(fx.direction)
        const hexSize = Number(fx.size)

        root._serpTransitionType = Math.max(0, root._serpTransitionIds.indexOf(chosenId))
        root._serpDuration = isNaN(duration) ? d.effects[chosenId].duration : Math.max(100, Math.min(10000, Math.round(duration)))
        root._serpWipeVertical = fx.orientation === "vertical" || (fx.orientation !== "horizontal" && Math.random() < 0.5)
        root._serpSwipeDirection = dirIdx >= 0 ? dirIdx : Math.floor(Math.random() * root._serpSwipeDirections.length)
        root._serpHexSize = isNaN(hexSize) ? d.effects.hex.size : Math.max(20, Math.min(240, Math.round(hexSize)))
        root._serpSeed = Math.random() * 100.0
        if (fx.origin === "center") {
            root._serpOriginX = 0.5
            root._serpOriginY = 0.5
        } else {
            root._serpOriginX = 0.15 + Math.random() * 0.70
            root._serpOriginY = 0.15 + Math.random() * 0.70
        }
    }

    function _startSerpTransition(): void {
        if (!root._serpEnabled) return
        serpAnim.stop()
        root._resolveSerpTransition()
        root._serpProgress = 0.0
        root._serpTransitioning = true
        serpAnim.restart()
    }

    NumberAnimation {
        id: serpAnim
        target: root
        property: "_serpProgress"
        from: 0.0
        to: 1.0
        duration: root._serpDuration
        easing.type: Easing.InOutCubic
        onFinished: {
            root._serpTransitioning = false
            root._serpProgress = 1.0
        }
    }

    function _normalized(path: string): string {
        const value = String(path ?? "")
        if (!value) return ""
        return value.startsWith("file://") ? value : ("file://" + value)
    }

    function _activePlayer(): var { return root.activeSlot === 0 ? playerA : playerB }
    function _inactivePlayer(): var { return root.activeSlot === 0 ? playerB : playerA }

    // Deferred: on creation the decode height settles a moment after the source (0, "play the file", then the
    // real height), and applying each step opened the full video only to cancel it ("Immediate exit requested",
    // "moov atom not found" on every start). One turn later it runs once with the settled value. A timer dies with
    // the player; a Qt.callLater outlived it when a short-lived view (the session screen) closed and threw a TypeError.
    onPlaybackSourceChanged: applySource.restart()
    Component.onCompleted: applySource.restart()
    onShouldPlayChanged: {
        root._syncPlayback()
        if (!root.shouldPlay && root.reportFrames) {
            root.frameShown()
        }
    }

    Timer {
        id: applySource
        interval: 0
        onTriggered: root._applySource()
    }

    // An in-flight load must be abandoned whenever the requested source changes,
    // or it will finish later and swap the surface to a wallpaper nobody asked
    // for. Applying a previewed video hit exactly that: clearing the preview
    // briefly restored the old path, which started loading, and the apply then
    // matched the active slot and returned without cancelling it.
    function _cancelPendingLoad(): void {
        if (!root._loadingSource) return
        const pending = root._inactivePlayer()
        if (String(pending.source) === root._loadingSource)
            pending.source = ""
        root._loadingSource = ""
    }

    function _applySource(): void {
        const next = root._normalized(root.playbackSource)
        root._relapping = false
        if (!next) {
            root._cancelPendingLoad()
            playerA.source = ""
            playerB.source = ""
            return
        }

        const active = root._activePlayer()

        // Already showing it: drop any pending load rather than letting it land.
        if (next === String(active.source) && String(active.source) !== "") {
            root._cancelPendingLoad()
            root._syncPlayback()
            return
        }

        // No transition wanted, or nothing to fade from: use the visible slot
        // directly and never hold a second decoder.
        if (!String(active.source) || root.effectiveDuration <= 0) {
            root._cancelPendingLoad()
            active.source = next
            root._syncPlayback()
            return
        }

        // Load into the hidden slot; the swap waits for a decoded frame so the
        // fade never reveals a black or half-buffered surface.
        root._cancelPendingLoad()
        root._loadingSource = next
        root._inactivePlayer().source = next
        root._syncPlayback()
    }

    // The end is near: the same file opens in the hidden slot, and the usual swap blends into it.
    function _relap(): void {
        const active = root._activePlayer()
        if (root._loadingSource || !String(active.source)) return
        root._relapping = true
        root._loadingSource = String(active.source)
        root._inactivePlayer().source = root._loadingSource
        root._syncPlayback()
    }

    // Two looks a second at where the film is, only while it plays; the lead covers opening the file.
    Timer {
        interval: 500
        repeat: true
        running: root.seamlessLoop && root.shouldPlay && root.loopBlend > 0 && root.hasFrame && root.visible
        onTriggered: {
            const active = root._activePlayer()
            if (active.duration < 6000 || root._loadingSource || cleanupTimer.running) return
            if (active.duration - active.position <= root.loopBlend + 900) root._relap()
        }
    }

    // Called by a slot once it can actually show a frame.
    function _slotReady(slotIndex: int, slotSource: string): void {
        if (!root._loadingSource || String(slotSource) !== root._loadingSource)
            return
        if (slotIndex === root.activeSlot)
            return
        warmUpTimer.stop()
        root._loadingSource = ""
        root._swapAt = Date.now()
        root._blend = root._fade > 0 ? 0 : 1
        root.activeSlot = slotIndex
        if (root._serpEnabled)
            root._startSerpTransition()
        root._syncPlayback()
        cleanupTimer.restart()
    }

    function _handleFrame(slotIndex: int, player: var): void {
        const wasFirstFrame = (slotIndex === 0) ? !root._slotAHasFrame : !root._slotBHasFrame
        if (slotIndex === 0)
            root._slotAHasFrame = true
        else
            root._slotBHasFrame = true

        if (root._loadingSource && String(player.source) === root._loadingSource && slotIndex !== root.activeSlot) {
            root._slotReady(slotIndex, player.source)
        } else if (wasFirstFrame && slotIndex === root.activeSlot && root._serpEnabled && !root._serpTransitioning) {
            root._startSerpTransition()
        }

        // A paused wallpaper still needs one decoded frame. Prime the pipeline,
        // then stop on that first frame instead of leaving a black surface.
        if (!root.shouldPlay) {
            player.pause()
            if (player.seekable && player.position !== 0)
                player.position = 0
            if (root.reportFrames)
                root.frameShown()
        }
    }

    function _syncPlayback(): void {
        // The outgoing slot keeps playing through the fade. When playback is
        // suspended, a slot without a frame is briefly played only to prime it.
        for (const player of [playerA, playerB]) {
            if (!String(player.source)) continue
            const hasFrame = player === playerA
                ? root._slotAHasFrame : root._slotBHasFrame
            // Pause in place: a covered wallpaper resumes where it was, not from the start.
            if (root.shouldPlay || !hasFrame)
                player.play()
            else
                player.pause()
        }
    }

    // Fallback in case a loaded video hasn't fired videoSink.onVideoFrameChanged yet.
    Timer {
        id: warmUpTimer
        interval: 300
        repeat: false
        onTriggered: {
            if (!root._loadingSource) return
            const inactiveIndex = root.activeSlot === 0 ? 1 : 0
            const inactivePlayer = root._inactivePlayer()
            if (String(inactivePlayer.source) === root._loadingSource)
                root._handleFrame(inactiveIndex, inactivePlayer)
        }
    }

    // Release the slot that finished fading out so it stops decoding.
    Timer {
        id: cleanupTimer
        interval: Math.max(root._serpEnabled ? root._serpDuration : root._fade, 1) + 120
        onTriggered: {
            const stale = root._inactivePlayer()
            if (root._loadingSource && String(stale.source) === root._loadingSource)
                return
            root._blend = 1
            stale.stop()
            stale.source = ""
            root._relapping = false
        }
    }

    ShaderEffect {
        id: serpVideoShader
        anchors.fill: parent
        visible: false
        layer.enabled: root._serpTransitioning && root._serpTransitionType !== 0

        property vector2d itemSize: Qt.vector2d(width, height)
        property real progress: Math.max(0, Math.min(1, root._serpProgress))
        property real transitionType: root._serpTransitionType
        property vector2d origin: Qt.vector2d(root._serpOriginX, root._serpOriginY)
        property vector4d params: Qt.vector4d(
            root._serpTransitionType === 8 ? root._serpHexSize : (root._serpWipeVertical ? 1.0 : 0.0),
            root._serpSwipeDirection,
            root._serpSeed,
            0.0
        )
        property color tint: "transparent"

        fragmentShader: Qt.resolvedUrl("wallpaperTransitions/serpantinum.frag.qsb")
    }

    VideoOutput {
        id: outputA
        anchors.fill: parent
        fillMode: root.fillMode
        z: root.activeSlot === 0 ? 2 : 1
        visible: opacity > 0 || (root._loadingSource !== "" && root.activeSlot !== 0)
        opacity: {
            if (root._serpTransitioning) {
                if (root._serpTransitionType !== 0)
                    return (root.activeSlot === 0 || String(playerA.source) !== "") ? 1 : 0
                return root.activeSlot === 0 ? root._serpProgress : (1 - root._serpProgress)
            }
            if (root.activeSlot === 0)
                return root._paced ? root._blend : 1
            return (root._loadingSource !== "" && String(playerA.source) === root._loadingSource) ? 0.001 : (root._paced ? 1 - root._blend : 0)
        }
        Behavior on opacity {
            enabled: Appearance.animationsEnabled && !root._paced && !root._serpEnabled
            NumberAnimation {
                duration: root._fade
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.animationCurves.standard
            }
        }
        layer.enabled: root._serpTransitioning && root._serpTransitionType !== 0 && root.activeSlot === 0
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: serpVideoShader
            maskThresholdMin: 0.0
            maskSpreadAtMin: 0.0
        }
    }

    VideoOutput {
        id: outputB
        anchors.fill: parent
        fillMode: root.fillMode
        z: root.activeSlot === 1 ? 2 : 1
        visible: opacity > 0 || (root._loadingSource !== "" && root.activeSlot !== 1)
        opacity: {
            if (root._serpTransitioning) {
                if (root._serpTransitionType !== 0)
                    return (root.activeSlot === 1 || String(playerB.source) !== "") ? 1 : 0
                return root.activeSlot === 1 ? root._serpProgress : (1 - root._serpProgress)
            }
            if (root.activeSlot === 1)
                return root._paced ? root._blend : 1
            return (root._loadingSource !== "" && String(playerB.source) === root._loadingSource) ? 0.001 : (root._paced ? 1 - root._blend : 0)
        }
        Behavior on opacity {
            enabled: Appearance.animationsEnabled && !root._paced && !root._serpEnabled
            NumberAnimation {
                duration: root._fade
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Appearance.animationCurves.standard
            }
        }
        layer.enabled: root._serpTransitioning && root._serpTransitionType !== 0 && root.activeSlot === 1
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: serpVideoShader
            maskThresholdMin: 0.0
            maskSpreadAtMin: 0.0
        }
    }

    ShaderEffect {
        id: serpVideoGlow
        anchors.fill: parent
        z: 3
        visible: root._serpTransitioning && (root._serpTransitionType === 4 || root._serpTransitionType === 9)

        property vector2d itemSize: Qt.vector2d(width, height)
        property real progress: Math.max(0, Math.min(1, root._serpProgress))
        property real transitionType: root._serpTransitionType
        property vector2d origin: Qt.vector2d(root._serpOriginX, root._serpOriginY)
        property vector4d params: Qt.vector4d(
            root._serpTransitionType === 8 ? root._serpHexSize : (root._serpWipeVertical ? 1.0 : 0.0),
            root._serpSwipeDirection,
            root._serpSeed,
            1.0
        )
        property color tint: Appearance.colors?.colPrimary ?? "#cba6f7"

        fragmentShader: Qt.resolvedUrl("wallpaperTransitions/serpantinum.frag.qsb")
    }

    Connections {
        target: outputA.videoSink
        enabled: !root._slotAHasFrame
        function onVideoFrameChanged(): void {
            const size = outputA.videoSink.videoSize
            if (size.width > 0 && size.height > 0)
                root._handleFrame(0, playerA)
        }
    }

    Connections {
        target: outputB.videoSink
        enabled: !root._slotBHasFrame
        function onVideoFrameChanged(): void {
            const size = outputB.videoSink.videoSize
            if (size.width > 0 && size.height > 0)
                root._handleFrame(1, playerB)
        }
    }

    Connections {
        target: root.activeSlot === 0 ? outputA.videoSink : outputB.videoSink
        enabled: root.reportFrames
        function onVideoFrameChanged(): void {
            if (root._blend < 1)
                root._blend = Math.min(1, (Date.now() - root._swapAt) / Math.max(1, root._fade))
            root.frameShown()
        }
    }

    // No audioOutput is assigned, so wallpapers stay silent.
    MediaPlayer {
        id: playerA
        videoOutput: outputA
        loops: MediaPlayer.Infinite
        onSourceChanged: {
            root._slotAHasFrame = false
            root._syncPlayback()
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) {
                if (root.shouldPlay || !root._slotAHasFrame)
                    playerA.play()
                if (root._loadingSource && String(playerA.source) === root._loadingSource && root.activeSlot !== 0)
                    warmUpTimer.restart()
            }
        }
    }

    MediaPlayer {
        id: playerB
        videoOutput: outputB
        loops: MediaPlayer.Infinite
        onSourceChanged: {
            root._slotBHasFrame = false
            root._syncPlayback()
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) {
                if (root.shouldPlay || !root._slotBHasFrame)
                    playerB.play()
                if (root._loadingSource && String(playerB.source) === root._loadingSource && root.activeSlot !== 1)
                    warmUpTimer.restart()
            }
        }
    }
}
