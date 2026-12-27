import QtQuick
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Networking
import "WindowRegistry.js" as Registry
import "notifications" as Notifs
import "reusables/display"

PanelWindow {
    id: masterWindow
    color: "transparent"
    property bool suppressNotificationPopups: false

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: masterWindow.isVisible && !masterWindow.isClosing
        onActivated: switchWidget("hidden", "")
    }

    function resolveTargetScreen() {
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
                let monName = Hyprland.focusedMonitor.name;
                let screens = Quickshell.screens || [];
                let len = screens.length !== undefined ? screens.length : (screens.count !== undefined ? screens.count : 0);
                for (let i = 0; i < len; i++) {
                    let s = screens[i] !== undefined ? screens[i] : screens.get(i);
                    if (s && s.name === monName) return s;
                }
            }
        } catch (e) {}

        try {
            if (typeof ToplevelManager !== "undefined" && ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.screens && ToplevelManager.activeToplevel.screens.length > 0) {
                return ToplevelManager.activeToplevel.screens[0];
            }
        } catch (e) {}

        if (masterWindow.screen) return masterWindow.screen;
        return (Quickshell.screens && (Quickshell.screens.length > 0 || Quickshell.screens.count > 0))
            ? (Quickshell.screens[0] || Quickshell.screens.get(0))
            : null;
    }

    function reportWidgetState() {
        if (typeof Caching === "undefined" || !Caching.runDir) return;
        let sName = (masterWindow.currentActive === "hidden" || !masterWindow.screen) ? "" : (masterWindow.screen.name || "");
        let payload = JSON.stringify({
            widget: masterWindow.currentActive,
            screen: sName
        });
        currentWidgetFile.setText(payload + "\n");
    }

    FileView {
        id: currentWidgetFile
        path: (typeof Caching !== "undefined" && Caching.runDir) ? (Caching.runDir + "/current_widget") : ""
        blockWrites: true
    }

    Connections {
        target: (typeof Caching !== "undefined") ? Caching : null
        function onRunDirChanged() {
            masterWindow.reportWidgetState();
        }
        function onPanelCommand(cmd, target, arg) {
            mainIpcHandler.handleCommand(String(cmd || ""), String(target || ""), String(arg || ""));
        }
    }

    IpcHandler {
        id: mainIpcHandler
        target: "main"

        function forceReload(): void {
            Quickshell.reload(true);
        }

        function clearNotifications(): void {
            NotificationManager.clearNotifications();
        }

        function embeddedSettings(action: string, tab: string): void {
            masterWindow.handleEmbeddedSettings(action || "toggle", tab || "");
        }

        function handleCommand(cmd: string, targetWidget: string, arg: string): void {
            cmd = cmd || "";
            targetWidget = targetWidget || "";
            arg = arg || "";

            if (cmd === "notifications" && targetWidget === "clear") {
                NotificationManager.clearNotifications();
                return;
            }

            let isSettingsCmd = cmd === "settings" || targetWidget === "settings";
            let isGuideCmd = cmd === "guide" || targetWidget === "guide";
            if (isSettingsCmd || isGuideCmd) {
                if (isGuideCmd) {
                    console.warn("'guide' is deprecated, use 'settings' instead");
                }
                let settingsAction = cmd === "close" ? "close" : (cmd === "open" ? "open" : "toggle");
                let settingsTab = (cmd === "settings" || cmd === "guide") ? targetWidget : arg;
                if (settingsTab === "settings" || settingsTab === "guide") settingsTab = "";
                masterWindow.handleEmbeddedSettings(settingsAction, settingsTab);
                return;
            }

            if (cmd === "launcher" || targetWidget === "launcher") {
                if (cmd === "close") {
                    LauncherController.hide();
                } else if (cmd === "open") {
                    ClipboardController.hide();
                    LauncherController.show();
                } else {
                    ClipboardController.hide();
                    LauncherController.toggle();
                }
                return;
            }

            if (cmd === "clipboard" || targetWidget === "clipboard" || cmd === "clip" || targetWidget === "clip") {
                if (cmd === "close") {
                    ClipboardController.hide();
                } else if (cmd === "open") {
                    LauncherController.hide();
                    ClipboardController.show();
                } else {
                    LauncherController.hide();
                    ClipboardController.toggle();
                }
                return;
            }

            if (cmd === "layout" || targetWidget === "layout" || cmd === "shelllayout" || targetWidget === "shelllayout") {
                if (cmd === "close") ShellLayoutEditorController.hide();
                else if (cmd === "open") ShellLayoutEditorController.show();
                else ShellLayoutEditorController.toggle();
                return;
            }

            if (cmd === "overlay" || targetWidget === "overlay" || cmd === "gamebar" || targetWidget === "gamebar") {
                if (cmd === "close") OverlayController.hide();
                else if (cmd === "open") OverlayController.show();
                else OverlayController.toggle();
                return;
            }

            if (cmd === "sidebar" || targetWidget === "sidebar" || cmd === "sidebarleft" || targetWidget === "sidebarleft") {
                if (cmd === "close") {
                    SidebarLeftController.hide();
                } else {
                    LauncherController.hide();
                    ClipboardController.hide();
                    DashboardController.hide();
                    if (cmd === "open") {
                        SidebarLeftController.show();
                    } else {
                        SidebarLeftController.toggle();
                    }
                }
                return;
            }

            if (cmd === "calendar" || targetWidget === "calendar") {
                if (cmd === "close") {
                    DashboardController.hide();
                } else {
                    LauncherController.hide();
                    ClipboardController.hide();
                    if (masterWindow.targetActive !== "hidden" && masterWindow.targetActive !== "guide") switchWidget("hidden", "");
                    if (cmd === "open") {
                        DashboardController.show();
                    } else {
                        DashboardController.toggle();
                    }
                }
                return;
            }

            if (cmd === "network" && targetWidget === "airplane") {
                let isAirplane = !Networking.wifiEnabled && !(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled);
                if (isAirplane) {
                    Networking.wifiEnabled = true;
                    if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = true;
                } else {
                    Networking.wifiEnabled = false;
                    if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = false;
                }
                return;
            }

            if (cmd === "bar" && targetWidget === "autohide") {
                let bar = Config.getSetting("bar", {});
                bar.autohide = !bar.autohide;
                Config.setSetting("bar", bar);
                return;
            }

            let effectivelyActive = masterWindow.targetActive;

            if (cmd === "close") {
                DashboardController.hide();
                if (typeof DockAppMenuController !== "undefined") {
                    DockAppMenuController.hide();
                }
                if (SettingsTestController.kind !== "") {
                    SettingsTestController.close();
                } else if (effectivelyActive !== "guide") {
                    switchWidget("hidden", "");
                }
            } else if (cmd === "toggle" || cmd === "open") {
                if ((targetWidget === "system" || targetWidget === "network" || targetWidget === "music" || targetWidget === "gamepad") && effectivelyActive === "guide" && masterWindow.isVisible) {
                    if (cmd === "toggle" && SettingsTestController.kind === targetWidget) {
                        SettingsTestController.close();
                    } else {
                        SettingsTestController.open(targetWidget);
                    }
                    return;
                }
                if (targetWidget === effectivelyActive) {
                    let currentItem = widgetCache[targetWidget] || widgetStack.currentItem;

                    if (arg !== "" && arg !== masterWindow.activeArg) {
                        masterWindow.activeArg = arg;
                        if (currentItem && currentItem.activeMode !== undefined) {
                            currentItem.activeMode = arg;
                        }
                        if (currentItem && currentItem.gotoTab !== undefined) {
                            currentItem.gotoTab(arg);
                        }
                    } else if (cmd === "toggle") {
                        switchWidget("hidden", "");
                    }
                } else if (getLayout(targetWidget)) {
                    switchWidget(targetWidget, arg);
                }
            } else if (getLayout(cmd)) {
                let legacyArg = targetWidget;

                if (cmd === effectivelyActive) {
                    let currentItem = widgetCache[cmd] || widgetStack.currentItem;
                    if (legacyArg !== "" && currentItem && currentItem.activeMode !== undefined && currentItem.activeMode !== legacyArg) {
                        currentItem.activeMode = legacyArg;
                    } else if (legacyArg !== "" && currentItem && currentItem.gotoTab !== undefined) {
                        currentItem.gotoTab(legacyArg);
                    } else {
                        switchWidget("hidden", "");
                    }
                } else {
                    switchWidget(cmd, legacyArg);
                }
            }
        }
    }

    WlrLayershell.namespace: "qs-master"
    // Below the bar (Overlay) so the top bar stays visible over the picker's
    // fullscreen wallpaper preview backdrop.
    WlrLayershell.layer: WlrLayer.Top

    exclusionMode: ExclusionMode.Ignore
    focusable: true

    implicitWidth: masterWindow.screen ? masterWindow.screen.width : 0
    implicitHeight: masterWindow.screen ? masterWindow.screen.height : 0

    visible: isVisible

    mask: Region {
        item: masterWindow.isCurrentDraggable ? maskContent : topBarHole
        intersection: masterWindow.isCurrentDraggable ? Intersection.Combine : Intersection.Xor
    }

    readonly property var _activeItem: widgetStack.currentItem
    readonly property real _itemAlpha: (_activeItem && _activeItem.introContent !== undefined) ? Number(_activeItem.introContent) : 1.0
    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !ThemeBackend.brutalUi && masterWindow.isVisible && masterWindow.currentActive !== "hidden" && masterWindow.currentActive !== "" && masterWindow.currentActive !== "wallpaper" && animContainer.width > 0 && animContainer.height > 0 && (!masterWindow.isClosing || _itemAlpha > 0.05)
    readonly property real nativeBlurRadius: masterWindow.currentActive === "system"
        ? Math.min(Math.max(ThemeBackend.borderRadius, Scaler.s(18)), Scaler.s(28))
        : ThemeBackend.clampedBorderRadius
    property Region nativeBlurRegion: Region {
        item: masterWindow.nativeBlurActive ? animContainer : null
        radius: masterWindow.nativeBlurRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && masterWindow.nativeBlurActive) ? masterWindow.nativeBlurRegion : null

    property var rawBarSettings: (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : ({})
    property string barPosition: (rawBarSettings && rawBarSettings.position !== undefined) ? rawBarSettings.position : "top"
    property bool barAutohide: (rawBarSettings && rawBarSettings.autohide !== undefined) ? Boolean(rawBarSettings.autohide) : false

    property var settingsHandler: null

    // Minimize = hide the panel but keep Settings loaded so the next
    // "settings" command restores it instead of re-opening/closing anew.
    function minimizeSettings() {
        if (masterWindow.targetActive !== "guide") return;
        masterWindow.settingsMinimized = true;
        masterWindow.isVisible = false;
    }

    function handleEmbeddedSettings(action, tab) {
        if (typeof masterWindow.settingsHandler === "function") {
            masterWindow.settingsHandler(action, tab);
            return;
        }
        if (masterWindow.settingsMinimized && action !== "close") {
            masterWindow.settingsMinimized = false;
            masterWindow.isVisible = true;
            return;
        }
        let isOpen = masterWindow.targetActive === "guide";
        if (action === "close") {
            if (isOpen) switchWidget("hidden", "");
            return;
        }
        if (!isOpen) {
            let t = getLayout("guide");
            if (t) switchWidget("guide", tab);
            return;
        }
        let item = widgetCache["guide"] || widgetStack.currentItem;
        if (tab !== "" && (action === "open" || tab !== masterWindow.activeArg)) {
            masterWindow.activeArg = tab;
            if (item && item.gotoTab !== undefined) item.gotoTab(tab);
        } else if (action === "toggle") {
            switchWidget("hidden", "");
        }
    }

    readonly property bool isFullscreenActive: {
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace) {
                return Boolean(Hyprland.focusedWorkspace.hasFullscreen || (Hyprland.activeToplevel && Hyprland.activeToplevel.fullscreen));
            }
        } catch (e) {}
        return false;
    }

    readonly property bool isBarEffectivelyHidden: barAutohide || isFullscreenActive
    readonly property bool screenReady: masterWindow.width >= 100 && masterWindow.height >= 100
    readonly property bool isCurrentDraggable: {
        let t = getLayout(masterWindow.currentActive);
        return Boolean(t && t.draggable);
    }

    Item {
        id: maskContent
        x: masterWindow._animX
        y: masterWindow._animY
        width: masterWindow._animW
        height: masterWindow._animH
    }

    Item {
        id: topBarHole

        property real thicknessRatio: {
            let h = (masterWindow.rawBarSettings && masterWindow.rawBarSettings.height !== undefined) ? Number(masterWindow.rawBarSettings.height) : 40;
            if (isNaN(h)) h = 40;
            return Math.max(28, Math.min(48, h)) / 40;
        }
        property int barThickness: Math.round(48 * thicknessRatio)
        property string bp: masterWindow.barPosition
        property bool activeBar: !masterWindow.isFullscreenActive && (!masterWindow.barAutohide || (masterWindow.currentActive !== "hidden" && masterWindow.currentActive !== "guide" && masterWindow.currentActive !== "wallpaper"))

        property bool overlapTopLeft: masterWindow.currentActive !== "hidden" && masterWindow._animX < 10 && masterWindow._animY < barThickness
        property bool overlapTopRight: masterWindow.currentActive !== "hidden" && (masterWindow._animX + masterWindow._animW) > (masterWindow.width - 10) && masterWindow._animY < barThickness
        property bool overlapBottomLeft: masterWindow.currentActive !== "hidden" && masterWindow._animX < 10 && (masterWindow._animY + masterWindow._animH) > (masterWindow.height - barThickness)
        property bool overlapBottomRight: masterWindow.currentActive !== "hidden" && (masterWindow._animX + masterWindow._animW) > (masterWindow.width - 10) && (masterWindow._animY + masterWindow._animH) > (masterWindow.height - barThickness)

        x: {
            if (!activeBar) return 0;
            if (bp === "left") return 0;
            if (bp === "right") return masterWindow.width - barThickness;
            if (overlapTopLeft && bp === "top") return masterWindow._animW;
            if (overlapBottomLeft && bp === "bottom") return masterWindow._animW;
            return 0;
        }

        y: {
            if (!activeBar) return 0;
            if (bp === "top") return 0;
            if (bp === "bottom") return masterWindow.height - barThickness;
            if (overlapTopLeft && bp === "left") return masterWindow._animH;
            if (overlapTopRight && bp === "right") return masterWindow._animH;
            return 0;
        }

        width: {
            if (!activeBar) return 0;
            if (bp === "left" || bp === "right") return barThickness;
            let w = masterWindow.width;
            if (overlapTopLeft && bp === "top") w -= masterWindow._animW;
            if (overlapTopRight && bp === "top") w -= masterWindow._animW;
            if (overlapBottomLeft && bp === "bottom") w -= masterWindow._animW;
            if (overlapBottomRight && bp === "bottom") w -= masterWindow._animW;
            return Math.max(0, w);
        }

        height: {
            if (!activeBar) return 0;
            if (bp === "top" || bp === "bottom") return barThickness;
            let h = masterWindow.height;
            if (overlapTopLeft && bp === "left") h -= masterWindow._animH;
            if (overlapBottomLeft && bp === "left") h -= masterWindow._animH;
            if (overlapTopRight && bp === "right") h -= masterWindow._animH;
            if (overlapBottomRight && bp === "right") h -= masterWindow._animH;
            return Math.max(0, h);
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: masterWindow.isVisible && !masterWindow.isCurrentDraggable && !masterWindow.isClosing && masterWindow.targetActive !== "guide"
        onClicked: switchWidget("hidden", "")
    }

    Item {
        id: preloaderContainer
        visible: false
    }

    property var widgetCache: ({})
    property var componentCache: ({})

    function widgetNameForItem(item) {
        for (let name in widgetCache) {
            if (widgetCache[name] === item) return name;
        }
        return null;
    }

    function ensureWidgetItem(name, t) {
        let cached = widgetCache[name];
        if (cached) return cached;

        let comp = componentCache[name];
        if (!comp) {
            comp = typeof t.comp === "string" ? Qt.createComponent(t.comp) : t.comp;
            if (comp) componentCache[name] = comp;
        }
        if (!comp) return null;

        if (comp.status === Component.Loading) return null;
        if (comp.status === Component.Error) {
            if (!masterWindow.warnedComponents[name]) {
                masterWindow.warnedComponents[name] = true;
                console.warn("Widget component failed to load:", name, comp.errorString());
            }
            // Evict the broken component so the next switch re-creates it
            // from disk (e.g. after the QML error is fixed) instead of
            // serving the cached error forever.
            delete componentCache[name];
            return null;
        }

        let item = comp.createObject(preloaderContainer);
        if (item) {
            item.visible = false;
            widgetCache[name] = item;
        }
        return item;
    }

    Component.onCompleted: {
        applyConfigSettings();
        reportWidgetState();
    }

    property int preloadStep: 0
    Timer {
        id: idlePreloadTimer
        interval: 1400
        running: false
        repeat: false
        onTriggered: {
            if (masterWindow.currentActive !== "hidden") return;
            const queue = ["volume", "brightness"];
            if (masterWindow.preloadStep < queue.length) {
                let name = queue[masterWindow.preloadStep++];
                let t = getLayout(name);
                if (t) ensureWidgetItem(name, t);
                if (masterWindow.preloadStep < queue.length) {
                    interval = 450;
                    restart();
                }
            }
        }
    }

    function evictWidgetCache() {
        if (masterWindow.currentActive !== "hidden" || masterWindow.isVisible) return;
        let keepAlive = {
            "system": true,
            "volume": true,
            "brightness": true,
            "network": true,
            "music": true,
            "notifications": true
        };
        for (let k in widgetCache) {
            if (keepAlive[k]) continue;
            let it = widgetCache[k];
            if (it && it !== widgetStack.currentItem) {
                it.visible = false;
                it.destroy();
                delete widgetCache[k];
            }
        }
    }

    Timer {
        id: cacheEvictTimer
        interval: 180000
        repeat: false
        onTriggered: masterWindow.evictWidgetCache()
    }

    Component.onDestruction: {
        if (typeof Caching !== "undefined" && Caching.runDir) {
            currentWidgetFile.setText("{\"widget\":\"hidden\",\"screen\":\"\"}\n");
        }
    }

    property string targetActive: "hidden"
    property string currentActive: "hidden"

    onCurrentActiveChanged: {
        reportWidgetState();
        if (currentActive === "hidden") cacheEvictTimer.restart();
        else cacheEvictTimer.stop();
        if (rawBarSettings && rawBarSettings.engine === "iris" && rawBarSettings.enabled !== false) {
            const parts = String(Quickshell.shellPath("../../modes/win11/iris-bar-standalone.qml") || "").replace(/^file:\/\//, "").split("/");
            const norm = [];
            for (let i = 0; i < parts.length; i++) {
                const seg = parts[i];
                if (!seg || seg === ".") continue;
                if (seg === "..") { if (norm.length > 0) norm.pop(); }
                else norm.push(seg);
            }
            Quickshell.execDetached([
                "quickshell", "-p",
                "/" + norm.join("/"),
                "ipc", "call", "serpPill", "setMusicOpen", currentActive === "music" ? "true" : "false"
            ]);
        }
    }

    onScreenChanged: {
        applyConfigSettings();
        if (currentActive !== "hidden") {
            reportWidgetState();
        }
    }

    property bool isVisible: false
    property bool isClosing: false
    property bool settingsMinimized: false
    property string activeArg: ""
    property bool disableMorph: true
    property int switchGeneration: 0
    // Bounded retries for executeSwitch() deferred layout/item loads.
    // Without a cap, a widget component that fails to load (e.g. a QML
    // syntax error) spins a callLater retry loop forever at full CPU.
    property int switchRetryCount: 0
    property var warnedComponents: ({})
    property bool userMoved: false

    property int morphDuration:       300
    property int morphDurationSwitch: 300
    property int exitDuration:        180

    property real _animW: 1
    property real _animH: 1
    property real _animX: 0
    property real _animY: 0

    property real _stageW: 1
    property real _stageH: 1
    property real _stageK: 1.0
    property bool settingsTestOverlayActive: false
    property bool allowTestOverflow: false

    property real globalUiScale: 1.0
    property real popupScale: 1.0
    property bool panelBelowBar: true

    // Breathing room between the bar and full-height panels (system,
    // notifications). Keep this in sync with SidebarLeft's panelTopMargin so
    // both side panels line up below the bar.
    // Readable gap from settings.json (`general.panelGapPx`), defaulting to 10px.
    readonly property int panelBarGapPx: {
        let sc = masterWindow.globalUiScale || 1.0;
        let v;
        if (typeof Config !== "undefined") {
            if (Config.rawSettings && Config.rawSettings.general) {
                v = Config.rawSettings.general.panelGapPx;
            }
            if (v === undefined) {
                let g = Config.getSetting("general", null);
                if (g) v = g.panelGapPx;
            }
        }
        if (v === undefined) v = 10;
        let n = Number(v);
        if (isNaN(n) || n < 0 || n > 36) n = 10;
        return Math.round(n * sc);
    }

    readonly property int barThicknessPx: {
        let sc = masterWindow.globalUiScale || 1.0;
        if (rawBarSettings && rawBarSettings.engine === "iris" && rawBarSettings.enabled !== false) {
            return Math.round(78 * sc) + masterWindow.panelBarGapPx;
        }
        let h = (rawBarSettings && rawBarSettings.height !== undefined) ? Number(rawBarSettings.height) : 40;
        if (isNaN(h)) h = 40;
        h = Math.max(28, Math.min(48, h));
        let st = rawBarSettings ? rawBarSettings.style : undefined;
        let isFill = false;
        if (typeof st === "string") {
            isFill = st === "fill";
        } else if (st && typeof st === "object") {
            isFill = Boolean(st.fill || st.mode === "fill");
        }
        let edgeInset = isFill ? 0 : 4;
        return Math.round((h + edgeInset) * sc) + masterWindow.panelBarGapPx;
    }

    Loader {
        id: osdPopupsLoader
        active: !masterWindow.suppressNotificationPopups && NotificationManager.activePopupsModel.count > 0
        sourceComponent: Notifs.NotificationPopups {}
    }

    function applyConfigSettings() {
        let parsed = (typeof Config !== "undefined" && Config.rawSettings) ? Config.rawSettings : {};
        let sVal = undefined;

        if (parsed.general && parsed.general.uiScale !== undefined) {
            sVal = parsed.general.uiScale;
        } else if (parsed.uiScale !== undefined) {
            sVal = parsed.uiScale;
        }

        let targetScale = (sVal !== undefined && typeof sVal === "number" && !isNaN(sVal) && sVal > 0) ? sVal : 1.0;
        if (masterWindow.globalUiScale !== targetScale) {
            masterWindow.globalUiScale = targetScale;
        }

        let ps = (parsed.general && parsed.general.popupScale !== undefined) ? Number(parsed.general.popupScale) : 1.0;
        if (!isNaN(ps)) {
            ps = Math.max(0.6, Math.min(1.3, ps));
            if (masterWindow.popupScale !== ps) {
                masterWindow.popupScale = ps;
            }
        }

        let pb = (parsed.general && parsed.general.panelBelowBar !== undefined) ? Boolean(parsed.general.panelBelowBar) : true;
        if (masterWindow.panelBelowBar !== pb) {
            masterWindow.panelBelowBar = pb;
        }

        let b = parsed.bar || {};
        masterWindow.rawBarSettings = b;
        if (b.position !== undefined) masterWindow.barPosition = b.position;
        if (b.autohide !== undefined) masterWindow.barAutohide = Boolean(b.autohide);
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() {
            masterWindow.applyConfigSettings();
        }
    }

    function popupScaleFor(name) {
        if (name === "network" || name === "volume" || name === "brightness" || name === "music") return masterWindow.popupScale;
        return 1.0;
    }

    function getLayout(name) {
        let bp = masterWindow.barPosition;
        let isBarRevealingOverlay = name !== "hidden" && name !== "guide" && name !== "wallpaper";
        let effHidden = masterWindow.isFullscreenActive || (masterWindow.barAutohide && !isBarRevealingOverlay);
        let scrW = masterWindow.screen ? masterWindow.screen.width : masterWindow.width;
        let scrH = masterWindow.screen ? masterWindow.screen.height : masterWindow.height;

        let result = Registry.getLayout(name, 0, 0, scrW, scrH, masterWindow.globalUiScale * popupScaleFor(name), bp);
        if (!result) return null;

        if (name === "system" && typeof Config !== "undefined") {
            let sp = Config.getSetting("syspanel", {}) || {};
            if (Number(sp.width) >= 340) {
                result.w = Math.round(Number(sp.width) * masterWindow.globalUiScale * popupScaleFor(name));
            }
            let gap = masterWindow.panelBarGapPx;
            let side = sp.position;
            if (side !== "left" && side !== "right") side = (bp === "right") ? "left" : "right";
            result.rx = (side === "left") ? gap : Math.max(gap, scrW - result.w - gap);
        }

        // Full-height panels (system, notifications) float below the bar and
        // keep the same edge gap as the sidebars instead of touching the
        // screen edges, so all four corners stay visible.
        if ((name === "system" || name === "notifications") && !effHidden && masterWindow.panelBelowBar) {
            let bt = masterWindow.barThicknessPx;
            let edgeGap = masterWindow.panelBarGapPx;
            if (bp === "top") {
                result.ry = bt;
                result.h = scrH - bt - edgeGap;
            } else if (bp === "bottom") {
                result.ry = edgeGap;
                result.h = scrH - bt - edgeGap;
            } else if (bp === "left") {
                result.ry = edgeGap;
                result.h = scrH - 2 * edgeGap;
                if (result.rx < bt) result.rx = bt;
                if (result.rx + result.w > scrW - edgeGap) result.w = Math.max(340, scrW - result.rx - edgeGap);
            } else if (bp === "right") {
                result.ry = edgeGap;
                result.h = scrH - 2 * edgeGap;
                if (result.rx + result.w > scrW - bt) result.rx = Math.max(edgeGap, scrW - bt - result.w);
            }
        }

        if (name === "music" && !effHidden && rawBarSettings && rawBarSettings.engine === "iris" && rawBarSettings.enabled !== false) {
            let sc = masterWindow.globalUiScale || 1.0;
            let edgeGap = masterWindow.panelBarGapPx;
            let topOffset = Math.round(64 * sc);
            result.rx = Math.round((scrW - result.w) / 2);
            result.ry = (bp === "bottom") ? Math.max(edgeGap, scrH - topOffset - result.h) : topOffset;
        } else if (["music", "network", "volume", "brightness", "gamepad"].includes(name) && !effHidden && masterWindow.panelBelowBar) {
            let bt = masterWindow.barThicknessPx;
            let edgeGap = masterWindow.panelBarGapPx;
            if (bp === "top" && result.ry < bt) {
                result.ry = bt;
            } else if (bp === "bottom" && result.ry + result.h > scrH - bt) {
                result.ry = Math.max(edgeGap, scrH - bt - result.h);
            }
        }

        let scale = masterWindow.globalUiScale || 1.0;
        let isFixed = (name === "guide" || name === "wallpaper" || name === "notifications" || name === "system" || name === "hidden");

        if (effHidden && !isFixed) {
            let offsetAdjustment = Math.round(46 * scale);
            let adjusted = {
                w: result.w,
                h: result.h,
                rx: result.rx,
                ry: result.ry,
                comp: result.comp,
                draggable: result.draggable
            };

            if (bp === "top") {
                adjusted.ry = Math.max(Math.round(6 * scale), result.ry - offsetAdjustment);
            } else if (bp === "bottom") {
                adjusted.ry = Math.min(masterWindow.height - result.h - Math.round(6 * scale), result.ry + offsetAdjustment);
            } else if (bp === "left") {
                adjusted.rx = Math.max(Math.round(6 * scale), result.rx - offsetAdjustment);
            } else if (bp === "right") {
                adjusted.rx = Math.min(masterWindow.width - result.w - Math.round(6 * scale), result.rx + offsetAdjustment);
            }

            return adjusted;
        }

        return result;
    }

    function recenterX(t, dynW) {
        let originalCenterX = t.rx + Math.floor(t.w / 2);
        return Math.floor(originalCenterX - (dynW / 2));
    }

    readonly property var targetLayout: {
        if (currentActive === "hidden" || currentActive === "") return null;
        if (!screenReady) return null;

        let t = getLayout(currentActive);
        if (!t || !t.w || !t.h || t.w < 10 || t.h < 10) return null;

        if (t.rx < -t.w - 50 || t.ry < -t.h - 50 ||
            t.rx > masterWindow.width + 50 || t.ry > masterWindow.height + 50) {
            return null;
        }

        let item = widgetCache[currentActive];
        let tw = t.w, th = t.h;
        if (item) {
            if (typeof item.targetMasterWidth === "number" && !isNaN(item.targetMasterWidth) && item.targetMasterWidth >= 50) {
                tw = item.targetMasterWidth;
            }
            if (typeof item.targetMasterHeight === "number" && !isNaN(item.targetMasterHeight) && item.targetMasterHeight >= 50) {
                th = item.targetMasterHeight;
            }
        }

        let isMax = !!(item && item.maximized);
        let x = (tw !== t.w) ? recenterX(t, tw) : t.rx;
        let y = t.ry;
        if (isMax) {
            x = Math.floor((masterWindow.width - tw) / 2);
            y = Math.floor((masterWindow.height - th) / 2);
        }
        if (currentActive === "wallpaper") {
            x = 0;
            y = 0;
        } else {
            x = Math.max(8, Math.min(masterWindow.width - tw - 8, x));
            y = Math.max(8, Math.min(masterWindow.height - th - 8, y));
        }
        return { x: x, y: y, w: tw, h: th, isMax: isMax };
    }

    onTargetLayoutChanged: {
        if (!targetLayout || masterWindow.currentActive === "hidden" || !masterWindow.isVisible) return;
        if (targetLayout.isMax || !masterWindow.userMoved || !masterWindow.isCurrentDraggable) {
            masterWindow._animX = targetLayout.x;
            masterWindow._animY = targetLayout.y;
        } else {
            masterWindow._animX = Math.max(s(8), Math.min(masterWindow.width - targetLayout.w - s(8), masterWindow._animX));
            masterWindow._animY = Math.max(s(8), Math.min(masterWindow.height - targetLayout.h - s(8), masterWindow._animY));
        }
        masterWindow._animW = targetLayout.w;
        masterWindow._animH = targetLayout.h;
        let stageK = masterWindow.popupScaleFor(masterWindow.currentActive);
        masterWindow._stageK = stageK;
        masterWindow._stageW = Math.round(targetLayout.w / stageK);
        masterWindow._stageH = Math.round(targetLayout.h / stageK);
    }

    onIsVisibleChanged: {
        if (isVisible) {
            widgetStack.forceActiveFocus();
        } else if (currentActive === "hidden" && !delayedClear.running) {
            for (let k in widgetCache) {
                let it = widgetCache[k];
                if (it) it.visible = false;
            }
        }
    }

    WallpaperLayerProvider {
        id: sharedGlassWallpaperProvider
        hostScreen: masterWindow.screen
        active: ThemeBackend.liquidGlass && !ThemeBackend.brutalUi
        followLiveUpdates: masterWindow.isVisible || masterWindow.isClosing
    }

    Item {
        id: animContainer
        readonly property Item glassWallpaperProvider: sharedGlassWallpaperProvider
        x: masterWindow._animX
        y: masterWindow._animY
        width: masterWindow._animW
        height: masterWindow._animH
        clip: !masterWindow.allowTestOverflow && !(widgetStack.currentItem && widgetStack.currentItem.editMode === true)

        DragHandler {
            id: windowDragHandler
            target: null
            acceptedButtons: Qt.LeftButton
            enabled: masterWindow.isCurrentDraggable && !masterWindow.allowTestOverflow

            property real startX: 0
            property real startY: 0

            onActiveChanged: {
                if (active) {
                    masterWindow.disableMorph = true;
                    startX = masterWindow._animX;
                    startY = masterWindow._animY;
                } else {
                    masterWindow.disableMorph = false;
                }
            }

            onTranslationChanged: {
                if (active) {
                    masterWindow.userMoved = true;
                    masterWindow._animX = startX + translation.x;
                    masterWindow._animY = startY + translation.y;
                }
            }
        }

        Item {
            id: contentStage
            width: masterWindow._stageW
            height: masterWindow._stageH
            x: (animContainer.width - width) / 2
            y: (animContainer.height - height) / 2
            transformOrigin: Item.Center

            readonly property bool isSideEdgePanel: masterWindow.currentActive === "system" || masterWindow.currentActive === "notifications"
            scale: (masterWindow.isVisible || isSideEdgePanel) ? masterWindow._stageK : 0.96 * masterWindow._stageK
            Behavior on scale {
                NumberAnimation {
                    duration: masterWindow.isVisible ? 280 : 160
                    easing.type: masterWindow.isVisible ? Easing.OutCubic : Easing.InCubic
                }
            }

            opacity: (masterWindow.isVisible || isSideEdgePanel) ? 1.0 : 0.0
            visible: masterWindow.isVisible || opacity > 0
            Behavior on opacity {
                NumberAnimation {
                    duration: masterWindow.isVisible ? 200 : 140
                    easing.type: Easing.OutCubic
                }
            }

            MouseArea { anchors.fill: parent }

            StackView {
                id: widgetStack
                anchors.fill: parent
                focus: true

                replaceEnter: null
                replaceExit: null
                pushEnter: null
                pushExit: null
                popEnter: null
                popExit: null

                Keys.onEscapePressed: (event) => {
                    switchWidget("hidden", "");
                    event.accepted = true;
                }

                onCurrentItemChanged: {
                    if (currentItem) currentItem.forceActiveFocus();
                }
            }
        }

        Behavior on x {
            enabled: !masterWindow.disableMorph
            NumberAnimation { duration: masterWindow.morphDuration; easing.type: Easing.OutCubic }
        }
        Behavior on y {
            enabled: !masterWindow.disableMorph
            NumberAnimation { duration: masterWindow.morphDuration; easing.type: Easing.OutCubic }
        }
        Behavior on width {
            enabled: !masterWindow.disableMorph
            NumberAnimation { duration: masterWindow.morphDuration; easing.type: Easing.OutCubic }
        }
        Behavior on height {
            enabled: !masterWindow.disableMorph
            NumberAnimation { duration: masterWindow.morphDuration; easing.type: Easing.OutCubic }
        }
    }

    function switchWidget(newWidget, arg) {
        if (newWidget !== "guide") masterWindow.settingsMinimized = false;
        if (masterWindow.settingsTestOverlayActive && newWidget === "hidden") {
            SettingsTestController.close();
            return;
        }
        if (newWidget === "hidden" && masterWindow.isClosing) return;

        masterWindow.switchGeneration++;
        masterWindow.switchRetryCount = 0;
        let gen = masterWindow.switchGeneration;
        masterWindow.targetActive = newWidget;

        if (newWidget !== "guide") {
            masterWindow.userMoved = false;
        }

        if (delayedClear.running) {
            delayedClear.stop();
        }
        if (exitSafetyTimer.running) {
            exitSafetyTimer.stop();
        }

        if (newWidget === "hidden") {
            if (currentActive !== "hidden" && !masterWindow.isClosing) {
                let closingGen = gen;
                masterWindow.isClosing = true;
                masterWindow.targetActive = "hidden";

                let activeItem = widgetCache[currentActive] || widgetStack.currentItem;

                let finalizeClose = function() {
                    if (closingGen !== masterWindow.switchGeneration) return;
                    masterWindow.isClosing = false;
                    masterWindow.currentActive = "hidden";
                    masterWindow.morphDuration = masterWindow.exitDuration;
                    masterWindow.disableMorph = true;
                    masterWindow.isVisible = false;

                    for (let k in widgetCache) {
                        let it = widgetCache[k];
                        if (it) it.visible = false;
                    }
                    reportWidgetState();
                };

                if (activeItem && typeof activeItem.startExit === "function") {
                    exitSafetyTimer.scheduledGeneration = closingGen;
                    exitSafetyTimer.restart();
                    activeItem.startExit(finalizeClose);
                } else {
                    finalizeClose();
                }
            }
        } else {
            DashboardController.hide();
            masterWindow.isClosing = false;
            let targetScreen = resolveTargetScreen();
            if (targetScreen && masterWindow.screen !== targetScreen) {
                masterWindow.screen = targetScreen;
            }
            executeSwitch(newWidget, arg, gen);
        }
    }

    // Deferred retry for executeSwitch when layout/item is not ready yet.
    // Returns false (and unwinds to hidden) once retries are exhausted, so
    // a permanently broken widget component cannot spin callLater forever.
    function scheduleSwitchRetry(newWidget, arg, gen) {
        if (gen !== masterWindow.switchGeneration) return false;
        if (++masterWindow.switchRetryCount > 120) {
            masterWindow.switchRetryCount = 0;
            switchWidget("hidden", "");
            return false;
        }
        Qt.callLater(function() {
            if (gen === masterWindow.switchGeneration) {
                executeSwitch(newWidget, arg, gen);
            }
        });
        return true;
    }

    function executeSwitch(newWidget, arg, gen) {
        if (gen !== masterWindow.switchGeneration || newWidget === "hidden") return;

        let targetScreen = resolveTargetScreen();
        if (targetScreen && masterWindow.screen !== targetScreen) {
            masterWindow.screen = targetScreen;
        }

        let t = getLayout(newWidget);
        if (!t || !t.w || !t.h || t.w < 10 || t.h < 10) {
            scheduleSwitchRetry(newWidget, arg, gen);
            return;
        }

        let cachedItem = ensureWidgetItem(newWidget, t);
        if (!cachedItem) {
            scheduleSwitchRetry(newWidget, arg, gen);
            return;
        }
        masterWindow.switchRetryCount = 0;

        if (gen !== masterWindow.switchGeneration) return;

        if (cachedItem.targetMasterWidth !== undefined)  cachedItem.targetMasterWidth  = t.w;
        if (cachedItem.targetMasterHeight !== undefined) cachedItem.targetMasterHeight = t.h;

        let isComingFromHidden = (!masterWindow.isVisible || widgetStack.currentItem === null || masterWindow.currentActive === "hidden");

        masterWindow.currentActive = newWidget;
        masterWindow.activeArg = arg;

        let finalW = (typeof cachedItem.targetMasterWidth === "number" && cachedItem.targetMasterWidth >= 50) ? cachedItem.targetMasterWidth : t.w;
        let finalH = (typeof cachedItem.targetMasterHeight === "number" && cachedItem.targetMasterHeight >= 50) ? cachedItem.targetMasterHeight : t.h;
        let finalX = (finalW !== t.w) ? recenterX(t, finalW) : t.rx;
        let finalY = t.ry;

        if (!masterWindow.userMoved || !masterWindow.isCurrentDraggable) {
            masterWindow._animX = finalX;
            masterWindow._animY = finalY;
        }
        masterWindow._animW = finalW;
        masterWindow._animH = finalH;
        let stageK = masterWindow.popupScaleFor(newWidget);
        masterWindow._stageK = stageK;
        masterWindow._stageW = Math.round(finalW / stageK);
        masterWindow._stageH = Math.round(finalH / stageK);

        if (isComingFromHidden) {
            masterWindow.disableMorph = true;
        } else {
            masterWindow.morphDuration = masterWindow.morphDurationSwitch;
            masterWindow.disableMorph = false;
        }

        if (newWidget === "wallpaper" && cachedItem.widgetArg !== undefined) cachedItem.widgetArg = arg;
        if (newWidget === "wallpaper" && cachedItem.refreshForDisplay !== undefined) cachedItem.refreshForDisplay();
        if (arg !== "" && cachedItem.activeMode !== undefined) cachedItem.activeMode = arg;
        if (arg !== "" && cachedItem.gotoTab !== undefined) cachedItem.gotoTab(arg);

        if (widgetStack.currentItem !== cachedItem) {
            widgetStack.replace(cachedItem, {}, StackView.Immediate);
        }

        for (let k in widgetCache) {
            let it = widgetCache[k];
            if (!it) continue;
            if (it.exitCallback !== undefined) it.exitCallback = null;
            if (it !== cachedItem) it.visible = false;
        }
        let wasAlreadyVisible = (cachedItem.visible === true);
        cachedItem.visible = true;

        masterWindow.isVisible = true;
        if (wasAlreadyVisible && typeof cachedItem.resetAndPlayIntro === "function") {
            cachedItem.resetAndPlayIntro();
        }

        if (isComingFromHidden) {
            Qt.callLater(function() {
                if (gen === masterWindow.switchGeneration && masterWindow.isVisible && masterWindow.currentActive === newWidget) {
                    masterWindow.disableMorph = false;
                }
            });
        }
    }

    Timer {
        id: exitSafetyTimer
        interval: 420
        property int scheduledGeneration: -1
        onTriggered: {
            if (scheduledGeneration === masterWindow.switchGeneration && masterWindow.isClosing) {
                masterWindow.isClosing = false;
                masterWindow.currentActive = "hidden";
                masterWindow.morphDuration = masterWindow.exitDuration;
                masterWindow.disableMorph = true;
                masterWindow.isVisible = false;
                for (let k in widgetCache) {
                    let it = widgetCache[k];
                    if (it) it.visible = false;
                }
                reportWidgetState();
            }
        }
    }

    Timer {
        id: delayedClear
        interval: 260
        property int scheduledGeneration: -1
        onTriggered: {
            if (masterWindow.currentActive === "hidden" && scheduledGeneration === masterWindow.switchGeneration) {
                masterWindow.disableMorph = true;
                for (let k in widgetCache) {
                    let it = widgetCache[k];
                    if (it) it.visible = false;
                }
            }
        }
    }
}
