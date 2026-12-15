import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"
import "../reusables"
import "../syspanel"
import "../bar/faces/christmas"

PanelWindow {
    id: root

    readonly property bool isOpen: SidebarLeftController.isVisible
    screen: SidebarLeftController.targetScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    Component.onDestruction: if (typeof ShellSurfaces !== "undefined") ShellSurfaces.setOverlayOpen("sidebarleft", root.screen ? root.screen.name : "", false)

    visible: isOpen || closeSequence.running
    color: "transparent"

    WlrLayershell.namespace: "serpantinum-sidebar-left"
    WlrLayershell.layer: WlrLayer.Overlay
    // Without this the fullscreen overlay never receives pointer events, so the
    // click-outside backdrop cannot dismiss it (only the bar's own handler did).
    focusable: isOpen
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    property bool _blurCommitPulse: false
    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !root.isBrutal && root.visible && panel.width > 0 && panel.height > 0 && root.introContent > 0.05
    Item {
        id: panelBlurTarget
        readonly property real rawX: panel.x + root.panelTranslateX
        readonly property real rawY: panel.y + root.panelTranslateY
        x: Math.max(0, Math.round(rawX))
        y: Math.max(0, Math.round(rawY))
        width: Math.max(0, Math.round(Math.min(root.width, rawX + panel.width) - x))
        height: Math.max(0, Math.round(Math.min(root.height, rawY + panel.height) - y))
        enabled: false
    }
    property Region nativeBlurRegion: Region {
        item: root.nativeBlurActive ? panelBlurTarget : null
        radius: panel.radius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && root.nativeBlurActive && !root._blurCommitPulse) ? root.nativeBlurRegion : null

    function commitNativeBlur() {
        if (ThemeBackend.niriSession && root.nativeBlurActive) {
            root._blurCommitPulse = true;
            Qt.callLater(() => { root._blurCommitPulse = false; });
        }
    }
    Timer {
        id: sidebarBlurSettleTimer
        interval: 60
        repeat: false
        onTriggered: root.commitNativeBlur()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return Scaler.s(val); }

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { root.cfgRev++; }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var cfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
    }

    readonly property bool onRight: cfg.position === "right"
    readonly property real panelWidth: s(Math.max(360, Math.min(1600, Number(cfg.width) || 440)))
    readonly property bool closeOnOutside: cfg.closeOnOutside !== false
    readonly property bool isBrutal: ThemeBackend.brutalUi

    // Keep the panel clear of the bar whichever edge it lives on. The sidebar
    // used to always reserve a top margin (as if the bar were on top) and sit
    // s(10) from the screen edge, so a vertical bar on the same side was
    // covered and the panel never reached the top of the screen.
    readonly property var barCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("bar", {}) : {}) || {};
    }
    readonly property string barPosition: barCfg.position || "top"
    readonly property bool barAutohide: Boolean(barCfg.autohide)
    readonly property bool barIsFill: {
        let st = barCfg.style;
        if (typeof st === "string") return st === "fill";
        if (st && typeof st === "object") return Boolean(st.fill || st.mode === "fill");
        return false;
    }
    // Mirrors Bar.qml: a filled bar is flush with the screen edge (height h),
    // while floating styles are offset s(4) from the screen edge.
    readonly property real barThickness: {
        if (barCfg.engine === "iris" && barCfg.enabled !== false) return Math.round(s(78));
        let h = Number(barCfg.height) || 40;
        if (isNaN(h)) h = 40;
        h = Math.max(28, Math.min(48, h));
        return Math.round(s(h) + s(barIsFill ? 0 : 4));
    }
    readonly property bool isFullscreenActive: {
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace) {
                return Boolean(Hyprland.focusedWorkspace.hasFullscreen ||
                    (Hyprland.activeToplevel && Hyprland.activeToplevel.fullscreen));
            }
        } catch (e) {}
        return false;
    }
    readonly property bool barReservesSpace: (!barAutohide || isOpen || closeSequence.running) && !isFullscreenActive
    readonly property real edgeGap: s(10)
    // Small gap between the top bar and the sidebar so the panel does not sit
    // flush against the bar.
    // Readable gap from settings.json (`general.panelGapPx`), defaulting to 10px.
    readonly property int panelGapPx: {
        let _d = cfgRev;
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
        return Math.round(n);
    }
    readonly property real panelBarGap: s(panelGapPx)

    readonly property bool besideLeftBar: !onRight && barPosition === "left" && barReservesSpace
    readonly property bool besideRightBar: onRight && barPosition === "right" && barReservesSpace
    readonly property bool belowTopBar: barPosition === "top" && barReservesSpace
    readonly property bool aboveBottomBar: barPosition === "bottom" && barReservesSpace

    readonly property real panelX: onRight
        ? (width - panelWidth - edgeGap - (besideRightBar ? barThickness : 0))
        : (edgeGap + (besideLeftBar ? barThickness : 0))
    // Keep uniform edgeGap on top and bottom, and reserve barThickness + panelBarGap when bar is on top/bottom.
    readonly property real panelTopMargin: belowTopBar ? barThickness + panelBarGap : edgeGap
    readonly property real panelBottomMargin: aboveBottomBar ? barThickness + panelBarGap : edgeGap

    readonly property var allTabs: [
        { id: "widgets",   icon: "󰕮", label: "Widgets",    file: "SidebarWidgetsTab.qml" },
        { id: "ai",        icon: "󰧑", label: "AI Chat",    file: "SidebarAiTab.qml" },
        { id: "translator",icon: "󰗊", label: "Translate",  file: "SidebarTranslatorTab.qml" },
        { id: "anime",     icon: "󰃀", label: "Anime",      file: "SidebarAnimeTab.qml" },
        { id: "wallhaven", icon: "󰸉", label: "Wallhaven",  file: "SidebarWallhavenTab.qml" },
        { id: "livewp",    icon: "󰟶", label: "Live WP",     file: "SidebarLiveWallpaperTab.qml" },
        { id: "news",      icon: "󰎕", label: "News",       file: "SidebarNewsTab.qml" },
        { id: "media",     icon: "󰎆", label: "Music",      file: "SidebarMediaTab.qml" },
        { id: "tools",     icon: "󰖷", label: "Tools",      file: "SidebarToolsTab.qml" },
        { id: "software",  icon: "󰏖", label: "Software",   file: "SidebarSoftwareTab.qml" },
        { id: "servers",   icon: "󰁌", label: "Servers",    file: "SidebarServersTab.qml" },
        { id: "todo",      icon: "󰄲", label: "Notes",      file: "SidebarTodoTab.qml" }
    ]

    readonly property var tabs: {
        let disabled = Array.isArray(cfg.disabledTabs) ? cfg.disabledTabs : [];
        let list = allTabs.filter(t => disabled.indexOf(t.id) === -1);
        return list.length > 0 ? list : [allTabs[0]];
    }

    property string activeTabId: "widgets"
    readonly property var activeTabObj: {
        for (let i = 0; i < tabs.length; i++) {
            if (tabs[i].id === activeTabId) return tabs[i];
        }
        return tabs[0];
    }

    // The sidebar is unloaded shortly after it closes (see DeferredOverlay in
    // Shell.qml), so the active tab has to survive in a cache file. Otherwise
    // every reopen falls back to "widgets" instead of the last tab the user
    // picked. Mirror the launcher/guide's last_tab.txt pattern.
    property bool _tabUserChanged: false

    function saveActiveTab() {
        if (lastTabWatcher && lastTabWatcher.path !== "") lastTabWatcher.setText(root.activeTabId + "\n");
    }

    onActiveTabIdChanged: saveActiveTab()

    FileView {
        id: lastTabWatcher
        path: (typeof Caching !== "undefined" && Caching.getCacheDir)
            ? (Caching.getCacheDir("sidebarleft") + "/last_tab.txt") : ""
        onLoaded: {
            // Don't clobber a tab the user already picked while the file was loading.
            if (root._tabUserChanged) return;
            try {
                let val = text().trim();
                for (let i = 0; i < root.allTabs.length; i++) {
                    if (root.allTabs[i].id === val) {
                        root.activeTabId = val;
                        break;
                    }
                }
            } catch (e) {}
        }
    }

    property bool editingSidebarTabs: false

    function isSidebarTabEnabled(tabId) {
        let dis = Array.isArray(cfg.disabledTabs) ? cfg.disabledTabs : [];
        return dis.indexOf(tabId) === -1;
    }

    function setSidebarTabEnabled(tabId, enabled) {
        let dis = Array.isArray(cfg.disabledTabs) ? cfg.disabledTabs.slice() : [];
        let idx = dis.indexOf(tabId);
        if (enabled && idx !== -1) {
            dis.splice(idx, 1);
        } else if (!enabled && idx === -1) {
            if (root.tabs.length <= 1) return;
            dis.push(tabId);
        }
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.disabledTabs = dis;
        Config.setSetting("sidebar", next);
    }

    function resetAllSidebarTabs() {
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.disabledTabs = [];
        Config.setSetting("sidebar", next);
    }

    readonly property string animStyle: cfg.animStyle || "slide"
    readonly property int animDuration: {
        let d = Number(cfg.animDuration);
        if (isNaN(d) || d < 80 || d > 800) d = 240;
        return animStyle === "none" ? 1 : Math.round(d);
    }
    readonly property int effectiveAnimDuration: animStyle === "none" ? 1 : Math.max(320, Math.min(480, animDuration))
    readonly property int closeDuration: animStyle === "none" ? 1 : Math.max(190, Math.round(effectiveAnimDuration * 0.65))
    readonly property bool animStagger: cfg.animStagger !== false
    readonly property int openEasingType: {
        if (animStyle === "spring") return Easing.OutBack;
        if (animStyle === "elastic") return Easing.OutElastic;
        return Easing.OutQuint;
    }
    readonly property int closeEasingType: Easing.InOutCubic

    readonly property real slideDistance: panel.width > 0 ? panel.width : root.s(500)
    readonly property real rowSlideDistance: root.animStagger && root.animStyle !== "none" ? root.s(26) : 0
    readonly property real panelDir: root.onRight ? 1.0 : -1.0
    readonly property real panelTranslateX: {
        let inv = 1.0 - root.introContent;
        if (animStyle === "slide" || animStyle === "spring") return panelDir * slideDistance * inv;
        if (animStyle === "elastic") return panelDir * (slideDistance * 0.55) * inv;
        if (animStyle === "slideScale") return panelDir * root.s(56) * inv;
        if (animStyle === "glide") return panelDir * root.s(52) * inv;
        return 0;
    }
    readonly property real panelTranslateY: {
        let inv = 1.0 - root.introContent;
        if (animStyle === "drop") return -root.s(56) * inv;
        if (animStyle === "rise") return root.s(56) * inv;
        return 0;
    }
    readonly property real panelScale: {
        let p = root.introContent;
        if (animStyle === "scale") return 0.92 + 0.08 * p;
        if (animStyle === "slideScale") return 0.95 + 0.05 * p;
        if (animStyle === "spring") return 0.96 + 0.04 * p;
        if (animStyle === "elastic") return 0.94 + 0.06 * p;
        if (animStyle === "drop" || animStyle === "rise") return 0.97 + 0.03 * p;
        return 1.0;
    }

    property bool hasOpened: false
    property real introContent: 0.0
    property real introTabBar: 0.0
    property real introContentCard: 0.0

    // The panel slides via a Translate transform, which does not change the
    // item's x/y/scale, so WallpaperBlur never sees it move and its glass
    // backdrop stays anchored to the old position until the animation ends
    // (visible jerk/snap). Poke geometry tracking on every progress change so
    // the backdrop follows the slide frame by frame. Inner GlassFill cards
    // follow automatically through the backdrop's frameChanged signal.
    onIntroContentChanged: panelBlur.pokeTrack()

    Timer {
        id: idleSidebarWarmup
        interval: 2200
        running: false
        repeat: false
        onTriggered: root.hasOpened = true
    }

    function refreshGlassNow() {
        if (panelBlur.active) {
            panelBlur.refreshGeometry();
            panelBlur.refreshTexture();
        }
        if (tabBarGlass.active) tabBarGlass.refresh(true);
        if (contentGlass.active) contentGlass.refresh(true);
        sidebarBlurSettleTimer.restart();
    }

    // Failsafe: if the intro sequence is interrupted (hot-reload, rapid
    // open/close, tab-file reload) introContentCard can stay stuck at 0
    // while the panel/tab bar are already visible — content stays invisible
    // even though isOpen is true. Force the settled state shortly after open.
    Timer {
        id: introFailsafe
        interval: Math.max(400, root.effectiveAnimDuration + 350)
        running: false
        repeat: false
        onTriggered: {
            if (!root.isOpen) return;
            root.introContent = 1.0;
            root.introTabBar = 1.0;
            root.introContentCard = 1.0;
            root.refreshGlassNow();
        }
    }

    function resetAndPlayIntro() {
        if (animStyle === "none") {
            closeSequence.stop();
            startupSequence.stop();
            introContent = 1.0;
            introTabBar = 1.0;
            introContentCard = 1.0;
            Qt.callLater(refreshGlassNow);
            return;
        }
        closeSequence.stop();
        startupSequence.restart();
        introFailsafe.restart();
        Qt.callLater(refreshGlassNow);
    }

    onIsOpenChanged: {
        if (typeof ShellSurfaces !== "undefined") ShellSurfaces.setOverlayOpen("sidebarleft", root.screen ? root.screen.name : "", root.isOpen);
        if (isOpen) {
            hasOpened = true;
            resetAndPlayIntro();
            focusGrab.forceActiveFocus();
        } else {
            startupSequence.stop();
            if (animStyle === "none") {
                closeSequence.stop();
                introContent = 0.0;
                introTabBar = 0.0;
                introContentCard = 0.0;
            } else {
                closeSequence.restart();
            }
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            if (typeof ShellSurfaces !== "undefined") ShellSurfaces.setOverlayOpen("sidebarleft", root.screen ? root.screen.name : "", true);
            hasOpened = true;
            resetAndPlayIntro();
            focusGrab.forceActiveFocus();
        }
    }

    ParallelAnimation {
        id: startupSequence
        NumberAnimation {
            target: root; property: "introContent"; to: 1.0
            duration: root.animStyle === "elastic" ? Math.round(root.effectiveAnimDuration * 1.4) : root.effectiveAnimDuration
            easing.type: root.openEasingType
            easing.overshoot: root.animStyle === "spring" ? 1.15 : 1.3
            easing.amplitude: 0.9
            easing.period: 0.45
        }
        NumberAnimation {
            target: root; property: "introTabBar"; to: 1.0
            duration: root.effectiveAnimDuration
            easing.type: Easing.OutQuint
        }
        SequentialAnimation {
            PauseAnimation { duration: root.animStagger ? 24 : 0 }
            NumberAnimation {
                target: root; property: "introContentCard"; to: 1.0
                duration: root.effectiveAnimDuration + (root.animStagger ? 20 : 0)
                easing.type: Easing.OutQuint
            }
        }
        onFinished: {
            root.introContent = 1.0;
            root.introTabBar = 1.0;
            root.introContentCard = 1.0;
            root.refreshGlassNow();
        }
    }

    ParallelAnimation {
        id: closeSequence
        NumberAnimation { target: root; property: "introContent"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
        NumberAnimation { target: root; property: "introTabBar"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
        NumberAnimation { target: root; property: "introContentCard"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
        onFinished: Qt.callLater(gc)
    }

    Item {
        id: focusGrab
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: SidebarLeftController.hide()
    }

    // Leave the bar (navbar) clickable while the sidebar is open: clicks there
    // must go to the bar, not to the backdrop that would close the sidebar.
    mask: Region {
        Region {
            x: root.besideLeftBar ? root.barThickness : 0
            y: root.belowTopBar ? root.barThickness : 0
            width: root.width - (root.besideLeftBar ? root.barThickness : 0) - (root.besideRightBar ? root.barThickness : 0)
            height: root.height - (root.belowTopBar ? root.barThickness : 0) - (root.aboveBottomBar ? root.barThickness : 0)
        }
    }

    // Backdrop click to dismiss (outside the bar area)
    MouseArea {
        anchors.fill: parent
        anchors.leftMargin: root.besideLeftBar ? root.barThickness : 0
        anchors.rightMargin: root.besideRightBar ? root.barThickness : 0
        anchors.topMargin: root.belowTopBar ? root.barThickness : 0
        anchors.bottomMargin: root.aboveBottomBar ? root.barThickness : 0
        enabled: root.isOpen && root.closeOnOutside
        onClicked: SidebarLeftController.hide()
    }

    // Floating Glass Panel (matches SystemPanel outer frame + inner glass cards)
    Rectangle {
        id: panel
        width: root.panelWidth
        x: root.panelX
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: root.panelTopMargin
        anchors.bottomMargin: root.panelBottomMargin

        readonly property real boxRadius: Math.min(ThemeBackend.borderRadius > 0 ? Math.max(ThemeBackend.borderRadius, root.s(14)) : root.s(14), root.s(20))
        radius: Math.min(ThemeBackend.borderRadius > 0 ? Math.max(ThemeBackend.borderRadius, root.s(18)) : root.s(18), root.s(28))
        // Float the panel with the same gap on every screen edge, so all four
        // corners can stay rounded instead of flattening against the edge.
        topLeftRadius: radius
        bottomLeftRadius: radius
        topRightRadius: radius
        bottomRightRadius: radius
        color: root.isBrutal ? ThemeBackend.brutalCream : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.base, Math.max(0.75, ThemeBackend.elementOpacity)))
        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 0 // no hard line along the edge (standard)
        border.color: ThemeBackend.brutalInk
        clip: true

        // Neo-brutal hard offset shadow (brutal only)
        layer.enabled: root.isBrutal && (root.isOpen || root.introContent > 0.001)
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: root.s(4)
            shadowHorizontalOffset: root.s(4)
        }

        opacity: Math.max(0.0, Math.min(1.0, root.introContent))
        scale: root.panelScale
        transformOrigin: root.onRight ? Item.Right : Item.Left
        transform: Translate {
            x: root.panelTranslateX
            y: root.panelTranslateY
        }

        WallpaperBlur {
            id: panelBlur
            z: -1
            anchors.fill: parent
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            onTextureChanged: Qt.callLater(() => { if (tabBarGlass.active) tabBarGlass.refresh(true); if (contentGlass.active) contentGlass.refresh(true); })
        }

        // Prevent clicks inside panel from closing backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => mouse.accepted = true
        }

        Loader {
            id: underLoader
            readonly property Item frameItem: panel
            z: 0
            anchors.fill: parent
            active: (root.isOpen || closeSequence.running) && Festive.onFor("sidebar")
            sourceComponent: Component {
                SystemPanelChristmasUnder {
                    panel: root
                    sidebar: underLoader.frameItem
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(10)
            spacing: root.s(8)

            // ── Top Navigation Tab Bar Card (iNiR style: active pill with label, others icon-only) ──
            Rectangle {
                id: tabBarCard
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(46)
                radius: panel.boxRadius
                color: root.isBrutal ? ThemeBackend.brutalCreamAlt : (tabBarGlass.active ? "transparent" : (Festive.onFor("sidebar")
                    ? ThemeBackend.faded(Qt.tint(Qt.darker(ThemeBackend.surface0, 1.06), Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.10)))
                    : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))))
                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 0
                border.color: ThemeBackend.brutalInk
                clip: true
                opacity: root.introTabBar
                transform: Translate {
                    x: (root.onRight ? root.rowSlideDistance : -root.rowSlideDistance) * (1.0 - root.introTabBar)
                }

                GlassFill {
                    id: tabBarGlass
                    anchors.fill: parent
                    backdropOverride: panelBlur
                    radius: parent.radius
                    tintColor: ThemeBackend.surface0
                    tintAmount: 0.3
                }

                Flickable {
                    id: tabBarFlick
                    anchors.fill: parent
                    anchors.leftMargin: root.s(6)
                    anchors.rightMargin: root.s(6)
                    anchors.topMargin: root.s(4)
                    anchors.bottomMargin: root.s(4)
                    // Centre the tabs when they fit, and keep normal scrolling when
                    // there are too many to fit in the sidebar.
                    contentWidth: Math.max(width, tabRow.implicitWidth)
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.HorizontalFlick

                    property string hoveredLabel: ""
                    property real hoveredX: 0

                    Row {
                        id: tabRow
                        height: parent.height
                        spacing: root.s(4)
                        x: Math.max(0, (tabBarFlick.width - tabRow.implicitWidth) / 2)
                        Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                        Repeater {
                            model: root.tabs
                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool active: root.activeTabObj && root.activeTabObj.id === modelData.id

                                height: root.s(34)
                                anchors.verticalCenter: parent.verticalCenter
                                width: active ? (tabInner.implicitWidth + root.s(20)) : root.s(34)
                                radius: root.s(17)
                                color: active
                                    ? (Festive.onFor("sidebar") ? Festive.green : (root.isBrutal ? ThemeBackend.brutalYellow : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.92)))
                                    : (root.isBrutal
                                        ? (tabMa.containsMouse ? "#ffffff" : "transparent")
                                        : (tabMa.containsMouse ? Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7) : "transparent"))
                                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : (active ? 1 : 0)
                                border.color: root.isBrutal ? ThemeBackend.brutalInk : (active && Festive.onFor("sidebar") ? Qt.lighter(Festive.gold, 1.1) : Qt.rgba(1, 1, 1, 0.1))

                                Loader {
                                    anchors.fill: parent
                                    active: (root.isOpen || closeSequence.running) && Festive.onFor("sidebar") && tabBtn.active
                                    sourceComponent: Component {
                                        FestiveCandyRing {
                                            cornerRadius: tabBtn.radius
                                            lineWidth: root.s(1.2)
                                            dashLength: root.s(3.2)
                                            stripeColor: Festive.red
                                            creamColor: Festive.cream
                                        }
                                    }
                                }

                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Row {
                                    id: tabInner
                                    anchors.centerIn: parent
                                    height: tabBtn.height
                                    spacing: root.s(6)

                                    // Full-height icon box + explicit alignment keeps the
                                    // icon visually centred regardless of glyph metrics.
                                    Item {
                                        width: root.s(22)
                                        height: parent.height

                                        Text {
                                            anchors.fill: parent
                                            text: tabBtn.modelData.icon
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: root.s(15)
                                            color: (tabBtn.active && Festive.onFor("sidebar")) ? Festive.cream : (root.isBrutal ? (tabBtn.active || tabMa.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalOnCreamAltSub) : (tabBtn.active ? ThemeBackend.text : (tabMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)))
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignVCenter
                                        }
                                    }

                                    Text {
                                        visible: tabBtn.active
                                        text: tabBtn.modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        font.weight: root.isBrutal ? Font.Black : Font.DemiBold
                                        color: (tabBtn.active && Festive.onFor("sidebar")) ? Festive.cream : (root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text)
                                        height: parent.height
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        tabBarFlick.hoveredLabel = tabBtn.modelData.label + " (Right-click: edit tabs)";
                                        tabBarFlick.hoveredX = tabBtn.x + tabBtn.width / 2;
                                    }
                                    onExited: tabBarFlick.hoveredLabel = ""
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.MiddleButton) {
                                            root.setSidebarTabEnabled(tabBtn.modelData.id, false);
                                        } else if (mouse.button === Qt.RightButton) {
                                            root.editingSidebarTabs = !root.editingSidebarTabs;
                                        } else {
                                            root._tabUserChanged = true;
                                            root.activeTabId = tabBtn.modelData.id;
                                        }
                                    }
                                }
                            }
                        }

                        // Inline button to add/remove top sidebar tabs
                        Rectangle {
                            id: editTabsBtn
                            width: root.s(30)
                            height: root.s(30)
                            radius: root.s(15)
                            anchors.verticalCenter: parent.verticalCenter
                            color: root.editingSidebarTabs
                                ? (root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve)
                                : (root.isBrutal
                                    ? (editTabsMa.containsMouse ? "#ffffff" : "transparent")
                                    : (editTabsMa.containsMouse ? Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8) : "transparent"))
                            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                            border.color: root.isBrutal ? ThemeBackend.brutalInk : (root.editingSidebarTabs ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08))

                            Text {
                                anchors.centerIn: parent
                                text: root.editingSidebarTabs ? "✓" : "＋"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(13)
                                font.bold: true
                                color: root.editingSidebarTabs ? (root.isBrutal ? "#ffffff" : ThemeBackend.crust) : (root.isBrutal ? (editTabsMa.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalOnCreamAltSub) : ThemeBackend.subtext0)
                            }

                            MouseArea {
                                id: editTabsMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    tabBarFlick.hoveredLabel = "Add / Remove Tabs";
                                    tabBarFlick.hoveredX = editTabsBtn.x + editTabsBtn.width / 2;
                                }
                                onExited: tabBarFlick.hoveredLabel = ""
                                onClicked: root.editingSidebarTabs = !root.editingSidebarTabs
                            }
                        }
                    }
                }
            }

            // ── Inline Add / Remove Sidebar Tabs Drawer ──
            Rectangle {
                visible: root.editingSidebarTabs
                Layout.fillWidth: true
                Layout.preferredHeight: editTabsCol.implicitHeight + root.s(16)
                radius: panel.boxRadius
                color: root.isBrutal ? ThemeBackend.brutalCreamAlt : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.92)
                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.45)

                ColumnLayout {
                    id: editTabsCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(8)
                    spacing: root.s(6)

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Show / Hide Sidebar Tabs (click to toggle)"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10.5)
                            font.bold: true
                            color: ThemeBackend.text
                        }
                        Rectangle {
                            implicitWidth: showAllTxt.implicitWidth + root.s(10)
                            implicitHeight: root.s(20)
                            radius: root.s(6)
                            color: root.isBrutal ? "#ffffff" : ThemeBackend.surface1
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk
                            Text { id: showAllTxt; anchors.centerIn: parent; text: "Show All"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetAllSidebarTabs() }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: root.s(5)

                        Repeater {
                            model: root.editingSidebarTabs ? root.allTabs : []
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool enabledTab: root.isSidebarTabEnabled(modelData.id)
                                implicitWidth: chipInRow.implicitWidth + root.s(14)
                                implicitHeight: root.s(26)
                                radius: root.s(8)
                                color: enabledTab
                                    ? (root.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.mauve, 0.22))
                                    : (root.isBrutal ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.55))
                                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                                border.color: root.isBrutal ? ThemeBackend.brutalInk : (enabledTab ? Qt.alpha(ThemeBackend.mauve, 0.5) : Qt.rgba(1, 1, 1, 0.08))

                                Row {
                                    id: chipInRow
                                    anchors.centerIn: parent
                                    spacing: root.s(5)
                                    Text {
                                        text: modelData.icon
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(12)
                                        color: enabledTab ? ThemeBackend.mauve : ThemeBackend.subtext0
                                    }
                                    Text {
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(10)
                                        font.bold: enabledTab
                                        color: enabledTab ? (root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text) : ThemeBackend.subtext0
                                    }
                                    Text {
                                        text: enabledTab ? "✕" : "＋"
                                        font.pixelSize: root.s(9)
                                        color: enabledTab ? (root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0) : ThemeBackend.mauve
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setSidebarTabEnabled(modelData.id, !enabledTab)
                                }
                            }
                        }
                    }
                }
            }

            // ── Active Tab Content Card ──
            Rectangle {
                id: contentCard
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: panel.boxRadius
                color: root.isBrutal ? ThemeBackend.brutalCreamAlt : (contentGlass.active ? "transparent" : (Festive.onFor("sidebar")
                    ? ThemeBackend.faded(Qt.tint(Qt.darker(ThemeBackend.surface0, 1.06), Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08)))
                    : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))))
                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 0
                border.color: ThemeBackend.brutalInk
                clip: true
                opacity: root.introContentCard
                transform: Translate {
                    x: (root.onRight ? root.rowSlideDistance : -root.rowSlideDistance) * (1.0 - root.introContentCard)
                }

                GlassFill {
                    id: contentGlass
                    anchors.fill: parent
                    backdropOverride: panelBlur
                    radius: parent.radius
                    tintColor: ThemeBackend.surface0
                    tintAmount: 0.3
                }

                Loader {
                    id: tabContentLoader
                    anchors.fill: parent
                    anchors.margins: root.s(10)
                    active: root.hasOpened
                    asynchronous: true
                    source: root.activeTabObj ? root.activeTabObj.file : "SidebarWidgetsTab.qml"
                    onLoaded: {
                        if (item && item.sidebarRoot !== undefined) item.sidebarRoot = root;
                    }
                }
            }
        }

        // ── Hover tooltip for icon-only tabs ──
        Rectangle {
            z: 20
            visible: tabBarFlick.hoveredLabel !== ""
            // hoveredX is measured inside tabRow, which is itself centred inside
            // tabBarFlick (tabRow.x). Include that offset so the tip lines up with
            // the hovered tab, and keep it live so it tracks centring/flick scroll.
            x: Math.max(root.s(6), Math.min(panel.width - tipText.implicitWidth - root.s(20),
               root.s(16) + tabRow.x + tabBarFlick.hoveredX - tabBarFlick.contentX - (tipText.implicitWidth + root.s(16)) / 2))
            y: root.s(10) + tabBarCard.height + root.s(2)
            implicitWidth: tipText.implicitWidth + root.s(16)
            implicitHeight: root.s(24)
            radius: root.s(8)
            color: root.isBrutal ? ThemeBackend.brutalYellow : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.96)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.35)
            opacity: visible ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 120 } }
            Text {
                id: tipText
                anchors.centerIn: parent
                text: tabBarFlick.hoveredLabel
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(10)
                font.bold: true
                color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
            }
        }

        Loader {
            id: overLoader
            readonly property Item frameItem: panel
            z: 200
            anchors.fill: parent
            active: (root.isOpen || closeSequence.running) && Festive.onFor("sidebar")
            sourceComponent: Component {
                SystemPanelChristmasOver {
                    panel: root
                    sidebar: overLoader.frameItem
                }
            }
        }
    }
}
