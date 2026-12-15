import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../reusables"
import "../reusables/display"
import "../"

Variants {
    model: Quickshell.screens

    delegate: Component {
        PanelWindow {
            id: barWindowRoot
            property bool useWaybar: {
                let dummy = configRevision;
                const eng = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar.engine : "";
                return eng === "waybar" || eng === "iris";
            }
            property bool barEnabled: {
                let dummy = configRevision;
                return (typeof Config === "undefined" || !Config.rawSettings || !Config.rawSettings.bar || Config.rawSettings.bar.enabled !== false);
            }
            property bool barFloating: {
                let dummy = configRevision;
                return (typeof Config === "undefined" || !Config.rawSettings || !Config.rawSettings.bar || Config.rawSettings.bar.floating !== false);
            }
            visible: barConfigReady && barEnabled && !useWaybar && !shouldHideForRedact

            property bool pendingReload: false
            property bool startupFilesReady: false
            property bool isRedacting: false

            property bool hideBarInRedactor: {
                let dummy = configRevision;
                if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.widgets && Config.rawSettings.widgets.hideBarInRedactor !== undefined) {
                    return Config.rawSettings.widgets.hideBarInRedactor;
                }
                if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.hideBarInRedactor !== undefined) {
                    return Config.rawSettings.bar.hideBarInRedactor;
                }
                return true;
            }

            property bool shouldHideForRedact: isRedacting && hideBarInRedactor

            property var activeToplevel: ToplevelManager.activeToplevel
            property bool isFullscreenActive: {
                if (!activeToplevel || !activeToplevel.fullscreen) return false;
                if (activeToplevel.screens && activeToplevel.screens.length > 0) {
                    return activeToplevel.screens.indexOf(barWindowRoot.screen) !== -1;
                }
                return true;
            }

            onIsFullscreenActiveChanged: {
                if (barWindowRoot.isFullscreenActive) {
                    OsdController.isFullscreen = true;
                } else if (!OsdController.screen || OsdController.screen === barWindowRoot.screen) {
                    OsdController.isFullscreen = false;
                }
            }

            WlrLayershell.namespace: "qs-bar"
            WlrLayershell.keyboardFocus: (barWindowRoot.isNotifOpen || barWindowRoot.isSysOpen)
                ? WlrKeyboardFocus.OnDemand
                : WlrKeyboardFocus.None

            // Overlay only while the wallpaper picker is open, so the bar stays
            // above it but disappears behind normal fullscreen apps/games.
            WlrLayershell.layer: (typeof Wallpaper !== "undefined" && Wallpaper.pickerOpen && !isFullscreenActive)
                ? WlrLayer.Overlay
                : WlrLayer.Top

            property int configRevision: 0

            Connections {
                target: (typeof Config !== "undefined") ? Config : null
                function onSettingsLoaded() {
                    barWindowRoot.configRevision++;
                }
                function onDataReadyChanged() {
                    barWindowRoot.configRevision++;
                }
                function onRawSettingsChanged() {
                    barWindowRoot.configRevision++;
                }
            }

            Component.onCompleted: {
                if (typeof Config !== "undefined" && Config.dataReady) {
                    barWindowRoot.configRevision++;
                }
                ShellSurfaces.register("bars", modelData.name, barWindowRoot);
            }

            Component.onDestruction: ShellSurfaces.unregister("bars", modelData.name, barWindowRoot)

            property string barStyle: {
                let dummy = configRevision;
                if (typeof Config === "undefined" || !Config.rawSettings || !Config.rawSettings.bar) return "modular";
                let s = Config.rawSettings.bar.style;
                if (typeof s === "string") return s;
                if (s && typeof s === "object") {
                    if (s.fill || s.mode === "fill") return "fill";
                    if (s.solid || s.mode === "solid") return "solid";
                }
                return "modular";
            }
            property bool isFill: barStyle === "fill"
            property bool isSolid: barStyle === "solid" || barStyle === "fill"
            property bool distinctPills: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.distinctPills !== undefined) ? Config.rawSettings.bar.distinctPills : false;
            }
            property bool centerByEdges: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.centerByEdges !== undefined) ? Config.rawSettings.bar.centerByEdges : true;
            }

            property bool barConfigReady: {
                let dummy = configRevision;
                if (typeof Config === "undefined") return true;
                if (Config.dataReady !== undefined) return Config.dataReady;
                return true;
            }

            property bool autohide: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.autohide !== undefined) ? Config.rawSettings.bar.autohide : false;
            }
            property int autohideTimeout: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.autohideTimeout !== undefined) ? Config.rawSettings.bar.autohideTimeout : 1000;
            }
            property real barOpacity: ThemeBackend.elementOpacity

            HoverHandler {
                id: barHover
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            }

            Timer {
                id: hideTimer
                interval: barWindowRoot.autohideTimeout
            }

            readonly property bool hasExternalOverlay: (typeof ShellSurfaces !== "undefined") && ShellSurfaces.hasOpenOverlay(barWindowRoot.screen ? barWindowRoot.screen.name : "")

            function checkHideTimer() {
                if (!barHover.hovered && !barWindowRoot.hasOpenWidget && !barWindowRoot.hasExternalOverlay && barWindowRoot.autohide) {
                    hideTimer.restart();
                } else {
                    hideTimer.stop();
                }
            }

            Connections {
                target: barHover
                function onHoveredChanged() { barWindowRoot.checkHideTimer(); }
            }

            onHasOpenWidgetChanged: checkHideTimer()
            onHasExternalOverlayChanged: checkHideTimer()

            property bool isRevealed: {
                if (shouldHideForRedact || isFullscreenActive) return false;
                if (!autohide) return true;
                if (barHover.hovered) return true;
                if (hasOpenWidget || hasExternalOverlay) return true;
                if (hideTimer.running) return true;
                return false;
            }

            Timer {
                interval: 50
                running: true
                onTriggered: barWindowRoot.startupFilesReady = true
            }

            Connections {
                target: WidgetSync
                function onRedactModeChanged(monitor, active) {
                    let name = barWindowRoot.screen ? barWindowRoot.screen.name : "";
                    if (monitor === name || monitor === name.replace(/[^a-zA-Z0-9_-]/g, "_")) barWindowRoot.isRedacting = active;
                }
            }

            IpcHandler {
                target: "topbar"
                function setRedactMode(active: string): void {
                    barWindowRoot.isRedacting = (active === "true" || active === "1");
                }
                function forceReload() {
                    Quickshell.reload(true)
                }
                function queueReload() {
                    if (!barWindowRoot.isNotifOpen && !barWindowRoot.isSysOpen) {
                        Quickshell.reload(true)
                    } else {
                        barWindowRoot.pendingReload = true
                    }
                }
                function toggleUpdate() {
                    let target = null;
                    let layout = barWindowRoot.isVertical ? verticalLoader.item : horizontalLoader.item;
                    if (layout) target = layout.getWidget("left");
                    if (target && typeof target.toggleUpdate === "function") {
                        target.toggleUpdate();
                    }
                }
            }

            required property var modelData
            screen: modelData

            property string barPosition: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.position !== undefined) ? Config.rawSettings.bar.position : "top";
            }
            property bool positionChanging: false

            property real barWidthPercent: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.width !== undefined) ? Config.rawSettings.bar.width : 100;
            }
            property real edgePadding: !isFill ? (barFloating ? s(6) : (autohide ? s(4) : 0)) : 0
            property real effectiveBarWidth: Math.round(isVertical ? barWindowRoot.width : ((barWindowRoot.width - (autohide ? edgePadding * 2 : 0)) * (barWidthPercent / 100.0)))
            property real horizontalOffset: Math.round(isVertical ? 0 : ((barWindowRoot.width - effectiveBarWidth) / 2))

            property real effectiveBarHeight: Math.round(!isVertical ? barWindowRoot.height : ((barWindowRoot.height - (autohide ? edgePadding * 2 : 0)) * (barWidthPercent / 100.0)))
            property real verticalOffset: Math.round(!isVertical ? 0 : ((barWindowRoot.height - effectiveBarHeight) / 2))

            readonly property var horizontalLayout: horizontalLoader.item
            readonly property var verticalLayout: verticalLoader.item

            property real currentBarMinX: (horizontalLayout && horizontalLayout.dynamicMaxX > horizontalLayout.dynamicMinX) ? horizontalLayout.dynamicMinX : horizontalOffset
            property real currentBarMaxX: (horizontalLayout && horizontalLayout.dynamicMaxX > horizontalLayout.dynamicMinX) ? horizontalLayout.dynamicMaxX : (horizontalOffset + effectiveBarWidth)

            property real currentBarMinY: (verticalLayout && verticalLayout.dynamicMaxY > verticalLayout.dynamicMinY) ? verticalLayout.dynamicMinY : verticalOffset
            property real currentBarMaxY: (verticalLayout && verticalLayout.dynamicMaxY > verticalLayout.dynamicMinY) ? verticalLayout.dynamicMaxY : (verticalOffset + effectiveBarHeight)

            property bool fillAttached: isFill && (isVertical
                ? (currentBarMinY > 0.5 || currentBarMaxY < barWindowRoot.height - 0.5)
                : (currentBarMinX > 0.5 || currentBarMaxX < barWindowRoot.width - 0.5))

            Timer {
                id: positionChangeTimer
                interval: 200
                onTriggered: barWindowRoot.positionChanging = false
            }

            onBarPositionChanged: {
                barWindowRoot.positionChanging = true;
                positionChangeTimer.restart();
            }

            property bool isVertical: barPosition === "left" || barPosition === "right"

            property real baseScale: Scaler.baseScale

            function s(val) {
                return Math.round(Scaler.s(val));
            }

            readonly property real baseThickness: 40
            readonly property real minThickness: 28
            readonly property real maxThickness: 48
            property real thicknessSetting: {
                let dummy = configRevision;
                let v = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.height !== undefined) ? Number(Config.rawSettings.bar.height) : baseThickness;
                if (isNaN(v)) v = baseThickness;
                return Math.max(minThickness, Math.min(maxThickness, v));
            }
            property real contentRatio: thicknessSetting / baseThickness

            function cs(val) {
                return Math.round(Scaler.s(val) * contentRatio);
            }

            property string cornerStyle: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.cornerStyle !== undefined)
                    ? String(Config.rawSettings.bar.cornerStyle) : "float";
            }
            property int customRounding: {
                let dummy = configRevision;
                return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.rounding !== undefined)
                    ? Number(Config.rawSettings.bar.rounding) : -1;
            }
            property int barHeight: s(thicknessSetting)
            property real cornerRadius: {
                if (customRounding >= 0) return s(customRounding);
                if (cornerStyle === "hug") return Math.round(barHeight / 2);
                if (cornerStyle === "rect") return 0;
                if (cornerStyle === "card") return s(8);
                return s(12);
            }

            property real baseOffsetY: {
                if (barPosition === "bottom") {
                    return isFill ? (barWindowRoot.height - barWindowRoot.barHeight) : (barWindowRoot.height - barWindowRoot.barHeight - edgePadding);
                } else {
                    return isFill ? 0 : edgePadding;
                }
            }

            anchors {
                top: barPosition === "top" || barWindowRoot.isVertical
                bottom: barPosition === "bottom" || barWindowRoot.isVertical
                left: barPosition === "left" || !barWindowRoot.isVertical
                right: barPosition === "right" || !barWindowRoot.isVertical
            }

            implicitHeight: barWindowRoot.isVertical ? 0 : (barHeight + (isFill ? cornerRadius : edgePadding))
            implicitWidth: barWindowRoot.isVertical ? (barHeight + (isFill ? cornerRadius : edgePadding)) : 0

            margins {
                top: isFill ? 0 : (barPosition === "bottom" ? 0 : (autohide ? 0 : s(4)))
                bottom: isFill ? 0 : (barPosition === "top" ? 0 : (autohide ? 0 : s(4)))
                left: isFill ? 0 : (barPosition === "right" ? 0 : (autohide ? 0 : s(4)))
                right: isFill ? 0 : (barPosition === "left" ? 0 : (autohide ? 0 : s(4)))
            }

            exclusiveZone: (!barConfigReady || autohide || shouldHideForRedact)
                ? 0
                : (barHeight + (isFill ? 0 : (edgePadding + s(2))))
            color: "transparent"

            Item { id: emptyBlurMask; width: 0; height: 0; visible: false }
            readonly property var _activeBarLayout: barWindowRoot.isVertical ? verticalLoader.item : horizontalLoader.item
            readonly property var _blurItems: (_activeBarLayout && _activeBarLayout.nativeBlurItems) ? _activeBarLayout.nativeBlurItems : []
            readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !ThemeBackend.brutalUi && barWindowRoot.visible && barWindowRoot.isRevealed && !barWindowRoot.positionChanging && !barWindowRoot.isFullscreenActive

            function _blurItemAt(idx) {
                return (barWindowRoot.nativeBlurActive && idx < barWindowRoot._blurItems.length) ? barWindowRoot._blurItems[idx] : emptyBlurMask;
            }
            function _blurRadiusAt(idx) {
                if (!barWindowRoot.nativeBlurActive || idx >= barWindowRoot._blurItems.length) return 0;
                const it = barWindowRoot._blurItems[idx];
                return (it && it.radius !== undefined) ? it.radius : 0;
            }

            property Region nativeBlurRegion: Region {
                Region { item: barWindowRoot._blurItemAt(0);  radius: barWindowRoot._blurRadiusAt(0) }
                Region { item: barWindowRoot._blurItemAt(1);  radius: barWindowRoot._blurRadiusAt(1) }
                Region { item: barWindowRoot._blurItemAt(2);  radius: barWindowRoot._blurRadiusAt(2) }
                Region { item: barWindowRoot._blurItemAt(3);  radius: barWindowRoot._blurRadiusAt(3) }
                Region { item: barWindowRoot._blurItemAt(4);  radius: barWindowRoot._blurRadiusAt(4) }
                Region { item: barWindowRoot._blurItemAt(5);  radius: barWindowRoot._blurRadiusAt(5) }
                Region { item: barWindowRoot._blurItemAt(6);  radius: barWindowRoot._blurRadiusAt(6) }
                Region { item: barWindowRoot._blurItemAt(7);  radius: barWindowRoot._blurRadiusAt(7) }
                Region { item: barWindowRoot._blurItemAt(8);  radius: barWindowRoot._blurRadiusAt(8) }
                Region { item: barWindowRoot._blurItemAt(9);  radius: barWindowRoot._blurRadiusAt(9) }
                Region { item: barWindowRoot._blurItemAt(10); radius: barWindowRoot._blurRadiusAt(10) }
                Region { item: barWindowRoot._blurItemAt(11); radius: barWindowRoot._blurRadiusAt(11) }
                Region { item: barWindowRoot._blurItemAt(12); radius: barWindowRoot._blurRadiusAt(12) }
                Region { item: barWindowRoot._blurItemAt(13); radius: barWindowRoot._blurRadiusAt(13) }
                Region { item: barWindowRoot._blurItemAt(14); radius: barWindowRoot._blurRadiusAt(14) }
                Region { item: barWindowRoot._blurItemAt(15); radius: barWindowRoot._blurRadiusAt(15) }
            }

            property bool _blurCommitPulse: false
            BackgroundEffect.blurRegion: (ThemeBackend.niriSession && barWindowRoot.nativeBlurActive && !barWindowRoot._blurCommitPulse) ? barWindowRoot.nativeBlurRegion : null

            Timer {
                id: blurCommitTimer
                interval: 60
                repeat: false
                onTriggered: {
                    if (ThemeBackend.niriSession && barWindowRoot.nativeBlurActive) {
                        barWindowRoot._blurCommitPulse = true;
                        Qt.callLater(() => { barWindowRoot._blurCommitPulse = false; });
                    }
                }
            }
            on_BlurItemsChanged: if (ThemeBackend.niriSession && nativeBlurActive) blurCommitTimer.restart()

            readonly property bool isHiddenAutohide: autohide && !isRevealed
            readonly property bool showFillCornerMask: isFill && !fillAttached && !isHiddenAutohide && !shouldHideForRedact && !isFullscreenActive
            property real activeMaskHeight: (shouldHideForRedact || isFullscreenActive) ? 0 : (isHiddenAutohide ? s(2) : (isVertical ? (isFill ? barWindowRoot.height : (effectiveBarHeight + edgePadding * 2)) : (isFill ? (barHeight + cornerRadius) : (barHeight + edgePadding))))
            property real activeMaskWidth: (shouldHideForRedact || isFullscreenActive) ? 0 : (isHiddenAutohide ? s(2) : (isVertical ? (isFill ? (barHeight + cornerRadius) : (barHeight + edgePadding)) : (isFill ? barWindowRoot.width : (effectiveBarWidth + edgePadding * 2))))

            mask: Region {
                Region {
                    x: barWindowRoot.isVertical ? (barWindowRoot.barPosition === "right" ? (barWindowRoot.width - barWindowRoot.activeMaskWidth) : 0) : barWindowRoot.currentBarMinX
                    y: barWindowRoot.isVertical ? barWindowRoot.currentBarMinY : (barWindowRoot.barPosition === "bottom" ? (barWindowRoot.isHiddenAutohide ? (barWindowRoot.height - barWindowRoot.activeMaskHeight) : barWindowRoot.baseOffsetY) : 0)
                    width: barWindowRoot.isVertical ? barWindowRoot.activeMaskWidth : (barWindowRoot.currentBarMaxX - barWindowRoot.currentBarMinX)
                    height: barWindowRoot.isVertical ? (barWindowRoot.currentBarMaxY - barWindowRoot.currentBarMinY) : ((barWindowRoot.isFill && !barWindowRoot.isHiddenAutohide && !barWindowRoot.shouldHideForRedact && !barWindowRoot.isFullscreenActive) ? barWindowRoot.barHeight : barWindowRoot.activeMaskHeight)
                }
                Region {
                    x: barWindowRoot.isVertical ? (barWindowRoot.barPosition === "right" ? (barWindowRoot.width - barWindowRoot.barHeight - barWindowRoot.cornerRadius) : barWindowRoot.barHeight) : 0
                    y: barWindowRoot.isVertical ? 0 : (barWindowRoot.barPosition === "bottom" ? (barWindowRoot.baseOffsetY - barWindowRoot.cornerRadius) : (barWindowRoot.baseOffsetY + barWindowRoot.barHeight))
                    width: barWindowRoot.showFillCornerMask ? barWindowRoot.cornerRadius : 0
                    height: barWindowRoot.showFillCornerMask ? barWindowRoot.cornerRadius : 0
                }
                Region {
                    x: barWindowRoot.isVertical ? (barWindowRoot.barPosition === "right" ? (barWindowRoot.width - barWindowRoot.barHeight - barWindowRoot.cornerRadius) : barWindowRoot.barHeight) : (barWindowRoot.width - barWindowRoot.cornerRadius)
                    y: barWindowRoot.isVertical ? (barWindowRoot.height - barWindowRoot.cornerRadius) : (barWindowRoot.barPosition === "bottom" ? (barWindowRoot.baseOffsetY - barWindowRoot.cornerRadius) : (barWindowRoot.baseOffsetY + barWindowRoot.barHeight))
                    width: barWindowRoot.showFillCornerMask ? barWindowRoot.cornerRadius : 0
                    height: barWindowRoot.showFillCornerMask ? barWindowRoot.cornerRadius : 0
                }
            }

            property string activeWidget: ""
            property bool hasOpenWidget: false
            property bool isNotifOpen: activeWidget === "notifications"
            property bool isSysOpen: activeWidget === "system"

            onActiveWidgetChanged: {
                if (!barWindowRoot.isNotifOpen && !barWindowRoot.isSysOpen && barWindowRoot.pendingReload) {
                    barWindowRoot.pendingReload = false;
                    Quickshell.reload(true);
                }
            }

            FileView {
                id: widgetWatcher
                path: (barWindowRoot.startupFilesReady && Caching.runDir) ? (Caching.runDir + "/current_widget") : ""
                watchChanges: true
                onFileChanged: reload()
                onLoaded: {
                    let txt = text().trim();
                    let widget = "";
                    let targetScreen = "";

                    try {
                        let parsed = JSON.parse(txt);
                        if (parsed && typeof parsed === "object") {
                            widget = parsed.widget || "";
                            targetScreen = parsed.screen || "";
                        } else if (typeof parsed === "string") {
                            widget = parsed;
                        }
                    } catch (e) {
                        widget = txt;
                    }

                    let myScreenName = (barWindowRoot.screen && barWindowRoot.screen.name) ? barWindowRoot.screen.name : "";
                    let effectiveWidget = "";
                    let effectiveHasOpen = false;
                    if (!targetScreen || targetScreen === myScreenName) {
                        if (widget === "notifications" || widget === "system") {
                            effectiveWidget = widget;
                        }
                        if (widget && widget !== "hidden" && widget !== "guide" && widget !== "wallpaper") {
                            effectiveHasOpen = true;
                        }
                    }

                    if (barWindowRoot.activeWidget !== effectiveWidget) {
                        barWindowRoot.activeWidget = effectiveWidget;
                    }
                    if (barWindowRoot.hasOpenWidget !== effectiveHasOpen) {
                        barWindowRoot.hasOpenWidget = effectiveHasOpen;
                    }
                }
            }

            property bool isStartupReady: false
            Timer { interval: 10; running: true; onTriggered: barWindowRoot.isStartupReady = true }

            property bool startupCascadeFinished: false
            Timer { interval: 1050; running: true; onTriggered: barWindowRoot.startupCascadeFinished = true }

            property bool fastPollerLoaded: false
            property bool isDataReady: fastPollerLoaded
            Timer { interval: 400; running: true; onTriggered: barWindowRoot.isDataReady = true }

            WallpaperLayerProvider {
                id: barWallpaperProvider
                hostScreen: barWindowRoot.screen
                active: ThemeBackend.liquidGlass && !ThemeBackend.brutalUi
                followLiveUpdates: barWindowRoot.visible && !barWindowRoot.shouldHideForRedact && !barWindowRoot.isFullscreenActive
            }

            readonly property Item snapshotItem: isVertical ? verticalLoader : horizontalLoader

            Item {
                anchors.fill: parent
                readonly property Item glassWallpaperProvider: barWallpaperProvider

                Loader {
                    id: verticalLoader
                    anchors.fill: parent
                    active: barWindowRoot.isVertical
                    sourceComponent: Component {
                        SideBar {
                            id: verticalWrapper
                            barWindow: barWindowRoot
                            property real hideOffsetX: {
                                if (!barWindowRoot || barWindowRoot.isRevealed) return 0;
                                let offset = barWindowRoot.barHeight + barWindowRoot.edgePadding + barWindowRoot.s(10);
                                return barWindowRoot.barPosition === "right" ? offset : -offset;
                            }
                            readonly property real shiftX: sideShift.x
                            transform: Translate {
                                id: sideShift
                                x: verticalWrapper.hideOffsetX
                                Behavior on x {
                                    enabled: !barWindowRoot.positionChanging
                                    NumberAnimation { duration: 340; easing.type: Easing.OutExpo }
                                }
                            }
                        }
                    }
                }

                Loader {
                    id: horizontalLoader
                    anchors.fill: parent
                    active: !barWindowRoot.isVertical
                    sourceComponent: Component {
                        TopBar {
                            barWindow: barWindowRoot
                        }
                    }
                }
            }
        }
    }
}
