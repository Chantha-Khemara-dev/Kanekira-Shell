import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"
import "../reusables"
import "."

PanelWindow {
    id: dashboardWindow

    screen: DashboardController.screen

    WlrLayershell.namespace: "qs-dashboard"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: dashboardWindow.isOpen
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region { item: topBarHole; intersection: Intersection.Xor }

    property bool _blurCommitPulse: false
    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !content.useBrutalShell && content.calendarPopupStyle !== "solid" && content.calendarPopupStyle !== "minimal" && dashboardWindow.visible && panel.width > 0 && panel.height > 0 && dashboardWindow.animProgress > 0.05
    Item {
        id: panelBlurTarget
        x: Math.round(panel.x + revealShift.x)
        y: Math.round(panel.y + revealShift.y)
        width: Math.round(panel.width)
        height: Math.round(panel.height)
        enabled: false
    }
    property Region nativeBlurRegion: Region {
        item: dashboardWindow.nativeBlurActive ? panelBlurTarget : null
        radius: dashboardWindow.cornerRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && dashboardWindow.nativeBlurActive && !dashboardWindow._blurCommitPulse) ? dashboardWindow.nativeBlurRegion : null
    Timer {
        id: dashBlurSettleTimer
        interval: 60
        repeat: false
        onTriggered: {
            if (ThemeBackend.niriSession && dashboardWindow.nativeBlurActive) {
                dashboardWindow._blurCommitPulse = true;
                Qt.callLater(() => { dashboardWindow._blurCommitPulse = false; });
            }
        }
    }
    onAnimProgressChanged: if (animProgress >= 0.99 && ThemeBackend.niriSession && nativeBlurActive) dashBlurSettleTimer.restart()

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    property bool isOpen: DashboardController.isVisible
    property int configRevision: 0

    SpringProgress {
        id: reveal
        open: dashboardWindow.isOpen
        openDuration: dashboardWindow.attachToBar ? (dashboardWindow.barSmaller ? 340 : 280) : 200
        closeDuration: 140
        onActiveChanged: {
            if (!active) content.visible = false;
        }
    }

    readonly property real animProgress: reveal.value
    readonly property bool floatingReveal: !dashboardWindow.attachToBar

    visible: reveal.active

    function closeDashboard() {
        DashboardController.hide();
    }

    function grabInputFocus() {
        content.forceActiveFocus();
    }

    onIsOpenChanged: {
        if (typeof ShellSurfaces !== "undefined") ShellSurfaces.setOverlayOpen("dashboard", dashboardWindow.screen ? dashboardWindow.screen.name : "", isOpen);
        if (isOpen) {
            if (!content.visible) {
                content.visible = true;
            } else {
                content.restartOpen();
            }
            grabInputFocus();
            focusRetries = 0;
            focusTimer.restart();
        } else {
            focusTimer.stop();
        }
    }

    property int focusRetries: 0

    Timer {
        id: focusTimer
        interval: 60
        repeat: true
        onTriggered: {
            dashboardWindow.grabInputFocus();
            dashboardWindow.focusRetries++;
            if (dashboardWindow.focusRetries >= 4) stop();
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: dashboardWindow.isOpen
        onActivated: dashboardWindow.closeDashboard()
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() {
            DashboardController.hide();
            dashboardWindow.configRevision++;
        }
    }

    property var rawBarSettings: {
        let dummy = configRevision;
        return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : ({});
    }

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

    property string barPosition: {
        let dummy = configRevision;
        if (typeof Config === "undefined" || !Config.rawSettings || !Config.rawSettings.bar) return "top";
        return Config.rawSettings.bar.position || "top";
    }

    property bool barAutohide: (rawBarSettings && rawBarSettings.autohide !== undefined) ? Boolean(rawBarSettings.autohide) : false

    readonly property bool isOsdFullscreen: (typeof OsdController !== "undefined") ? Boolean(OsdController.isFullscreen) : false

    readonly property bool isToplevelFullscreen: {
        try {
            if (typeof ToplevelManager !== "undefined" && ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen) {
                let atl = ToplevelManager.activeToplevel;
                if (atl.screens && atl.screens.length > 0) {
                    return atl.screens.indexOf(dashboardWindow.screen) !== -1;
                }
                return true;
            }
        } catch (e) {}
        return false;
    }

    readonly property bool isHyprlandFullscreen: {
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace) {
                return Boolean(Hyprland.focusedWorkspace.hasFullscreen || (Hyprland.activeToplevel && Hyprland.activeToplevel.fullscreen));
            }
        } catch (e) {}
        return false;
    }

    readonly property bool isFullscreenActive: isOsdFullscreen || isToplevelFullscreen || isHyprlandFullscreen

    readonly property bool isBarEffectivelyHidden: isFullscreenActive || (barAutohide && !isOpen && animProgress <= 0.001)

    Component.onDestruction: if (typeof ShellSurfaces !== "undefined") ShellSurfaces.setOverlayOpen("dashboard", dashboardWindow.screen ? dashboardWindow.screen.name : "", false)

    property real barHeight: {
        let dummy = configRevision;
        let v = (rawBarSettings && rawBarSettings.height !== undefined) ? Number(rawBarSettings.height) : 40;
        if (isNaN(v)) v = 40;
        return Math.round(s(Math.max(28, Math.min(48, v))));
    }

    property real barInset: {
        if (rawBarSettings && rawBarSettings.engine === "iris" && rawBarSettings.enabled !== false) return Math.round(s(64));
        const isFloating = !rawBarSettings || rawBarSettings.floating !== false;
        return barHeight + ((barStyle === "solid" || (barStyle === "modular" && isFloating)) ? Math.round(s(4)) : 0);
    }

    readonly property bool detachPopups: {
        let _d = configRevision;
        let g = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.general) ? Config.rawSettings.general : null;
        return (g && g.detachPopups !== undefined) ? Boolean(g.detachPopups) : true;
    }
    readonly property int panelGapPx: {
        let _d = configRevision;
        let g = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.general) ? Config.rawSettings.general : null;
        let v = (g && g.panelGapPx !== undefined) ? Number(g.panelGapPx) : 10;
        if (isNaN(v) || v < 0 || v > 36) return 10;
        return Math.round(v);
    }

    readonly property bool isSolid: barStyle === "solid" || barStyle === "fill"
    readonly property bool attachToBar: isSolid && !detachPopups
    property real cornerRadius: Math.min(ThemeBackend.borderRadius || s(12), s(28))

    readonly property bool isSideBar: barPosition === "left" || barPosition === "right"
    readonly property real modularGap: attachToBar ? 0 : Math.round(s(panelGapPx))
    readonly property real edgeOffset: (isBarEffectivelyHidden ? 0 : barInset) + modularGap

    readonly property var barWin: dashboardWindow.screen ? ShellSurfaces.bars[dashboardWindow.screen.name] : null
    readonly property bool hasBarSpan: barWin ? (isSideBar ? barWin.currentBarMaxY > barWin.currentBarMinY : barWin.currentBarMaxX > barWin.currentBarMinX) : false
    readonly property real spanOrigin: barWin ? (isSideBar ? barWin.margins.top : barWin.margins.left) : 0
    readonly property real spanStart: hasBarSpan ? spanOrigin + (isSideBar ? barWin.currentBarMinY : barWin.currentBarMinX) : 0
    readonly property real spanEnd: hasBarSpan ? spanOrigin + (isSideBar ? barWin.currentBarMaxY : barWin.currentBarMaxX) : (isSideBar ? height : width)
    readonly property real barEndRadius: Math.min(barStyle === "fill" ? s(12) : ThemeBackend.borderRadius, barHeight / 2)
    readonly property real spanInset: barEndRadius + cornerRadius
    readonly property real panelLength: isSideBar ? panel.fullHeight : panel.fullWidth
    readonly property bool fitsBar: attachToBar && cornerRadius > 0.5 && panelLength <= spanEnd - spanStart - 2 * spanInset

    function fitToBar(pos, len, lo, hi) {
        if (fitsBar) return Math.max(spanStart + spanInset, Math.min(spanEnd - spanInset - len, pos));
        if (!attachToBar || !hasBarSpan) return pos;
        let r = barEndRadius;
        if (pos + len > spanEnd - r && pos + len < spanEnd) pos = spanEnd - len;
        if (pos > spanStart && pos < spanStart + r) pos = spanStart;
        return Math.max(lo, Math.min(hi, pos));
    }

    readonly property bool barSmaller: attachToBar && !isBarEffectivelyHidden && hasBarSpan && panelLength > spanEnd - spanStart
    readonly property real perpProgress: !barSmaller ? animProgress
        : (isOpen ? reveal.springValue(Math.min(1, reveal.time / 0.2)) : Math.min(1, animProgress / 0.55))
    readonly property real alongProgress: !barSmaller ? 1
        : (isOpen ? reveal.springValue(Math.max(0, (reveal.time - 0.15) / 0.55)) : Math.max(0, (animProgress - 0.55) / 0.45))

    readonly property bool startOnBar: (isSideBar ? panel.y : panel.x) >= spanStart + barEndRadius - 1
    readonly property bool endOnBar: (isSideBar ? panel.y + panel.height : panel.x + panel.width) <= spanEnd - barEndRadius + 1
    readonly property bool flatStart: attachToBar && startOnBar
    readonly property bool flatEnd: attachToBar && endOnBar

    onBarPositionChanged: DashboardController.hide()
    onBarStyleChanged: DashboardController.hide()

    Item {
        id: topBarHole

        property int barThickness: dashboardWindow.barInset
        property string bp: dashboardWindow.barPosition
        property bool activeBar: !dashboardWindow.isBarEffectivelyHidden

        x: {
            if (!activeBar) return 0;
            if (bp === "right") return dashboardWindow.width - barThickness;
            return 0;
        }

        y: {
            if (!activeBar) return 0;
            if (bp === "bottom") return dashboardWindow.height - barThickness;
            return 0;
        }

        width: {
            if (!activeBar) return 0;
            if (bp === "left" || bp === "right") return barThickness;
            return dashboardWindow.width;
        }

        height: {
            if (!activeBar) return 0;
            if (bp === "top" || bp === "bottom") return barThickness;
            return dashboardWindow.height;
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: dashboardWindow.isOpen
        onClicked: dashboardWindow.closeDashboard()
    }

    WallpaperLayerProvider {
        id: dashboardWallpaperProvider
        hostScreen: dashboardWindow.screen
        active: ThemeBackend.liquidGlass && !ThemeBackend.brutalUi
        followLiveUpdates: dashboardWindow.visible
    }

    Item {
        id: revealHost
        readonly property Item glassWallpaperProvider: dashboardWallpaperProvider
        anchors.fill: parent
        opacity: dashboardWindow.floatingReveal ? Math.max(0, Math.min(1, dashboardWindow.animProgress)) : 1.0
        transform: Translate {
            id: revealShift
            x: dashboardWindow.floatingReveal && dashboardWindow.isSideBar
                ? (dashboardWindow.barPosition === "right" ? 1 : -1) * dashboardWindow.s(10) * (1 - dashboardWindow.animProgress)
                : 0
            y: dashboardWindow.floatingReveal && !dashboardWindow.isSideBar
                ? (dashboardWindow.barPosition === "bottom" ? 1 : -1) * dashboardWindow.s(10) * (1 - dashboardWindow.animProgress)
                : 0
        }

        AttachedSurface {
            id: dashboardSurface
            kind: "dashboard"
            visible: dashboardWindow.visible && panel.width > 0 && panel.height > 0
            blur: !content.useBrutalShell && content.calendarPopupStyle !== "solid" && content.calendarPopupStyle !== "minimal"
            crystalLens: content.allowLiquidGlass
            tint: content.allowLiquidGlass ? 0.16 : 0.0
            rim: content.allowLiquidGlass ? 0.88 : 0.45
            bezelSize: Math.max(10, Math.min(15, Math.min(panel.fullWidth, panel.fullHeight) * 0.14))
            color: content.allowLiquidGlass
                ? "transparent"
                : Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
            rects: [{ x: panel.x, y: panel.y, w: panel.width, h: panel.height, r: [panelCard.topLeftRadius, panelCard.topRightRadius, panelCard.bottomRightRadius, panelCard.bottomLeftRadius] }]
            filletRadius: dashboardWindow.attachToBar ? dashboardWindow.cornerRadius : 0
            attachTo: dashboardWindow.attachToBar && !dashboardWindow.isBarEffectivelyHidden ? ["bar"] : []
            publishShape: dashboardWindow.attachToBar && !dashboardWindow.isBarEffectivelyHidden
            edges: dashboardWindow.attachToBar && dashboardWindow.isBarEffectivelyHidden ? [dashboardWindow.barPosition] : []
        }

        Item {
            id: panel

            readonly property real fullWidth: content.implicitWidth
            readonly property real fullHeight: content.implicitHeight

            readonly property real alongLength: dashboardWindow.isSideBar ? fullHeight : fullWidth
            readonly property real alongExtent: dashboardWindow.isSideBar ? dashboardWindow.height : dashboardWindow.width
            readonly property real alongFinalStart: Math.round(dashboardWindow.fitToBar(Math.floor((alongExtent - alongLength) / 2), alongLength, 0, alongExtent - alongLength))
            readonly property real alongStart: (dashboardWindow.attachToBar && dashboardWindow.barSmaller) ? dashboardWindow.spanStart + (alongFinalStart - dashboardWindow.spanStart) * dashboardWindow.alongProgress : alongFinalStart
            readonly property real alongEnd: (dashboardWindow.attachToBar && dashboardWindow.barSmaller) ? dashboardWindow.spanEnd + (alongFinalStart + alongLength - dashboardWindow.spanEnd) * dashboardWindow.alongProgress : alongFinalStart + alongLength

            // Keep size fixed during floating reveal so WallpaperBlur allocates
            // its FBO once instead of reallocating every animation frame.
            width: dashboardWindow.floatingReveal
                ? Math.round(fullWidth)
                : (dashboardWindow.isSideBar ? Math.round(fullWidth * dashboardWindow.perpProgress) : Math.round(alongEnd - alongStart))
            height: dashboardWindow.floatingReveal
                ? Math.round(fullHeight)
                : (dashboardWindow.isSideBar ? Math.round(alongEnd - alongStart) : Math.round(fullHeight * dashboardWindow.perpProgress))

            x: {
                if (dashboardWindow.barPosition === "left") return dashboardWindow.edgeOffset;
                if (dashboardWindow.barPosition === "right") return dashboardWindow.width - dashboardWindow.edgeOffset - width;
                return Math.round(alongStart);
            }

            y: {
                if (dashboardWindow.barPosition === "top") return dashboardWindow.edgeOffset;
                if (dashboardWindow.barPosition === "bottom") return dashboardWindow.height - dashboardWindow.edgeOffset - height;
                return Math.round(alongStart);
            }

            Rectangle {
                id: panelCard
                anchors.fill: parent
                color: "transparent"
                radius: dashboardWindow.cornerRadius
                topLeftRadius: (dashboardWindow.barPosition === "top" || dashboardWindow.barPosition === "left") && dashboardWindow.flatStart ? 0 : dashboardWindow.cornerRadius
                topRightRadius: ((dashboardWindow.barPosition === "top" && dashboardWindow.flatEnd) || (dashboardWindow.barPosition === "right" && dashboardWindow.flatStart)) ? 0 : dashboardWindow.cornerRadius
                bottomLeftRadius: ((dashboardWindow.barPosition === "bottom" && dashboardWindow.flatStart) || (dashboardWindow.barPosition === "left" && dashboardWindow.flatEnd)) ? 0 : dashboardWindow.cornerRadius
                bottomRightRadius: (dashboardWindow.barPosition === "bottom" || dashboardWindow.barPosition === "right") && dashboardWindow.flatEnd ? 0 : dashboardWindow.cornerRadius
            }

            MouseArea {
                anchors.fill: parent
            }

            Item {
                anchors.fill: parent
                clip: !dashboardWindow.floatingReveal

                CalendarPopup {
                    id: content
                    property Item glassBackdropItem: dashboardSurface.backdrop
                    width: Math.max(panel.fullWidth, panel.width)
                    height: Math.max(panel.fullHeight, panel.height)
                    x: dashboardWindow.floatingReveal ? 0 : (dashboardWindow.isSideBar ? (dashboardWindow.barPosition === "right" ? panel.width - width : 0) : panel.alongFinalStart - panel.x)
                    y: dashboardWindow.floatingReveal ? 0 : (dashboardWindow.isSideBar ? panel.alongFinalStart - panel.y : (dashboardWindow.barPosition === "bottom" ? panel.height - height : 0))
                    vertical: dashboardWindow.isSideBar
                    cornerTopLeft: panelCard.topLeftRadius
                    cornerTopRight: panelCard.topRightRadius
                    cornerBottomLeft: panelCard.bottomLeftRadius
                    cornerBottomRight: panelCard.bottomRightRadius
                    backgroundColor: "transparent"
                }
            }
        }
    }
}
