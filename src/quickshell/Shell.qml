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

    DeferredOverlay {
        requested: LauncherController.isVisible
        sourceUrl: "launcher/Launcher.qml"
    }
    DeferredOverlay {
        requested: ClipboardController.isVisible
        sourceUrl: "clipboard/Clipboard.qml"
    }
    DeferredOverlay {
        requested: DashboardController.isVisible
        sourceUrl: "calendar/Dashboard.qml"
    }
    Overview {}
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
    }
}
