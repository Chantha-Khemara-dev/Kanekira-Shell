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

    function _normalizePath(p) {
        const parts = String(p || "").replace(/^file:\/\//, "").split("/");
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const seg = parts[i];
            if (!seg || seg === ".") continue;
            if (seg === "..") {
                if (out.length > 0) out.pop();
            } else {
                out.push(seg);
            }
        }
        return "/" + out.join("/");
    }

    readonly property string irisBarQmlPath: _normalizePath(Quickshell.shellPath("../../modes/win11/iris-bar-standalone.qml"))
    property int _irisBarRetries: 0
    property bool pillToastsEnabled: true

    FileView {
        id: pillConfigFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/serpantinum/win11-config.json"
        watchChanges: true
        onLoaded: {
            try {
                const d = JSON.parse(pillConfigFile.text() || "{}");
                shellRoot.pillToastsEnabled = d?.material?.bar?.pill?.toasts !== false;
            } catch (e) {}
        }
        onFileChanged: pillConfigFile.reload()
    }

    Connections {
        target: NotificationManager
        function onPopupAdded(uid, n) {
            if (!shellRoot.useIrisBar || !irisBarProcess.running || !n) return;
            const resolved = NotificationManager.resolveApp(n);
            const urg = n.urgency === 2 ? "Critical" : (n.urgency === 0 ? "Low" : "Normal");
            const img = (n.image ? String(n.image) : "") || (n.imagePath ? String(n.imagePath) : "") || "";
            const payload = JSON.stringify({
                notificationId: Number(uid),
                appName: String((resolved && resolved.displayName) ? resolved.displayName : (n.appName || "System")),
                summary: String(n.summary || ""),
                body: String(n.body || ""),
                appIcon: String(n.appIcon || (resolved && resolved.icon) || ""),
                image: img,
                urgency: urg,
                time: Date.now()
            });
            Quickshell.execDetached([
                "quickshell", "-p", shellRoot.irisBarQmlPath,
                "ipc", "call", "serpPill", "pushNotif", payload
            ]);
        }
    }

    Process {
        id: irisBarProcess
        running: shellRoot.useIrisBar
        command: [
            "env", "-u", "LD_LIBRARY_PATH", "-u", "QML_IMPORT_PATH", "-u", "CAELESTIA_LIB_DIR",
            "quickshell", "-p", shellRoot.irisBarQmlPath
        ]
        stderr: SplitParser {
            onRead: line => {
                if (line && /error|fail|cannot|unable|undefined/i.test(line)) {
                    console.warn("[irisBar]", line);
                }
            }
        }
        onExited: (exitCode, exitStatus) => {
            if (shellRoot.useIrisBar && shellRoot._irisBarRetries < 5) {
                shellRoot._irisBarRetries++;
                console.warn("[Shell] irisBarProcess exited (" + exitCode + "), retrying #" + shellRoot._irisBarRetries);
                irisBarRestartTimer.restart();
            }
        }
    }

    Timer {
        id: irisBarRestartTimer
        interval: 1500
        repeat: false
        onTriggered: {
            if (shellRoot.useIrisBar && !irisBarProcess.running) {
                irisBarProcess.running = true;
            }
        }
    }

    function syncWaybarProcess() {
        Quickshell.execDetached(["bash", "-c", "pkill -x waybar >/dev/null 2>&1 || true"]);
    }

    onUseIrisBarChanged: {
        console.log("[Shell] useIrisBar =", useIrisBar, "path =", irisBarQmlPath);
        _irisBarRetries = 0;
        irisBarRestartTimer.stop();
        if (!useIrisBar) {
            irisBarProcess.running = false;
            Quickshell.execDetached(["pkill", "-TERM", "-f", "[m]odes/win11/iris-bar-standalone\\.qml"]);
        } else if (!irisBarProcess.running) {
            irisBarProcess.running = true;
        }
    }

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
        suppressNotificationPopups: shellRoot.useIrisBar && irisBarProcess.running && shellRoot.pillToastsEnabled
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
            asynchronous: true
            source: launcherHolder.loadedOnce ? "launcher/Launcher.qml" : ""
        }
        Timer {
            interval: 2500
            running: false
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

    // Orbit overview embedded in this process (win11 module tree via the
    // "qs" symlink -> modes/win11). Replaces the old orbit-standalone
    // quickshell process; IPC target kept identical for serp-orbit-toggle.sh.
    Loader {
        id: orbitLoader
        active: false
        source: "file://" + (Quickshell.env("HOME") || "") + "/.config/quickshell/serpantinum/modes/win11/orbit-embedded.qml"
    }
    property string orbitPendingAction: ""

    function orbitCall(action) {
        if (!orbitLoader.active) orbitLoader.active = true;
        if (orbitLoader.item) {
            orbitLoader.item[action]();
        } else {
            orbitPendingAction = action;
        }
    }

    Connections {
        target: orbitLoader
        ignoreUnknownSignals: true
        function onItemChanged() {
            if (shellRoot.orbitPendingAction && orbitLoader.item) {
                const a = shellRoot.orbitPendingAction;
                shellRoot.orbitPendingAction = "";
                orbitLoader.item[a]();
            }
        }
    }

    // Embedded host asks to be unloaded once overview + tiling overlay are
    // closed (see orbit-embedded.qml unload timer); next orbitCall reloads.
    Connections {
        target: orbitLoader.item
        ignoreUnknownSignals: true
        function onRequestUnload() { orbitLoader.active = false; }
    }

    IpcHandler {
        target: "orbitStandalone"
        function toggle(): void { shellRoot.orbitCall("toggleOrbit"); }
        function open(): void { shellRoot.orbitCall("openOrbit"); }
        function studio(): void { shellRoot.orbitCall("openStudio"); }
        function close(): void { shellRoot.orbitCall("closeOverview"); }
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
