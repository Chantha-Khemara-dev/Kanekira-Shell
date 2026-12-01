import QtQuick
import Quickshell
import Quickshell.Io
import "widgets"
import "notifications/weather"
import "notifications/battery"

ShellRoot {
    readonly property bool performanceMode: !!(Config.getSetting("general", {}).performance)
    readonly property bool quickactionsEnabled: Config.getSetting("general", {}).quickactions !== false
    readonly property bool dockEnabled: Config.getSetting("dock", {}).enabled !== false
    readonly property bool useWaybar: (Config.getSetting("bar", {}).engine === "waybar")
    readonly property string waybarTheme: (Config.getSetting("bar", {}).waybarTheme || "default")

    function syncWaybarProcess() {
        if (useWaybar) {
            Quickshell.execDetached([
                "bash", "-c",
                "pgrep -x waybar >/dev/null 2>&1 || waybar -c \"$HOME/.config/waybar/config.jsonc\" -s \"$HOME/.config/waybar/style.css\" >/dev/null 2>&1 &"
            ]);
        } else {
            Quickshell.execDetached(["bash", "-c", "pkill -x waybar >/dev/null 2>&1 || true"]);
        }
    }

    function applyWaybarTheme(themeName) {
        let safe = String(themeName || "default").replace(/[^a-zA-Z0-9_-]/g, "");
        if (!safe) safe = "default";
        Quickshell.execDetached([
            "bash", "-c",
            "src=\"$HOME/.config/waybar/themes/css/" + safe + ".css\"; " +
            "if [ -f \"$src\" ]; then cp -f \"$src\" \"$HOME/.config/waybar/theme.css\"; fi"
        ]);
    }

    onUseWaybarChanged: syncWaybarProcess()
    onWaybarThemeChanged: applyWaybarTheme(waybarTheme)

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed(errorString) { Quickshell.inhibitReloadPopup() }
    }

    LazyLoader {
        id: screenshotLoader
        ScreenshotOverlay {}
    }

    function ensureScreenshotOverlay() {
        if (!screenshotLoader.item) screenshotLoader.active = true;
        return screenshotLoader.item;
    }

    IpcHandler {
        target: "screenshotOverlay"

        function toggle(img: string, editMode: string, audioPrefs: string, cGeom: string, cGeomVideo: string, cMode: string, cBackend: string, targetMon: string): void {
            let overlay = ensureScreenshotOverlay();
            if (overlay) overlay.toggleOverlay(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon);
        }

        function activate(img: string, editMode: string, audioPrefs: string, cGeom: string, cGeomVideo: string, cMode: string, cBackend: string, targetMon: string): void {
            let overlay = ensureScreenshotOverlay();
            if (overlay) overlay.activate(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon);
        }

        function deactivate(): void {
            if (screenshotLoader.item) screenshotLoader.item.deactivate();
        }
    }

    Main {}
    Bar {}
    Lock {}
    WidgetRedactor {}
    LockRedactor {}

    component DeferredOverlay: Item {
        id: holder
        property bool requested: false
        property string sourceUrl: ""

        onRequestedChanged: {
            if (requested) {
                unloadTimer.stop();
                ldr.source = holder.sourceUrl;
            } else if (ldr.source != "") {
                unloadTimer.restart();
            }
        }

        Timer {
            id: unloadTimer
            interval: 5000
            repeat: false
            onTriggered: {
                if (!holder.requested) {
                    ldr.source = "";
                    Qt.callLater(gc);
                }
            }
        }

        Loader {
            id: ldr
        }
    }

    Item {
        id: launcherHolder
        Connections {
            target: LauncherController
            function onIsVisibleChanged() {
                if (LauncherController.isVisible) {
                    launcherUnloadTimer.stop();
                    if (launcherLoader.source == "") launcherLoader.source = "launcher/Launcher.qml";
                } else if (launcherLoader.source != "") {
                    launcherUnloadTimer.restart();
                }
            }
        }
        Timer {
            id: launcherUnloadTimer
            interval: 10000
            repeat: false
            onTriggered: {
                if (!LauncherController.isVisible) {
                    launcherLoader.source = "";
                    Qt.callLater(gc);
                }
            }
        }
        Loader {
            id: launcherLoader
        }
    }
    DeferredOverlay {
        requested: ClipboardController.isVisible
        sourceUrl: "clipboard/Clipboard.qml"
    }
    DeferredOverlay {
        requested: DashboardController.isVisible
        sourceUrl: "calendar/Dashboard.qml"
    }
    Loader {
        active: typeof Compositor === "undefined" || Compositor.name !== "niri"
        source: "overview/Overview.qml"
    }
    AltSwitcher {}
    SessionOverlay {}
    CloseConfirmDialog {}
    OnScreenKeyboard {}
    Overlay {}
    DeferredOverlay {
        requested: SidebarLeftController.isVisible
        sourceUrl: "sidebarleft/SidebarLeft.qml"
    }
    DeferredOverlay {
        requested: ShellLayoutEditorController.isVisible
        sourceUrl: "sidebarleft/ShellLayoutEditor.qml"
    }

    DeferredOverlay {
        requested: PolkitService.isActive
        sourceUrl: "polkit/Polkit.qml"
    }
    WellbeingLimitOverlay {}
    PopoutManager {}

    Loader {
        active: dockEnabled
        source: "dock/Dock.qml"
    }

    Idle {}
    Variants {
        model: performanceMode ? [] : Quickshell.screens
        delegate: WidgetLoader {
            required property var modelData
            screen: modelData
            monitorName: modelData.name
        }
    }
    Loader {
        active: !performanceMode
        source: "wallpaper/WallpaperEngine.qml"
    }
    Loader {
        active: !performanceMode && quickactionsEnabled
        source: "quickactions/Floating.qml"
    }

    Timer {
        interval: 2500
        running: true
        repeat: false
        onTriggered: gc()
    }

    Timer {
        interval: 45000
        running: true
        repeat: true
        onTriggered: gc()
    }

    Component.onCompleted: {
        Qt.application.organization = "serpantinum";
        Qt.application.domain = "serpantinum.org";
        Qt.application.name = "serpantinum";
        FirstLaunch.checkFirstLaunch();
        SysNotif.checkBattery();
        WeatherAlerts.isQuietNow();
        GovAlerts.refresh();
        applyWaybarTheme(waybarTheme);
        syncWaybarProcess();
    }
}
