//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_LOGGING_RULES=qt.text.font.db.info=false;quickshell.dbus.properties=false
//@ pragma Env SERP_IRIS_STANDALONE=1
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.ii.bar
import qs.modules.ii.pill

ShellRoot {
    id: root

    Component.onCompleted: {
        MaterialThemeLoader.reapplyTheme();
        GlobalStates.shellEntryReady = true;
        GlobalStates.deferredPanelsReady = true;
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (Config.ready) {
                ThemeService.applyCurrentTheme();
            }
        }
    }

    readonly property string serpShell: Quickshell.env("HOME") + "/.config/quickshell/serpantinum/src/quickshell/Shell.qml"
    function callSerp(args) {
        Quickshell.execDetached(["quickshell", "-p", root.serpShell, "ipc", "call"].concat(args));
    }

    IpcHandler {
        target: "serpPill"
        function setMusicOpen(open: string): void {
            GlobalStates.serpMusicOpen = (open === "true");
        }
    }

    Connections {
        target: GlobalStates
        ignoreUnknownSignals: true
        function onClipboardOpenChanged() {
            if (GlobalStates.clipboardOpen) {
                GlobalStates.clipboardOpen = false;
                root.callSerp(["main", "handleCommand", "toggle", "clipboard", ""]);
            }
        }
        function onDashboardOpenChanged() {
            if (GlobalStates.dashboardOpen) {
                GlobalStates.dashboardOpen = false;
                root.callSerp(["main", "handleCommand", "toggle", "calendar", ""]);
            }
        }
        function onSidebarLeftOpenChanged() {
            if (GlobalStates.sidebarLeftOpen) {
                GlobalStates.sidebarLeftOpen = false;
                root.callSerp(["main", "handleCommand", "toggle", "sidebar", ""]);
            }
        }
        function onSidebarRightOpenChanged() {
            if (GlobalStates.sidebarRightOpen) {
                GlobalStates.sidebarRightOpen = false;
                root.callSerp(["main", "handleCommand", "toggle", "system", ""]);
            }
        }
        function onControlPanelOpenChanged() {
            if (GlobalStates.controlPanelOpen) {
                GlobalStates.controlPanelOpen = false;
                root.callSerp(["main", "handleCommand", "toggle", "system", ""]);
            }
        }
        function onSessionOpenChanged() {
            if (GlobalStates.sessionOpen) {
                GlobalStates.sessionOpen = false;
                root.callSerp(["session", "toggle"]);
            }
        }
        function onOverviewOpenChanged() {
            if (GlobalStates.overviewOpen) {
                GlobalStates.overviewOpen = false;
                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/serp-orbit-toggle.sh"]);
            }
        }
        function onSettingsOverlayOpenChanged() {
            if (GlobalStates.settingsOverlayOpen) {
                GlobalStates.settingsOverlayOpen = false;
                root.callSerp(["main", "embeddedSettings", "open", "ricelin"]);
            }
        }
        function onMediaControlsOpenChanged() {
            if (GlobalStates.mediaControlsOpen) {
                GlobalStates.mediaControlsOpen = false;
                root.callSerp(["main", "handleCommand", "toggle", "music", ""]);
            }
        }
    }

    Loader {
        active: Config.ready
        sourceComponent: (Config.options?.material?.bar?.appearanceStyle ?? "classic") === "pill" ? pillBarComp : iiBarComp
    }

    Component {
        id: pillBarComp
        PillBar {}
    }

    Component {
        id: iiBarComp
        Bar {}
    }
}
