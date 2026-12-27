// Embedded Orbit host — loaded inside the serpantinum process (see
// src/quickshell/Shell.qml LazyLoader "orbitLoader" + IPC "orbitStandalone").
// Replaces the old standalone quickshell process (orbit-standalone.qml):
// same Overview + TilingOverlay, same serpantinum bridges, but one process.
// NOTE: requires SERP_ORBIT_STANDALONE=1 in the process env (set by
// bin/serpantinumd) so OrbitShelf/OrbitStudio route actions to serpantinum.
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.shared.overview
import qs.modules.shared.tilingOverlay

Item {
    id: root

    // Shell.qml unloads this whole tree (Loader.active = false) on this
    // signal so the Overview/TilingOverlay scene does not stay in RAM
    // forever after the first open. Fired only once the overview AND the
    // tiling picker/OSD are closed (OrbitShelf opens the tiling picker
    // right after closeOverview(), so it must survive the unload).
    signal requestUnload

    readonly property bool _orbitBusy: GlobalStates.overviewOpen
        || GlobalStates.tilingOverlayPickerOpen || GlobalStates.tilingOverlayOsdOpen

    function _syncUnloadTimer(): void {
        if (root._orbitBusy)
            unloadTimer.stop();
        else
            unloadTimer.restart();
    }

    Timer {
        id: unloadTimer
        // > max exit animation (500ms advanced cap in OrbitTuning, +40ms
        // internal close timer) so the close animation is never truncated.
        interval: 800
        repeat: false
        onTriggered: Qt.callLater(() => {
            if (!root._orbitBusy)
                root.requestUnload();
        })
    }

    Component.onCompleted: {
        try { MaterialThemeLoader.reapplyTheme(); } catch (e) {}
        // Covers a close (or no-op open) raced with the initial load:
        // a pending open action stops the timer via onOverviewOpenChanged.
        root._syncUnloadTimer();
    }

    // Called from Shell.qml IpcHandler "orbitStandalone"
    function toggleOrbit(): void {
        if (CompositorService.isNiri) GlobalStates.toggleOrbit("");
    }
    function openOrbit(): void {
        if (CompositorService.isNiri) GlobalStates.openOrbit("");
    }
    function openStudio(): void {
        if (CompositorService.isNiri) GlobalStates.openOrbitStudio("");
    }
    function closeOverview(): void {
        GlobalStates.closeOverview();
    }

    Connections {
        target: GlobalStates
        ignoreUnknownSignals: true
        function onOverviewOpenChanged() { root._syncUnloadTimer(); }
        function onTilingOverlayPickerOpenChanged() { root._syncUnloadTimer(); }
        function onTilingOverlayOsdOpenChanged() { root._syncUnloadTimer(); }
        function onClipboardOpenChanged() {
            if (GlobalStates.clipboardOpen) {
                GlobalStates.clipboardOpen = false;
                Quickshell.execDetached(["serpantinum", "msg", "toggle", "clipboard"]);
            }
        }
        function onDashboardOpenChanged() {
            if (GlobalStates.dashboardOpen) {
                GlobalStates.dashboardOpen = false;
                Quickshell.execDetached(["serpantinum", "msg", "toggle", "calendar"]);
            }
        }
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) {
                GlobalStates.sidebarLeftOpen = false;
                Quickshell.execDetached(["serpantinum", "msg", "toggle", "launcher"]);
            }
        }
        function onSidebarRightOpenChanged() {
            if (GlobalStates.sidebarRightOpen) {
                GlobalStates.sidebarRightOpen = false;
                Quickshell.execDetached(["serpantinum", "msg", "toggle", "notifications"]);
            }
        }
        function onControlPanelOpenChanged() {
            if (GlobalStates.controlPanelOpen) {
                GlobalStates.controlPanelOpen = false;
                Quickshell.execDetached(["quickshell", "ipc", "-p", Quickshell.env("HOME") + "/.config/quickshell/serpantinum/src/quickshell/Shell.qml", "call", "clavisHub", "toggle"]);
            }
        }
        function onSessionOpenChanged() {
            if (GlobalStates.sessionOpen) {
                GlobalStates.sessionOpen = false;
                Quickshell.execDetached(["serpantinum", "ipc", "call", "session", "toggle"]);
            }
        }
    }

    Loader {
        active: Config.ready
        sourceComponent: Overview {}
    }

    Loader {
        active: Config.ready
        sourceComponent: TilingOverlay {}
    }
}
