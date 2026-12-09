import QtQuick
import Quickshell
import Quickshell.Io
import "widgets"
import "guide"
import "notifications/weather"
import "notifications/battery"

ShellRoot {
    id: shellRoot
    readonly property bool performanceMode: !!(Config.getSetting("general", {}).performance)
    readonly property bool quickactionsEnabled: Config.getSetting("general", {}).quickactions !== false
    readonly property bool dockEnabled: Config.getSetting("dock", {}).enabled !== false
    property int cfgRev: 0
    Connections {
        target: Config
        ignoreUnknownSignals: true
        function onRawSettingsChanged() {
            shellRoot.cfgRev++;
            shellRoot.syncWaybarProcess();
        }
        function onSettingsLoaded() {
            shellRoot.cfgRev++;
            shellRoot.syncWaybarProcess();
        }
    }
    readonly property bool useWaybar: false
    readonly property bool useIrisBar: {
        void shellRoot.cfgRev;
        const b = Config.rawSettings?.bar ?? Config.getSetting("bar", {});
        return (b.engine === "iris") && (b.enabled !== false);
    }
    readonly property string waybarTheme: "default"

    Process {
        id: irisBarProcess
        running: shellRoot.useIrisBar
        command: [
            "quickshell", "-p",
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/modes/win11/iris-bar-standalone.qml"
        ]
    }

    function syncWaybarProcess() {
        Quickshell.execDetached(["bash", "-c", "pkill -x waybar >/dev/null 2>&1 || true"]);
    }

    onUseIrisBarChanged: console.log("[Shell] useIrisBar =", useIrisBar)

    function applyWaybarTheme(themeName) {}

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

        function colorPicker(img: string, targetMon: string): void {
            let overlay = ensureScreenshotOverlay();
            if (overlay) overlay.toggleColorPicker(img, targetMon);
        }
    }

    LazyLoader {
        id: settingsOverlayLoader
        SettingsOverlay {
            windowSwitchHandler: shellRoot.handleSettingsWindow
        }
    }

    LazyLoader {
        id: settingsWindowLoader
        SettingsWindow {
            overlaySwitchHandler: shellRoot.handleSettingsOverlay
        }
    }

    function handleSettingsOverlay(action, tab) {
        if (!settingsOverlayLoader.item) settingsOverlayLoader.active = true;
        if (settingsOverlayLoader.item) settingsOverlayLoader.item.handleSettings(action, tab);
    }

    function handleSettingsWindow(action, tab) {
        if (!settingsWindowLoader.item) settingsWindowLoader.active = true;
        if (settingsWindowLoader.item) settingsWindowLoader.item.handleSettings(action, tab);
    }

    Main {
        settingsHandler: shellRoot.handleSettingsOverlay
    }
    Bar {}
    Lock {}
    WidgetRedactor {}
    LockRedactor {}

    component DeferredOverlay: Item {
        id: holder
        property bool requested: false
        property string sourceUrl: ""
        property bool loadedOnce: false

        onRequestedChanged: {
            if (requested && !loadedOnce) {
                loadedOnce = true;
            }
        }

        Loader {
            id: ldr
            source: holder.loadedOnce ? holder.sourceUrl : ""
        }
    }

    Item {
        id: launcherHolder
        property bool loadedOnce: false
        Connections {
            target: LauncherController
            function onIsVisibleChanged() {
                if (LauncherController.isVisible && !launcherHolder.loadedOnce) {
                    launcherHolder.loadedOnce = true;
                }
            }
        }
        Loader {
            id: launcherLoader
            source: launcherHolder.loadedOnce ? "launcher/Launcher.qml" : ""
        }
        Timer {
            interval: 2500
            running: !launcherHolder.loadedOnce
            onTriggered: launcherHolder.loadedOnce = true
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
    HotCorners {}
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
    IpcHandler {
        target: "orbitNotif"
        function suppress(ms: int): void {
            NotificationManager.suppressScreenshotsUntilMs = Date.now() + Math.max(1000, ms);
        }
    }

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
    Loader {
        active: !performanceMode && (Config.getSetting("general", {}).end4Widgets === true)
        source: "end4widgets/End4WidgetsLayer.qml"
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
