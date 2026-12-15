import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

FloatingWindow {
    id: settingsWin

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { settingsWin.brutalCfgRev++; }
        function onSettingsLoaded() { settingsWin.brutalCfgRev++; }
        function onRawSettingsChanged() { settingsWin.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void settingsWin.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalCream: ThemeBackend.brutalCream

    title: "Serpantinum Settings"
    implicitWidth: 1500
    implicitHeight: 900
    minimumSize: Qt.size(760, 520)
    color: settingsWin.isBrutal ? settingsWin.brutalCream : (ThemeBackend.macosBlur ? "transparent" : ThemeBackend.crust)
    visible: false

    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !settingsWin.isBrutal && settingsWin.visible
    property Region nativeBlurRegion: Region {
        item: settingsWin.nativeBlurActive ? guidePopup : null
        radius: ThemeBackend.clampedBorderRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && settingsWin.nativeBlurActive) ? settingsWin.nativeBlurRegion : null

    property string lastTab: ""
    property real windowX: 0
    property real windowY: 0
    property var niriWindowId: null
    property var overlaySwitchHandler: null

    function openAsOverlay(tabKey) {
        settingsWin.visible = false;
        if (typeof overlaySwitchHandler === "function") {
            overlaySwitchHandler("open", tabKey || "");
        }
    }

    function applyNiriLayout(layout) {
        if (!layout) return;
        const pos = layout.tile_pos_in_workspace_view;
        if (pos && pos.length >= 2) {
            const off = layout.window_offset_in_tile;
            const ox = (off && off.length >= 1) ? Number(off[0]) : 0;
            const oy = (off && off.length >= 2) ? Number(off[1]) : 0;
            const nx = Number(pos[0]) + ox;
            const ny = Number(pos[1]) + oy;
            if (isFinite(nx) && isFinite(ny)) {
                settingsWin.windowX = nx;
                settingsWin.windowY = ny;
            }
        }
    }

    function handleNiriEvent(line) {
        if (!line) return;
        let ev;
        try { ev = JSON.parse(line); } catch (e) { return; }
        if (ev.WindowsChanged && ev.WindowsChanged.windows) {
            for (const w of ev.WindowsChanged.windows) {
                if (w && w.title === settingsWin.title) {
                    settingsWin.niriWindowId = w.id;
                    settingsWin.applyNiriLayout(w.layout);
                    break;
                }
            }
        } else if (ev.WindowOpenedOrChanged && ev.WindowOpenedOrChanged.window) {
            const w = ev.WindowOpenedOrChanged.window;
            if (w.title === settingsWin.title || (settingsWin.niriWindowId !== null && w.id === settingsWin.niriWindowId)) {
                settingsWin.niriWindowId = w.id;
                settingsWin.applyNiriLayout(w.layout);
            }
        } else if (ev.WindowLayoutsChanged && ev.WindowLayoutsChanged.changes) {
            if (settingsWin.niriWindowId === null) return;
            for (const ch of ev.WindowLayoutsChanged.changes) {
                if (ch && ch.length >= 2 && ch[0] === settingsWin.niriWindowId) {
                    settingsWin.applyNiriLayout(ch[1]);
                    break;
                }
            }
        } else if (ev.WindowClosed && ev.WindowClosed.id === settingsWin.niriWindowId) {
            settingsWin.niriWindowId = null;
        }
    }

    Process {
        id: niriPosStream
        running: settingsWin.visible && typeof Compositor !== "undefined" && Compositor.name === "niri"
        command: ["niri", "msg", "-j", "event-stream"]
        stdout: SplitParser {
            onRead: (line) => settingsWin.handleNiriEvent(line)
        }
    }

    onClosed: settingsWin.visible = false

    Timer {
        id: niriTileTimer
        interval: 90
        repeat: false
        onTriggered: settingsWin._applyNiriTilingNow()
    }

    function _applyNiriTilingNow() {
        Quickshell.execDetached([
            "bash", "-c",
            "id=$(niri msg -j windows 2>/dev/null | python3 -c 'import sys,json; ws=json.load(sys.stdin); print(next((str(w[\"id\"]) for w in ws if w.get(\"title\")==\"Serpantinum Settings\"), \"\"))'); if [ -n \"$id\" ]; then niri msg action move-window-to-tiling --id \"$id\" >/dev/null 2>&1 || true; niri msg action focus-window --id \"$id\" >/dev/null 2>&1 || true; fi"
        ]);
    }

    function focusNativeWindow() {
        if (typeof Compositor !== "undefined" && Compositor.name === "niri") {
            settingsWin._applyNiriTilingNow();
            niriTileTimer.restart();
        } else if (typeof Compositor !== "undefined" && Compositor.name === "hyprland") {
            Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "title:^Serpantinum Settings$"]);
        }
    }

    function handleSettings(action, tab) {
        let act = action || "toggle";
        let t = tab || "";

        if (act === "close") {
            settingsWin.visible = false;
            return;
        }

        if (!settingsWin.visible) {
            settingsWin.visible = true;
            if (t !== "") {
                settingsWin.lastTab = t;
                guidePopup.gotoTab(t);
            }
            Qt.callLater(function() {
                guidePopup.resetAndPlayIntro();
                settingsWin.focusNativeWindow();
            });
            return;
        }

        if (t !== "" && (act === "open" || t !== settingsWin.lastTab)) {
            settingsWin.lastTab = t;
            guidePopup.gotoTab(t);
            settingsWin.focusNativeWindow();
        } else if (act === "toggle") {
            settingsWin.visible = false;
        } else {
            settingsWin.focusNativeWindow();
        }
    }

    GuidePopup {
        id: guidePopup
        anchors.fill: parent
        hostWindow: settingsWin
        // Window mode: no Liquid Glass (popup-only, see GuidePopup).
        asWindow: true
        visible: settingsWin.visible
    }
}