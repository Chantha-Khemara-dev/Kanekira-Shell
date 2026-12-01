pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import "../"

Singleton {
    id: root

    readonly property list<var> availableWidgets: [
        { identifier: "recorder", materialSymbol: "screen_record", title: "Recorder", group: 0 },
        { identifier: "volumeMixer", materialSymbol: "volume_up", title: "Volume mixer", group: 0 },
        { identifier: "discord", materialSymbol: "forum", title: "Discord", group: 0 },
        { identifier: "controllerTest", materialSymbol: "sports_esports", title: "Controller test", group: 0 },
        { identifier: "gamePerformance", materialSymbol: "monitor_heart", title: "Game performance", group: 1 },
        { identifier: "resources", materialSymbol: "browse_activity", title: "Resources", group: 1 },
        { identifier: "network", materialSymbol: "network_ping", title: "Network", group: 1 },
        { identifier: "fpsLimiter", materialSymbol: "speed", title: "FPS limiter", group: 1 },
        { identifier: "crosshair", materialSymbol: "point_scan", title: "Crosshair", group: 1 },
        { identifier: "notes", materialSymbol: "note_stack", title: "Notes", group: 2 },
        { identifier: "floatingImage", materialSymbol: "imagesmode", title: "Floating image", group: 2 },
        { identifier: "notifications", materialSymbol: "notifications", title: "Notifications", group: 2 },
        { identifier: "clock", materialSymbol: "schedule", title: "Clock", group: 3 },
        { identifier: "timer", materialSymbol: "timer", title: "Timer", group: 3 }
    ]

    function info(identifier: string): var {
        return root.availableWidgets.find(w => w.identifier === identifier) ?? null;
    }

    readonly property string statePath: Caching.getStateDir("") + "/overlay_state.json"
    property bool stateLoaded: false
    property list<string> openIds: []
    property var widgetStates: ({})
    property string _lastWritten: ""

    function _defaultEntry(identifier: string): var {
        const base = { x: -1, y: -1, width: 0, height: 0, pinned: false, clickthrough: true, background: -1 };
        if (identifier === "gamePerformance") base.detailed = false;
        if (identifier === "resources" || identifier === "volumeMixer" || identifier === "timer" || identifier === "controllerTest") base.tabIndex = 0;
        return base;
    }

    function entry(identifier: string): var {
        const cur = root.widgetStates[identifier];
        if (cur && typeof cur === "object") return cur;
        return root._defaultEntry(identifier);
    }

    function setEntryProp(identifier: string, key: string, value: var): void {
        const nextAll = Object.assign({}, root.widgetStates);
        const cur = Object.assign({}, root.entry(identifier));
        cur[key] = value;
        nextAll[identifier] = cur;
        root.widgetStates = nextAll;
        root.scheduleSave();
    }

    function updateEntryProps(identifier: string, patch: var): void {
        const nextAll = Object.assign({}, root.widgetStates);
        const cur = Object.assign({}, root.entry(identifier), patch);
        nextAll[identifier] = cur;
        root.widgetStates = nextAll;
        root.scheduleSave();
    }

    function isOpen(identifier: string): bool {
        return root.openIds.includes(identifier);
    }

    function setOpen(identifier: string, open: bool): void {
        const has = root.openIds.includes(identifier);
        if (open && !has) {
            if (!root.widgetStates[identifier]) {
                const nextAll = Object.assign({}, root.widgetStates);
                nextAll[identifier] = root._defaultEntry(identifier);
                root.widgetStates = nextAll;
            }
            root.openIds = root.openIds.concat([identifier]);
            root.raise(identifier);
            root.scheduleSave();
        } else if (!open && has) {
            root.openIds = root.openIds.filter(id => id !== identifier);
            root.scheduleSave();
        }
    }

    function toggle(identifier: string): void {
        const tool = root.tools[identifier];
        if (tool && root.isOpen(identifier))
            tool.dismiss();
        else
            root.setOpen(identifier, !root.isOpen(identifier));
    }

    readonly property bool hasSavedPins: root.openIds.some(id => root.widgetStates[id]?.pinned === true)
    readonly property bool hasPinnedWidgets: root.pinnedWidgetIdentifiers.length > 0
    readonly property bool nativeDialogOpen: Object.keys(root._nativeDialogs).length > 0
    readonly property bool wanted: OverlayController.isVisible || root.closing || root.hasSavedPins || root.hasPinnedWidgets || root.nativeDialogOpen

    property bool closing: false
    property real openedAt: 0
    function justOpened(): bool { return Date.now() - root.openedAt < 400; }
    readonly property bool benchOpen: OverlayController.isVisible
    onBenchOpenChanged: {
        if (root.benchOpen) {
            root.openedAt = Date.now();
            root.closing = false;
            closeTimer.stop();
        } else {
            root.closing = true;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: OverlayLook.closeDuration + 40
        onTriggered: {
            root.closing = false;
            if (root._pending.length > 0) {
                Quickshell.execDetached(root._pending);
                root._pending = [];
                if (root._check) {
                    RecordingState.checkRecording();
                    quickRecCheck.restart();
                }
            }
        }
    }

    Timer {
        id: quickRecCheck
        interval: 400
        repeat: true
        property int left: 8
        onTriggered: {
            RecordingState.checkRecording();
            left--;
            if (RecordingState.isRecording || left <= 0) {
                left = 8;
                stop();
            }
        }
    }

    property list<string> pinnedWidgetIdentifiers: []
    property list<var> clickableWidgets: []
    property var _nativeDialogs: ({})

    function setNativeDialogVisible(dialogKey: string, visible: bool): void {
        const key = String(dialogKey ?? "").trim();
        if (!key) return;
        const next = Object.assign({}, root._nativeDialogs);
        if (visible) next[key] = true;
        else delete next[key];
        root._nativeDialogs = next;
    }

    function pin(identifier: string, shouldPin: bool): void {
        if (shouldPin) {
            if (!root.pinnedWidgetIdentifiers.includes(identifier))
                root.pinnedWidgetIdentifiers = root.pinnedWidgetIdentifiers.concat([identifier]);
        } else {
            root.pinnedWidgetIdentifiers = root.pinnedWidgetIdentifiers.filter(id => id !== identifier);
        }
    }

    function registerClickableWidget(widget: var, clickable: bool): void {
        if (clickable) {
            if (!root.clickableWidgets.includes(widget))
                root.clickableWidgets = root.clickableWidgets.concat([widget]);
        } else {
            root.clickableWidgets = root.clickableWidgets.filter(w => w !== widget);
        }
    }

    property var stack: ({})
    property int _top: 1
    function raise(identifier: string): void {
        if (root.stack[identifier] === root._top) return;
        root._top += 1;
        const next = Object.assign({}, root.stack);
        next[identifier] = root._top;
        root.stack = next;
    }

    property var tools: ({})
    function registerTool(identifier: string, item: var): void {
        const next = Object.assign({}, root.tools);
        next[identifier] = item;
        root.tools = next;
    }
    function unregisterTool(identifier: string, item: var): bool {
        if (root.tools[identifier] !== item) return false;
        const next = Object.assign({}, root.tools);
        delete next[identifier];
        root.tools = next;
        return true;
    }

    function plates(except: string): var {
        const out = [];
        for (const id of Object.keys(root.tools)) {
            const t = root.tools[id];
            if (id === except || !t || !t.visible || t.dismissing) continue;
            out.push({ x: t.plateX, y: t.plateY, w: t.plateW, h: t.plateH });
        }
        return out;
    }

    property real guideX: -1
    property real guideY: -1
    property real barTopInset: 0
    property real barBottomInset: 0
    property real barLeftInset: 0
    property real barRightInset: 0
    property real deskTop: 96
    property real deskBottom: 24
    property real deskLeft: 24
    property real deskRight: 24

    readonly property bool avoidBar: Config.getSetting("overlay.avoidBar", true) !== false
    readonly property string taskbarPosition: String(Config.getSetting("overlay.taskbarPosition", "top")) === "bottom" ? "bottom" : "top"
    readonly property real barGap: {
        const n = Number(Config.getSetting("overlay.barGap", 12));
        return isFinite(n) ? Math.max(0, Math.min(48, n)) : 12;
    }

    function findSpot(w: real, h: real, taken: var, spanW: real, spanH: real): var {
        const edge = 24;
        const gap = 16;
        const left = Math.max(edge, root.deskLeft);
        const right = Math.max(edge, root.deskRight);
        const top = Math.max(edge, root.deskTop);
        const bottom = Math.max(edge, root.deskBottom);
        const hits = (x, y) => taken.find(r => x < r.x + r.w + gap && x + w + gap > r.x && y < r.y + r.h + gap && y + h + gap > r.y);
        for (let k = 0; k * 8 <= spanW / 2; k++) {
            const columns = [left + k * 8, spanW - right - w - k * 8];
            for (const x of columns) {
                if (x < left || x + w > spanW - right) continue;
                let y = top;
                while (y + h <= spanH - bottom) {
                    const r = hits(x, y);
                    if (!r) return { x: Math.round(x), y: Math.round(y) };
                    y = r.y + r.h + gap;
                }
            }
        }
        const maxX = Math.max(left, spanW - right - w);
        const maxY = Math.max(top, spanH - bottom - h);
        const xs = [left, maxX].concat(taken.map(r => r.x + r.w + gap), taken.map(r => r.x - gap - w));
        const ys = [top, maxY].concat(taken.map(r => r.y + r.h + gap), taken.map(r => r.y - gap - h));
        const covered = (x, y) => taken.reduce((sum, r) => sum
            + Math.max(0, Math.min(x + w, r.x + r.w) - Math.max(x, r.x)) * Math.max(0, Math.min(y + h, r.y + r.h) - Math.max(y, r.y)), 0);
        let best = null;
        for (const x0 of xs) {
            const x = Math.max(left, Math.min(x0, maxX));
            for (const y0 of ys) {
                const y = Math.max(top, Math.min(y0, maxY));
                const c = covered(x, y);
                if (!best || c < best.c || (c === best.c && y < best.y)) best = { x: x, y: y, c: c };
            }
        }
        return best ? { x: Math.round(best.x), y: Math.round(best.y) }
            : { x: Math.round(Math.max(left, (spanW - w) / 2)), y: Math.round(Math.max(top, (spanH - h) / 2)) };
    }

    function arrange(): void {
        const taken = [];
        const live = root.availableWidgets.map(info => root.tools[info.identifier]).filter(t => t && !t.dismissing);
        for (const t of live.filter(t => t.showCenterButton)) {
            if (typeof t.center === "function") t.center();
            taken.push({ x: t.canvasW / 2 - t.padding - t.contentW / 2, y: t.canvasH / 2 - t.headerHeight - t.contentH / 2, w: t.plateW, h: t.plateH });
        }
        const rest = live.filter(t => !t.showCenterButton).sort((a, b) => b.plateW * b.plateH - a.plateW * a.plateH);
        for (const t of rest) {
            const spot = root.findSpot(t.plateW, t.plateH, taken, t.canvasW, t.canvasH);
            if (typeof t.placeAt === "function") t.placeAt(spot);
            taken.push({ x: spot.x, y: spot.y, w: t.plateW, h: t.plateH });
        }
    }

    function elapsed(total: int): string {
        const s = Math.max(0, total);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = String(s % 60).padStart(2, "0");
        return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${sec}` : `${m}:${sec}`;
    }

    readonly property var audioModes: [
        { value: "none", label: "None", glyph: "volume_off", long: "No audio" },
        { value: "system", label: "System", glyph: "volume_up", long: "System audio" },
        { value: "microphone", label: "Mic", glyph: "mic", long: "Microphone" },
        { value: "both", label: "Both", glyph: "instant_mix", long: "System + mic" }
    ]

    readonly property string audioMode: {
        const m = String(Config.getSetting("overlay.recorder.audioMode", "system"));
        return ["none", "system", "microphone", "both"].includes(m) ? m : "system";
    }

    function setAudioMode(mode: string): void {
        const clean = ["none", "system", "microphone", "both"].includes(mode) ? mode : "system";
        Config.setSetting("overlay.recorder.audioMode", clean);
    }

    function audioLabel(mode: string): string {
        const found = root.audioModes.find(m => m.value === mode);
        return found ? found.long : "System audio";
    }

    readonly property string screenshotScript: Caching.serpantinumDir + "/scripts/screenshot.sh"
    property list<string> _pending: []
    property bool _check: false

    function afterClose(command: list<string>, check: bool): void {
        if (OverlayController.isVisible) {
            root._pending = command;
            root._check = check;
            OverlayController.hide();
        } else {
            Quickshell.execDetached(command);
            if (check) {
                RecordingState.checkRecording();
                quickRecCheck.restart();
            }
        }
    }

    function screenshotRegion(): void {
        root.afterClose(["bash", root.screenshotScript], false);
    }

    function copyScreen(): void {
        root.afterClose(["bash", "-c", "grim - | wl-copy --type image/png"], false);
    }

    function _recordArgs(fullscreen: bool): list<string> {
        const mode = root.audioMode;
        const deskMute = (mode === "none" || mode === "microphone") ? "true" : "false";
        const micMute = (mode === "none" || mode === "system") ? "true" : "false";
        const args = ["bash", root.screenshotScript, "--record", "--desk-mute", deskMute, "--mic-mute", micMute];
        if (fullscreen) {
            args.push("--full");
        } else {
            args.push("--backend", "wf-recorder");
        }
        return args;
    }

    function recordRegion(): void {
        root.afterClose(root._recordArgs(false), true);
    }

    function recordScreen(): void {
        root.afterClose(root._recordArgs(true), true);
    }

    function stopRecording(): void {
        Quickshell.execDetached(["bash", root.screenshotScript, "--record"]);
        RecordingState.checkRecording();
        quickRecCheck.restart();
    }

    // Persistence
    function scheduleSave(): void {
        if (!root.stateLoaded) return;
        saveTimer.restart();
    }

    Timer {
        id: saveTimer
        interval: 220
        onTriggered: root._flushSave()
    }

    function _flushSave(): void {
        const payload = JSON.stringify({ open: root.openIds, widgets: root.widgetStates }, null, 2);
        if (payload === root._lastWritten) return;
        root._lastWritten = payload;
        stateWriter.command = [
            "bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && tmp=\"$1.tmp.$$\" && printf '%s\\n' \"$2\" > \"$tmp\" && mv \"$tmp\" \"$1\"",
            "_", root.statePath, payload
        ];
        stateWriter.running = true;
    }

    Process { id: stateWriter }

    FileView {
        id: stateReader
        path: root.statePath
        printErrors: false
        onLoaded: {
            try {
                const raw = (typeof text === "function" ? text() : text) || "";
                if (raw.trim().length > 0) {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed.open)) {
                        root.openIds = parsed.open.filter(id => root.info(id) !== null);
                    }
                    if (parsed.widgets && typeof parsed.widgets === "object") {
                        root.widgetStates = parsed.widgets;
                    }
                }
            } catch (e) {}
            root.stateLoaded = true;
        }
        onLoadFailed: {
            root.openIds = ["clock"];
            root.stateLoaded = true;
        }
    }

    Component.onCompleted: {
        stateReader.reload();
        RecordingState.subscribe();
    }
    Component.onDestruction: {
        RecordingState.unsubscribe();
        root._flushSave();
    }
}
