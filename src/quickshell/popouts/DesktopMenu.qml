import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import "../reusables"
import "../singletons/widgetcontrols"
import "../"

PanelWindow {
    id: desktopMenuWindow

    screen: DesktopMenuController.screen

    WlrLayershell.namespace: "desktopmenu"
    WlrLayershell.layer: WlrLayer.Bottom
    focusable: desktopMenuWindow.isVisible
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    onIsVisibleChanged: {
        if (isVisible) {
            shownAt = Date.now();
            menuContainer.dragUiOpacity = 1.0;
            rootContainer.forceActiveFocus();
            if (!desktopMenuWindow.isWidgetMode) updateNightLightState();
            closeAnim.stop();
            openAnim.restart();
        } else {
            openAnim.stop();
            closeAnim.restart();
        }
    }

    Component.onCompleted: {
        updateNightLightState();
    }

    mask: Region {
        item: (desktopMenuWindow.isVisible || menuContainer.animProgress > 0.001) ? fullMaskTarget : null
    }

    Item { id: emptyBlurMask; width: 0; height: 0; visible: false }
    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && desktopMenuWindow.popupBlurEnabled && desktopMenuWindow.visible && ((desktopMenuWindow.isVisible && menuContainer.dragUiOpacity > 0.5) || menuContainer.opacity > 0.05)
    property Region nativeBlurRegion: Region {
        Region { item: desktopMenuWindow.nativeBlurActive && !desktopMenuWindow.isWidgetMode ? iconButtonsBox : emptyBlurMask; radius: desktopMenuWindow.cornerRadius }
        Region { item: desktopMenuWindow.nativeBlurActive && !desktopMenuWindow.isWidgetMode ? clickButtonsBox : emptyBlurMask; radius: desktopMenuWindow.cornerRadius }
        Region { item: desktopMenuWindow.nativeBlurActive && !desktopMenuWindow.isWidgetMode ? quickAppsBox : emptyBlurMask; radius: desktopMenuWindow.cornerRadius }
        Region { item: desktopMenuWindow.nativeBlurActive && !desktopMenuWindow.isWidgetMode ? settingsBox : emptyBlurMask; radius: desktopMenuWindow.cornerRadius }
        Region { item: desktopMenuWindow.nativeBlurActive && desktopMenuWindow.isWidgetMode ? widgetMenuCard : emptyBlurMask; radius: desktopMenuWindow.cornerRadius }
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && desktopMenuWindow.nativeBlurActive) ? desktopMenuWindow.nativeBlurRegion : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    property bool isVisible: DesktopMenuController.isVisible
    // Wall-clock time the menu was last (re)shown; the outside-click catcher
    // ignores clicks this soon after showing so the release of the opening
    // right-click can never instantly dismiss the menu.
    property double shownAt: 0
    property bool isWidgetMode: DesktopMenuController.mode === "widget"
    property real targetX: DesktopMenuController.targetX
    property real targetY: DesktopMenuController.targetY
    property bool isNightLightActive: false

    property int configRevision: 0

    readonly property bool isBrutal: {
        let _rev = configRevision;
        if (typeof Config === "undefined" || !Config) return false;
        let opts = Config.options;
        let raw;
        if (opts) {
            let gVal = (opts.general && opts.general.brutalUi !== undefined) ? opts.general.brutalUi : undefined;
            let tVal = (opts.theme && opts.theme.brutalUi !== undefined) ? opts.theme.brutalUi : undefined;
            raw = (gVal !== undefined) ? gVal : tVal;
        }
        if (raw === undefined && typeof Config.getSetting === "function") {
            let gen = Config.getSetting("general", {}) || {};
            let thm = Config.getSetting("theme", {}) || {};
            raw = (gen.brutalUi !== undefined) ? gen.brutalUi : thm.brutalUi;
        }
        if (typeof raw === "function") {
            try { raw = raw(); } catch (e) { raw = false; }
        }
        return Boolean(raw);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    property string popupStyle: {
        let _revision = configRevision;
        let cfg = (typeof Config !== "undefined") ? (Config.getSetting("desktopMenu", {}) || {}) : {};
        return cfg.style === "soft" || cfg.style === "solid" ? cfg.style : "glass";
    }
    property color popupSectionColor: {
        if (isBrutal) return brutalCream;
        if (popupStyle === "solid") return Qt.alpha(menuBackgroundColor, 0.97);
        if (popupStyle === "soft") return Qt.alpha(menuBackgroundColor, 0.74);
        return (ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(menuBackgroundColor, Math.max(0.72, ThemeBackend.elementOpacity));
    }
    property color popupBorderColor: isBrutal
        ? brutalInk
        : Qt.alpha(ThemeBackend.text, popupStyle === "solid" ? 0.18 : (popupStyle === "soft" ? 0.15 : 0.10))
    property int popupBorderWidth: isBrutal ? brutalBorder : ((ThemeBackend.macosBlur && popupStyle === "glass") ? 0 : 1)
    property bool popupBlurEnabled: !isBrutal && popupStyle !== "solid"

    Connections {
        target: DesktopMenuController

        function onMenuTriggered() {
            desktopMenuWindow.shownAt = Date.now();
            rootContainer.forceActiveFocus();
            closeAnim.stop();
            openAnim.restart();
        }
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() {
            desktopMenuWindow.configRevision++;
        }
        function onSettingsLoaded() {
            desktopMenuWindow.configRevision++;
            desktopMenuWindow.updateNightLightState();
        }
        function onRawSettingsChanged() { desktopMenuWindow.configRevision++; }
    }

    Connections {
        target: (typeof Gamma !== "undefined") ? Gamma : null
        ignoreUnknownSignals: true
        function onSettingsChanged() {
            desktopMenuWindow.updateNightLightState();
        }
    }

    property real cornerRadius: {
        let dummy = configRevision;
        if (isBrutal) return s(9);
        return (typeof ThemeBackend !== "undefined" && ThemeBackend.borderRadius !== undefined && ThemeBackend.borderRadius !== null)
            ? ThemeBackend.borderRadius
            : s(12);
    }

    property color menuBackgroundColor: {
        if (isBrutal) return brutalCream;
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.base) {
            return ThemeBackend.base;
        }
        return "#1e1e2e";
    }

    property color buttonColor: {
        if (isBrutal) return brutalCreamAlt;
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.surface0) {
            return ThemeBackend.surface0;
        }
        return "#313244";
    }

    property color primaryButtonColor: {
        if (isBrutal) return brutalYellow;
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.primary) {
            return ThemeBackend.primary;
        }
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.blue) {
            return ThemeBackend.blue;
        }
        return "#89b4fa";
    }

    property color primaryTextColor: {
        if (isBrutal) return brutalInk;
        if (typeof ThemeBackend !== "undefined" && ThemeBackend.base) {
            return ThemeBackend.base;
        }
        return "#1e1e2e";
    }

    readonly property color rowTextColor: isBrutal ? brutalInk : ThemeBackend.text
    readonly property real rowBgOpacity: isBrutal ? 0.0 : ThemeBackend.elementOpacity

    property real menuWidth: s(228)
    property real menuHeight: contentCol.implicitHeight
    property real menuOffset: s(3)

    property real clampedX: {
        let w = menuWidth;
        let margin = s(8);
        let dockMargin = 0;
        let isDockRight = false;
        let isDockLeft = false;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.dock && Config.rawSettings.dock.enabled !== false) {
            let pos = Config.rawSettings.dock.position || "bottom";
            let sz = s((Config.rawSettings.dock.elementSize || 44) + 20);
            if (pos === "right") { isDockRight = true; dockMargin = sz; }
            else if (pos === "left") { isDockLeft = true; dockMargin = sz; }
        }
        let maxRight = desktopMenuWindow.width - margin - (isDockRight ? dockMargin : 0);
        let minLeft = margin + (isDockLeft ? dockMargin : 0);
        let off = (targetX + w > maxRight) ? -menuOffset : menuOffset;
        if (targetX + w > maxRight) {
            return Math.max(minLeft, targetX - w + off);
        }
        return Math.max(minLeft, Math.min(maxRight - w, targetX + off));
    }

    property real clampedY: {
        let h = menuHeight;
        let margin = s(8);
        let dockMargin = 0;
        let isDockBottom = false;
        let isDockTop = false;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.dock && Config.rawSettings.dock.enabled !== false) {
            let pos = Config.rawSettings.dock.position || "bottom";
            let sz = s((Config.rawSettings.dock.elementSize || 44) + 20);
            if (pos === "bottom") { isDockBottom = true; dockMargin = sz; }
            else if (pos === "top") { isDockTop = true; dockMargin = sz; }
        }
        let maxBottom = desktopMenuWindow.height - margin - (isDockBottom ? dockMargin : 0);
        let minTop = margin + (isDockTop ? dockMargin : 0);
        let off = (targetY + h > maxBottom) ? -menuOffset : menuOffset;
        if (targetY + h > maxBottom) {
            return Math.max(minTop, targetY - h + off);
        }
        return Math.max(minTop, Math.min(maxBottom - h, targetY + off));
    }

    property bool alignRight: (targetX + menuWidth > desktopMenuWindow.width - s(8))

    visible: isVisible || menuContainer.animProgress > 0.001

    Timer {
        id: reloadTimer
        interval: 50
        repeat: false
        onTriggered: desktopMenuWindow.reloadShell()
    }

    function updateNightLightState() {
        let anyEnabled = false;
        if (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") {
            anyEnabled = Gamma.isAnyEnabled();
        } else if (typeof Config !== "undefined" && typeof Config.getSetting === "function") {
            let ds = Config.getSetting("display", {"monitors": {}});
            let mons = (ds && ds.monitors) ? ds.monitors : {};
            for (let mName in mons) {
                if (mons[mName] && mons[mName].enabled) {
                    anyEnabled = true;
                    break;
                }
            }
        }
        isNightLightActive = anyEnabled;
    }

    function toggleNightLight() {
        if (typeof Sounds !== "undefined" && typeof Sounds.playSfx === "function") {
            Sounds.playSfx("system/quick_click.wav");
        }
        let target = !isNightLightActive;
        if (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") {
            target = !Gamma.isAnyEnabled();
        }
        isNightLightActive = target;

        if (typeof Gamma !== "undefined" && typeof Gamma.setEnabled === "function") {
            Gamma.setEnabled("", target);
        }
        updateNightLightState();
    }

    function shuffleWallpaper() {
        let scr = desktopMenuWindow.screen || DesktopMenuController.screen;
        let scrName = (scr && scr.name) ? scr.name : "all";

        let scrW = desktopMenuWindow.width > 0 ? desktopMenuWindow.width : ((scr && scr.geometry && scr.geometry.width) ? scr.geometry.width : 1920);
        let scrH = desktopMenuWindow.height > 0 ? desktopMenuWindow.height : ((scr && scr.geometry && scr.geometry.height) ? scr.geometry.height : 1080);
        let posX = Math.max(desktopMenuWindow.clampedX, Math.min(desktopMenuWindow.clampedX + desktopMenuWindow.menuWidth, desktopMenuWindow.targetX));
        let posY = Math.max(desktopMenuWindow.clampedY, Math.min(desktopMenuWindow.clampedY + desktopMenuWindow.menuHeight, desktopMenuWindow.targetY));
        let normX = scrW > 0 ? Math.max(0.0, Math.min(1.0, posX / scrW)) : 0.5;
        let normY = scrH > 0 ? Math.max(0.0, Math.min(1.0, posY / scrH)) : 0.5;

        DesktopMenuController.menuOriginX = normX;
        DesktopMenuController.menuOriginY = normY;
        DesktopMenuController.isMenuShuffle = true;

        Wallpaper.shuffle(scrName, "circle:" + normX + ":" + normY);
    }

    function lockScreen() {
        DesktopMenuController.hide();
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let scriptPath = dir ? (dir + "/scripts/lock.sh") : "lock.sh";
        Quickshell.execDetached(["bash", scriptPath]);
    }

    function reloadShell() {
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let cmd = (dir ? "if [ -f '" + dir + "/scripts/reload.sh' ]; then bash '" + dir + "/scripts/reload.sh'; else " : "")
            + "if command -v serpantinum >/dev/null 2>&1; then serpantinum reload; elif command -v qs_manager.sh >/dev/null 2>&1; then qs_manager.sh reload; else pkill -USR1 quickshell || pkill -HUP quickshell; fi"
            + (dir ? "; fi" : "");
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    function widgetMonitorName() {
        return (desktopMenuWindow.screen && desktopMenuWindow.screen.name) ? desktopMenuWindow.screen.name : ((DesktopMenuController.screen && DesktopMenuController.screen.name) ? DesktopMenuController.screen.name : "");
    }

    function openRedactor(selectedWidgetId) {
        DesktopMenuController.hide();
        let targetId = selectedWidgetId !== undefined ? String(selectedWidgetId) : "";
        let mon = (desktopMenuWindow.screen && desktopMenuWindow.screen.name) ? desktopMenuWindow.screen.name : ((DesktopMenuController.screen && DesktopMenuController.screen.name) ? DesktopMenuController.screen.name : "");
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let scriptPath = dir ? (dir + "/scripts/redactor.sh") : "redactor.sh";
        Quickshell.execDetached(["bash", scriptPath, mon, targetId]);
    }

    function openGuide(tab) {
        DesktopMenuController.hide();
        let targetTab = tab !== undefined ? String(tab).trim() : "";
        let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
        let args = "toggle settings" + (targetTab ? (" " + targetTab) : "");
        let cmd = (dir ? ("if [ -f '" + dir + "/scripts/qs_manager.sh' ]; then bash '" + dir + "/scripts/qs_manager.sh' " + args + "; else ") : "")
            + "if command -v serpantinum >/dev/null 2>&1; then serpantinum msg " + args + "; elif command -v qs_manager.sh >/dev/null 2>&1; then qs_manager.sh " + args + "; fi"
            + (dir ? "; fi" : "");
        Quickshell.execDetached(["bash", "-c", cmd]);
    }

    WallpaperLayerProvider {
        id: menuWallpaperProvider
        hostScreen: desktopMenuWindow.screen
        active: ThemeBackend.liquidGlass && !desktopMenuWindow.isBrutal
        followLiveUpdates: desktopMenuWindow.visible
    }

    Item {
        id: rootContainer
        anchors.fill: parent
        readonly property Item glassWallpaperProvider: menuWallpaperProvider
        focus: desktopMenuWindow.isVisible
        Keys.onEscapePressed: DesktopMenuController.hide()

        // NOTE: closing on focus loss was removed on purpose. With Hyprland
        // follow_mouse=1, merely moving the pointer out of the menu onto
        // another window steals keyboard focus and used to dismiss the menu
        // without any click. The menu now stays open on hover-out and is
        // dismissed only by a real click outside it (outsideClickArea below),
        // Esc, or choosing an item. Trade-off: on this Bottom-layer surface a
        // click landing on a normal app window (above us) reaches that app
        // and cannot be observed here, so the menu may linger behind it until
        // the next desktop click/right-click toggles it closed.

        Item {
            id: fullMaskTarget
            anchors.fill: parent
        }

        // Outside-click catcher: full-screen, stacked BELOW menuContainer so
        // menu buttons keep receiving their clicks. The window mask covers
        // the full screen while visible (fullMaskTarget), so clicks on the
        // wallpaper/desktop land here and dismiss the menu.
        MouseArea {
            id: outsideClickArea
            anchors.fill: parent
            enabled: desktopMenuWindow.visible
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: {
                if (Date.now() - desktopMenuWindow.shownAt < 200) return;
                DesktopMenuController.hide();
            }
        }

        Item {
            id: menuContainer

            property real animProgress: 0.0

            // 0 while a widget is being dragged from the handle below, 1 otherwise.
            // Opacity (not visible/hide()) so the MouseArea keeps its grab and
            // position updates keep flowing while the UI is off-screen.
            property real dragUiOpacity: 1.0

            Behavior on dragUiOpacity {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }

            NumberAnimation {
                id: openAnim
                target: menuContainer
                property: "animProgress"
                from: menuContainer.animProgress > 0.8 ? 0.5 : 0.0
                to: 1.0
                duration: 95
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                id: closeAnim
                target: menuContainer
                property: "animProgress"
                to: 0.0
                duration: 75
                easing.type: Easing.InCubic
                onFinished: {
                    if (!desktopMenuWindow.isVisible) {
                        menuContainer.animProgress = 0.0;
                    }
                }
            }

            x: desktopMenuWindow.clampedX
            y: desktopMenuWindow.clampedY
            width: desktopMenuWindow.menuWidth
            height: desktopMenuWindow.menuHeight

            // Pure opacity reveal (no Scale transform) so WallpaperBlur never
            // recomputes geometry or reallocates FBOs across open frames.
            opacity: animProgress * dragUiOpacity

            Column {
                id: contentCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                spacing: desktopMenuWindow.isBrutal ? desktopMenuWindow.s(6) : desktopMenuWindow.s(2)

                // ================= DESKTOP MODE (Top Icon Bar) =================
                RowLayout {
                    visible: !desktopMenuWindow.isWidgetMode
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 0

                    Item {
                        visible: desktopMenuWindow.alignRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        id: iconButtonsBox
                        Layout.preferredWidth: desktopMenuWindow.menuWidth
                        Layout.preferredHeight: iconRow.implicitHeight + (desktopMenuWindow.isBrutal ? desktopMenuWindow.s(12) : desktopMenuWindow.s(8))
                        color: (!desktopMenuWindow.isBrutal && desktopMenuWindow.popupStyle !== "solid" && (ThemeBackend.liquidGlass || ThemeBackend.macosBlur))
                            ? "transparent"
                            : desktopMenuWindow.popupSectionColor
                        radius: desktopMenuWindow.cornerRadius
                        border.width: desktopMenuWindow.popupBorderWidth
                        border.color: desktopMenuWindow.popupBorderColor
                        clip: true

                        WallpaperBlur {
                            id: iconButtonsBlur
                            z: -1
                            anchors.fill: parent
                            radius: parent.radius
                            visible: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                            surfaceEnabled: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                        }

                        Row {
                            id: iconRow
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: desktopMenuWindow.isBrutal ? -desktopMenuWindow.s(1) : 0
                            anchors.verticalCenterOffset: desktopMenuWindow.isBrutal ? -desktopMenuWindow.s(1) : 0
                            spacing: desktopMenuWindow.isBrutal ? desktopMenuWindow.s(5) : desktopMenuWindow.s(4)

                            IconButton {
                                width: desktopMenuWindow.s(36)
                                height: desktopMenuWindow.s(34)
                                size: height
                                cornerRadius: desktopMenuWindow.s(7)
                                accentColor: desktopMenuWindow.primaryButtonColor
                                bgOpacity: desktopMenuWindow.isBrutal ? 1.0 : ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.primaryTextColor
                                buttonIcon: "󰒝"
                                iconFontSize: desktopMenuWindow.s(15)
                                onClicked: {
                                    desktopMenuWindow.shuffleWallpaper();
                                    DesktopMenuController.hide();
                                }
                            }

                            IconButton {
                                id: nightLightBtn
                                width: desktopMenuWindow.s(36)
                                height: desktopMenuWindow.s(34)
                                size: height
                                cornerRadius: desktopMenuWindow.s(7)
                                accentColor: desktopMenuWindow.isNightLightActive
                                    ? (desktopMenuWindow.isBrutal ? desktopMenuWindow.brutalTeal : ((typeof ThemeBackend !== "undefined" && ThemeBackend.peach) ? ThemeBackend.peach : "#fab387"))
                                    : desktopMenuWindow.buttonColor
                                bgOpacity: desktopMenuWindow.isBrutal ? 1.0 : ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.isBrutal
                                    ? desktopMenuWindow.brutalInk
                                    : (desktopMenuWindow.isNightLightActive
                                        ? ((typeof ThemeBackend !== "undefined" && ThemeBackend.crust) ? ThemeBackend.crust : ((typeof ThemeBackend !== "undefined" && ThemeBackend.base) ? ThemeBackend.base : "#1e1e2e"))
                                        : ((typeof ThemeBackend !== "undefined" && ThemeBackend.text) ? ThemeBackend.text : "#cdd6f4"))
                                buttonIcon: "󰖔"
                                iconOffsetY: -1
                                iconFontSize: desktopMenuWindow.s(15)
                                onClicked: desktopMenuWindow.toggleNightLight()
                            }

                            IconButton {
                                id: screenshotBtn
                                width: desktopMenuWindow.s(36)
                                height: desktopMenuWindow.s(34)
                                size: height
                                cornerRadius: desktopMenuWindow.s(7)
                                accentColor: desktopMenuWindow.buttonColor
                                bgOpacity: desktopMenuWindow.isBrutal ? 1.0 : ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.rowTextColor
                                buttonIcon: "󰄀"
                                iconFontSize: desktopMenuWindow.s(15)
                                onClicked: {
                                    DesktopMenuController.hide();
                                    Quickshell.execDetached(["serpantinum", "screenshot"]);
                                }
                            }

                            IconButton {
                                id: reloadBtn
                                width: desktopMenuWindow.s(36)
                                height: desktopMenuWindow.s(34)
                                size: height
                                cornerRadius: desktopMenuWindow.s(7)
                                accentColor: desktopMenuWindow.buttonColor
                                bgOpacity: desktopMenuWindow.isBrutal ? 1.0 : ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.rowTextColor
                                buttonIcon: "󰑐"
                                iconFontSize: desktopMenuWindow.s(15)
                                onClicked: {
                                    DesktopMenuController.hide();
                                    reloadTimer.restart();
                                }
                            }

                            IconButton {
                                id: lockBtn
                                width: desktopMenuWindow.s(36)
                                height: desktopMenuWindow.s(34)
                                size: height
                                cornerRadius: desktopMenuWindow.s(7)
                                accentColor: desktopMenuWindow.buttonColor
                                bgOpacity: desktopMenuWindow.isBrutal ? 1.0 : ThemeBackend.elementOpacity
                                textColor: desktopMenuWindow.rowTextColor
                                buttonIcon: ""
                                iconFontSize: desktopMenuWindow.s(15)
                                onClicked: desktopMenuWindow.lockScreen()
                            }
                        }
                    }

                    Item {
                        visible: !desktopMenuWindow.alignRight
                        Layout.fillWidth: true
                    }
                }

                // ================= WIDGET MODE (Clean Card Menu) =================
                Rectangle {
                    id: widgetMenuCard
                    visible: desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: widgetMenuCol.implicitHeight + desktopMenuWindow.s(12)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: desktopMenuWindow.popupBorderWidth
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        id: widgetMenuBlur
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled && desktopMenuWindow.isWidgetMode
                        surfaceEnabled: desktopMenuWindow.popupBlurEnabled && desktopMenuWindow.isWidgetMode
                    }

                    Column {
                        id: widgetMenuCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(6)
                        spacing: desktopMenuWindow.s(6)

                        Rectangle {
                            id: dragHandle
                            width: parent.width
                            height: desktopMenuWindow.s(34)
                            radius: desktopMenuWindow.s(8)
                            color: dragGlass.active
                                ? "transparent"
                                : (desktopMenuWindow.isBrutal
                                    ? (dragMa.pressed ? desktopMenuWindow.brutalCoral : (dragMa.containsMouse ? desktopMenuWindow.brutalYellow : desktopMenuWindow.brutalCreamAlt))
                                    : (dragMa.pressed
                                        ? Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.28)
                                        : (dragMa.containsMouse
                                            ? Qt.alpha(ThemeBackend.text, 0.10)
                                            : Qt.alpha(ThemeBackend.text, 0.05))))
                            border.width: desktopMenuWindow.isBrutal ? 1.5 : 1
                            border.color: desktopMenuWindow.isBrutal
                                ? desktopMenuWindow.brutalInk
                                : (dragMa.pressed
                                    ? Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.5)
                                    : Qt.alpha(ThemeBackend.text, 0.08))

                            GlassFill {
                                id: dragGlass
                                allowed: !desktopMenuWindow.isBrutal && desktopMenuWindow.popupBlurEnabled
                                backdropOverride: widgetMenuBlur
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: dragMa.pressed ? desktopMenuWindow.primaryButtonColor : ThemeBackend.surface0
                                tintAmount: dragMa.pressed ? 0.38 : (dragMa.containsMouse ? 0.34 : 0.26)
                                press: dragMa.pressed ? 0.3 : (dragMa.containsMouse ? 0.15 : 0)
                            }

                            Behavior on color { ColorAnimation { duration: 150 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: desktopMenuWindow.s(10)
                                anchors.rightMargin: desktopMenuWindow.s(10)
                                spacing: desktopMenuWindow.s(8)

                                Item {
                                    Layout.preferredWidth: desktopMenuWindow.s(12)
                                    Layout.preferredHeight: desktopMenuWindow.s(16)
                                    Layout.alignment: Qt.AlignVCenter

                                    Repeater {
                                        model: 6
                                        Rectangle {
                                            width: desktopMenuWindow.s(3)
                                            height: desktopMenuWindow.s(3)
                                            radius: width / 2
                                            color: desktopMenuWindow.isBrutal
                                                ? desktopMenuWindow.brutalInk
                                                : (dragMa.pressed
                                                    ? desktopMenuWindow.primaryButtonColor
                                                    : Qt.alpha(ThemeBackend.text, 0.65))
                                            x: (index % 2) * desktopMenuWindow.s(6)
                                            y: Math.floor(index / 2) * desktopMenuWindow.s(6)
                                        }
                                    }
                                }

                                Text {
                                    text: dragMa.pressed ? "Moving widget..." : "Drag to move"
                                    color: desktopMenuWindow.isBrutal
                                        ? desktopMenuWindow.brutalInk
                                        : (dragMa.pressed
                                            ? desktopMenuWindow.primaryButtonColor
                                            : Qt.alpha(ThemeBackend.text, 0.85))
                                    font.pixelSize: desktopMenuWindow.s(12)
                                    font.weight: desktopMenuWindow.isBrutal ? Font.Bold : Font.Medium
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: "󰆾"
                                    color: desktopMenuWindow.isBrutal ? desktopMenuWindow.brutalInk : Qt.alpha(ThemeBackend.text, 0.45)
                                    font.pixelSize: desktopMenuWindow.s(13)
                                }
                            }

                            MouseArea {
                                id: dragMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                                property real startPointerX: 0
                                property real startPointerY: 0
                                property real startWidgetX: 0
                                property real startWidgetY: 0
                                property real startTargetX: 0
                                property real startTargetY: 0
                                property bool hasMoved: false

                                function endDrag() {
                                    let moved = hasMoved;
                                    hasMoved = false;
                                    DesktopMenuController.draggingWidgetId = "";
                                    if (moved) {
                                        // Re-anchor the menu by the same delta the
                                        // widget moved, so it reappears next to the
                                        // widget (fading in via dragUiOpacity), not
                                        // at the spot where it was first opened.
                                        DesktopMenuController.targetX = startTargetX + (DesktopMenuController.targetWidgetX - startWidgetX);
                                        DesktopMenuController.targetY = startTargetY + (DesktopMenuController.targetWidgetY - startWidgetY);
                                    }
                                    menuContainer.dragUiOpacity = 1.0;
                                }

                                onPressed: (mouse) => {
                                    let wId = DesktopMenuController.targetWidgetId;
                                    if (!wId) return;
                                    let p = dragHandle.mapToItem(null, mouse.x, mouse.y);
                                    startPointerX = p.x;
                                    startPointerY = p.y;
                                    startWidgetX = DesktopMenuController.targetWidgetX;
                                    startWidgetY = DesktopMenuController.targetWidgetY;
                                    startTargetX = DesktopMenuController.targetX;
                                    startTargetY = DesktopMenuController.targetY;
                                    hasMoved = false;
                                    DesktopMenuController.draggingWidgetId = String(wId);
                                    mouse.accepted = true;
                                }

                                onPositionChanged: (mouse) => {
                                    if (!pressed) return;
                                    let wId = DesktopMenuController.targetWidgetId;
                                    if (!wId || typeof WidgetSync === "undefined") return;
                                    let p = dragHandle.mapToItem(null, mouse.x, mouse.y);
                                    if (!hasMoved) {
                                        let thresh = desktopMenuWindow.s(5);
                                        if (Math.abs(p.x - startPointerX) < thresh && Math.abs(p.y - startPointerY) < thresh) return;
                                        hasMoved = true;
                                        menuContainer.dragUiOpacity = 0.0;
                                    }
                                    let maxX = Math.max(0, desktopMenuWindow.width - DesktopMenuController.targetWidgetW);
                                    let maxY = Math.max(0, desktopMenuWindow.height - DesktopMenuController.targetWidgetH);
                                    let nx = Math.round(Math.max(0, Math.min(maxX, startWidgetX + (p.x - startPointerX))));
                                    let ny = Math.round(Math.max(0, Math.min(maxY, startWidgetY + (p.y - startPointerY))));
                                    DesktopMenuController.targetWidgetX = nx;
                                    DesktopMenuController.targetWidgetY = ny;
                                    WidgetSync.setPosition(desktopMenuWindow.widgetMonitorName(), String(wId), nx, ny);
                                }

                                onReleased: endDrag()
                                onCanceled: endDrag()
                            }
                        }

                        Rectangle {
                            width: parent.width - desktopMenuWindow.s(8)
                            height: 1
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: desktopMenuWindow.isBrutal ? Qt.alpha(desktopMenuWindow.brutalInk, 0.25) : Qt.alpha(ThemeBackend.text, 0.08)
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(32)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰏫"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Edit in Redactor"
                            accentColor: desktopMenuWindow.isBrutal ? desktopMenuWindow.brutalYellow : Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.22)
                            bgOpacity: 1.0
                            textColor: desktopMenuWindow.isBrutal ? desktopMenuWindow.brutalInk : desktopMenuWindow.primaryButtonColor
                            onClicked: {
                                desktopMenuWindow.openRedactor(DesktopMenuController.targetWidgetId);
                            }
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(32)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰒓"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Widget Settings"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                desktopMenuWindow.openGuide("display_widgets");
                            }
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(32)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰆴"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Remove Widget"
                            accentColor: desktopMenuWindow.isBrutal
                                ? desktopMenuWindow.brutalCoral
                                : ((typeof ThemeBackend !== "undefined" && ThemeBackend.red)
                                    ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.16)
                                    : "#452026")
                            bgOpacity: 1.0
                            textColor: desktopMenuWindow.isBrutal
                                ? desktopMenuWindow.brutalInk
                                : ((typeof ThemeBackend !== "undefined" && ThemeBackend.red)
                                    ? ThemeBackend.red
                                    : "#f38ba8")
                            onClicked: {
                                let wId = DesktopMenuController.targetWidgetId;
                                if (wId) {
                                    let mon = desktopMenuWindow.widgetMonitorName();
                                    if (typeof WidgetSync !== "undefined") {
                                        WidgetSync.removeWidget(mon, wId);
                                    }
                                }
                                DesktopMenuController.hide();
                            }
                        }
                    }
                }

                Rectangle {
                    id: clickButtonsBox
                    visible: !desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: clickButtonsCol.implicitHeight + desktopMenuWindow.s(8)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: desktopMenuWindow.popupBorderWidth
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                        surfaceEnabled: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                    }

                    Column {
                        id: clickButtonsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(4)
                        spacing: desktopMenuWindow.s(2)

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰸉"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("guide.theme.wallpaper.select_wallpaper", "Select Wallpaper");
                                    if (val && val !== "guide.theme.wallpaper.select_wallpaper") return val;
                                    return "Select Wallpaper";
                                }
                                return "Select Wallpaper";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
                                if (dir) {
                                    Quickshell.execDetached(["bash", "-c", dir + "/scripts/qs_manager.sh toggle wallpaper"]);
                                } else {
                                    Quickshell.execDetached(["bash", "-c", "qs_manager.sh toggle wallpaper"]);
                                }
                            }
                        }

                        ClickButton {
                            readonly property bool glyphActive: (typeof Wallpaper !== "undefined" && Wallpaper.glyphsMode)
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰝘"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: glyphActive ? "Glyph Art: On" : "Glyph Art: Off"
                            accentColor: glyphActive
                                ? (desktopMenuWindow.isBrutal ? desktopMenuWindow.brutalTeal : Qt.alpha(desktopMenuWindow.primaryButtonColor, 0.28))
                                : desktopMenuWindow.buttonColor
                            bgOpacity: glyphActive
                                ? (desktopMenuWindow.isBrutal ? 1.0 : ThemeBackend.elementOpacity)
                                : desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                if (typeof Wallpaper !== "undefined") Wallpaper.toggleGlyphsMode();
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰕰"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("guide.display.widgets.open", "Widget Redactor");
                                    if (val && val !== "guide.display.widgets.open") return val;
                                    return "Widget Redactor";
                                }
                                return "Widget Redactor";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                desktopMenuWindow.openRedactor("");
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰕮"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Edit shell layout"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                ShellLayoutEditorController.toggle();
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰏘"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("guide.tabs.theme", "Theme");
                                    if (val && val !== "guide.tabs.theme") return val;
                                    return "Theme";
                                }
                                return "Theme";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                desktopMenuWindow.openGuide("theme");
                            }
                        }
                    }
                }

                Rectangle {
                    id: quickAppsBox
                    visible: !desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: quickAppsCol.implicitHeight + desktopMenuWindow.s(8)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: desktopMenuWindow.popupBorderWidth
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                        surfaceEnabled: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                    }

                    Column {
                        id: quickAppsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(4)
                        spacing: desktopMenuWindow.s(2)

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰆍"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Open in Terminal"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached(["kitty", "--single-instance"]);
                            }
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰉋"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Open File Manager"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached(["nautilus"]);
                            }
                        }

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰍹"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Display & Project"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/display-switcher"]);
                            }
                        }
                    }
                }

                Rectangle {
                    id: settingsBox
                    visible: !desktopMenuWindow.isWidgetMode
                    width: parent.width
                    height: settingsCol.implicitHeight + desktopMenuWindow.s(8)
                    color: desktopMenuWindow.popupSectionColor
                    radius: desktopMenuWindow.cornerRadius
                    border.width: desktopMenuWindow.popupBorderWidth
                    border.color: desktopMenuWindow.popupBorderColor
                    clip: true

                    WallpaperBlur {
                        z: -1
                        anchors.fill: parent
                        radius: parent.radius
                        visible: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                        surfaceEnabled: desktopMenuWindow.popupBlurEnabled && !desktopMenuWindow.isWidgetMode
                    }

                    Column {
                        id: settingsCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.margins: desktopMenuWindow.s(4)
                        spacing: desktopMenuWindow.s(2)

                        ClickButton {
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰒓"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: {
                                if (typeof I18n !== "undefined" && typeof I18n.t === "function") {
                                    let val = I18n.t("widgets.guide.name", "Settings");
                                    if (val && val !== "widgets.guide.name") return val;
                                    return "Settings";
                                }
                                return "Settings";
                            }
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                if (desktopMenuWindow.isWidgetMode) {
                                    desktopMenuWindow.openGuide("display_widgets");
                                } else {
                                    desktopMenuWindow.openGuide("");
                                }
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰖳"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Switch to Windows 11"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "win11"]);
                            }
                        }

                        ClickButton {
                            visible: !desktopMenuWindow.isWidgetMode
                            width: parent.width
                            height: desktopMenuWindow.s(30)
                            cornerRadius: desktopMenuWindow.s(7)
                            contentAlignment: Qt.AlignLeft
                            horizontalPadding: desktopMenuWindow.s(10)
                            buttonIcon: "󰔉"
                            iconFontSize: desktopMenuWindow.s(15)
                            textFontSize: desktopMenuWindow.s(12)
                            buttonText: "Switch to Caelestia"
                            accentColor: desktopMenuWindow.buttonColor
                            bgOpacity: desktopMenuWindow.rowBgOpacity
                            textColor: desktopMenuWindow.rowTextColor
                            onClicked: {
                                DesktopMenuController.hide();
                                Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "caelestia"]);
                            }
                        }
                    }
                }
            }
        }
    }
}