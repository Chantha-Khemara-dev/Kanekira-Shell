//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_LOGGING_RULES=qt.text.font.db.info=false;quickshell.dbus.properties=false
//@ pragma Env SERP_ORBIT_STANDALONE=1
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.shared.overview
import qs.modules.shared.tilingOverlay

ShellRoot {
    id: root

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme();
    }

    IpcHandler {
        target: "orbitStandalone"
        function toggle(): void {
            if (CompositorService.isNiri) GlobalStates.toggleOrbit("");
        }
        function open(): void {
            if (CompositorService.isNiri) GlobalStates.openOrbit("");
        }
        function studio(): void {
            if (CompositorService.isNiri) GlobalStates.openOrbitStudio("");
        }
        function close(): void {
            GlobalStates.closeOverview();
        }
    }

    Connections {
        target: GlobalStates
        ignoreUnknownSignals: true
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
