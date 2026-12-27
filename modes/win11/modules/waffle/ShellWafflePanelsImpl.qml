pragma ComponentBehavior: Bound

// Minimal eager imports: panels load via `source: Plugins.baseUrl(...)` on demand
// so Qt does not compile ~30 unused panel modules into RAM at startup.
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.modules.common
import qs.modules.shared.overlay
import qs.services
import qs.services.deferred
import qs.modules.waffle.state

Item {
    id: root

    readonly property var waffleAltSwitcherOptions:
        Config.options?.waffles?.altSwitcher ?? ({})
    readonly property string waffleAltSwitcherPreset:
        root.waffleAltSwitcherOptions.preset ?? "thumbnails"
    readonly property bool waffleAltSwitcherVisual:
        root.waffleAltSwitcherPreset !== "none"
        && !((root.waffleAltSwitcherOptions.noVisualUi ?? false)
            && root.waffleAltSwitcherPreset !== "skew")

    // Immediate panels — visible at first frame or must catch early events
    component PanelLoader: LazyLoader {
        required property string identifier
        property bool extraCondition: true
        active: Config.ready && (Config.options?.enabledPanels ?? []).includes(identifier) && extraCondition
    }

    // Deferred panels — loaded after first frame + short settle delay
    component DeferredPanelLoader: LazyLoader {
        required property string identifier
        property bool extraCondition: true
        readonly property bool wanted: Config.ready && (Config.options?.enabledPanels ?? []).includes(identifier) && extraCondition
        loading: wanted
        activeAsync: wanted && GlobalStates.deferredPanelsReady
    }

    // On-demand panels — compiled & created only when opened, then unloaded + GC'd after close
    component OnDemandPanelLoader: LazyLoader {
        id: onDemandLoader
        required property string identifier
        required property bool open
        property bool extraCondition: true
        property int closeGraceMs: 220
        readonly property bool enabledPanel: Config.ready
            && (Config.options?.enabledPanels ?? []).includes(identifier)
            && extraCondition
        property bool resident: open
        property Timer closeGrace: Timer {
            interval: onDemandLoader.closeGraceMs
            onTriggered: {
                if (!onDemandLoader.open) onDemandLoader.resident = false
            }
        }
        onOpenChanged: {
            if (open) {
                onDemandLoader.closeGrace.stop()
                resident = true
            } else {
                onDemandLoader.closeGrace.restart()
            }
        }
        onResidentChanged: {
            if (!resident) Qt.callLater(gc)
        }
        loading: enabledPanel && resident
        activeAsync: enabledPanel && GlobalStates.deferredPanelsReady && resident
    }

    // === Immediate feedback panels ===
    PanelLoader { identifier: "wNotificationPopup"; source: Plugins.baseUrl("modules/waffle/notificationPopup/WaffleNotificationPopup.qml") }
    PanelLoader { identifier: "wOnScreenDisplay"; source: Plugins.baseUrl("modules/waffle/onScreenDisplay/WaffleOSD.qml") }

    // === On-demand Waffle panels (zero startup RAM until opened) ===
    OnDemandPanelLoader { identifier: "wStartMenu"; open: GlobalStates.searchOpen; source: Plugins.baseUrl("modules/waffle/startMenu/WaffleStartMenu.qml") }
    OnDemandPanelLoader { identifier: "wActionCenter"; open: WaffleState.actionCenterOpen; source: Plugins.baseUrl("modules/waffle/actionCenter/WaffleActionCenter.qml") }
    OnDemandPanelLoader { identifier: "wNotificationCenter"; open: WaffleState.notificationCenterOpen; source: Plugins.baseUrl("modules/waffle/notificationCenter/WaffleNotificationCenter.qml") }
    OnDemandPanelLoader { identifier: "wWidgets"; open: WaffleState.widgetsOpen && (Config.options?.waffles?.modules?.widgets ?? true); source: Plugins.baseUrl("modules/waffle/widgets/WaffleWidgets.qml") }
    DeferredPanelLoader { identifier: "wLock"; source: Plugins.baseUrl("modules/shared/lock/Lock.qml") }
    DeferredPanelLoader { identifier: "wPolkit"; source: Plugins.baseUrl("modules/shared/polkit/Polkit.qml") }
    OnDemandPanelLoader { identifier: "wSessionScreen"; open: GlobalStates.sessionOpen; source: Plugins.baseUrl("modules/shared/sessionScreen/SessionScreen.qml") }
    OnDemandPanelLoader { identifier: "wTaskView"; open: WaffleState.taskViewOpen; source: Plugins.baseUrl("modules/waffle/taskview/WaffleTaskView.qml") }

    // === Shared on-demand modules ===
    OnDemandPanelLoader { identifier: "iiOnScreenKeyboard"; open: GlobalStates.oskOpen; source: Plugins.baseUrl("modules/shared/onScreenKeyboard/OnScreenKeyboard.qml") }
    OnDemandPanelLoader { identifier: "iiOverlay"; open: OverlayContext.wanted ?? (GlobalStates.overlayOpen || OverlayContext.hasPinnedWidgets || OverlayContext.nativeDialogOpen); source: Plugins.baseUrl("modules/shared/overlay/Overlay.qml") }
    OnDemandPanelLoader { identifier: "iiOverview"; open: GlobalStates.overviewOpen; closeGraceMs: 300; source: Plugins.baseUrl("modules/shared/overview/Overview.qml") }
    DeferredPanelLoader { identifier: "iiRegionSelector"; source: Plugins.baseUrl("modules/shared/regionSelector/RegionSelector.qml") }
    DeferredPanelLoader { identifier: "iiScreenCorners"; source: Plugins.baseUrl("modules/shared/screenCorners/ScreenCorners.qml") }
    OnDemandPanelLoader {
        identifier: "iiWallpaperSelector"
        open: GlobalStates.wallpaperSelectorOpen || GlobalStates.wallpaperLauncherOpen || GlobalStates.coverflowSelectorOpen
        closeGraceMs: 320
        source: Plugins.baseUrl("modules/shared/wallpaperSelector/WallpaperSelector.qml")
    }
    OnDemandPanelLoader { identifier: "iiRecordingOsd"; open: RecorderStatus.isRecording; closeGraceMs: 250; source: Plugins.baseUrl("modules/shared/recordingOsd/RecordingOsd.qml") }

    Connections {
        target: GlobalStates
        function onWallpaperSelectorOpenChanged() {
            if (GlobalStates.wallpaperSelectorOpen) {
                GlobalStates.searchOpen = false
                GlobalStates.overviewOpen = false
                WaffleState.actionCenterOpen = false
                WaffleState.notificationCenterOpen = false
                WaffleState.widgetsOpen = false
                WaffleState.taskViewOpen = false
            }
        }
    }

    // Clipboard & Edit HUD loaded strictly on demand
    LazyLoader {
        activeAsync: Config.ready && GlobalStates.deferredPanelsReady
            && Config.options?.panelFamily === "waffle"
            && GlobalStates.clipboardOpen
        source: Plugins.baseUrl("modules/waffle/clipboard/WaffleClipboard.qml")
    }

    LazyLoader {
        activeAsync: Config.ready && GlobalStates.deferredPanelsReady
            && Config.options?.panelFamily === "waffle"
            && GlobalStates.shellLayoutEditMode
        source: Plugins.baseUrl("modules/waffle/background/WaffleShellEditHud.qml")
    }

    LazyLoader {
        loading: Config.ready && GlobalStates.shellEntryReady
            && Config.options?.panelFamily === "waffle"
            && root.waffleAltSwitcherVisual
        activeAsync: Config.ready && GlobalStates.deferredPanelsReady
            && Config.options?.panelFamily === "waffle"
            && root.waffleAltSwitcherVisual
        source: Plugins.baseUrl("modules/waffle/altSwitcher/WaffleAltSwitcher.qml")
    }
}
