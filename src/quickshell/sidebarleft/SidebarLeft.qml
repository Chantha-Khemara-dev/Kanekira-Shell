import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"
import "../reusables"

PanelWindow {
    id: root

    readonly property bool isOpen: SidebarLeftController.isVisible
    screen: SidebarLeftController.targetScreen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    visible: isOpen || closeAnimTimer.running
    color: "transparent"

    WlrLayershell.namespace: "serpantinum-sidebar-left"
    WlrLayershell.layer: WlrLayer.Overlay
    // Without this the fullscreen overlay never receives pointer events, so the
    // click-outside backdrop cannot dismiss it (only the bar's own handler did).
    focusable: isOpen
    WlrLayershell.keyboardFocus: isOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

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
    readonly property real panelWidth: s(Math.max(360, Math.min(600, Number(cfg.width) || 440)))
    readonly property bool closeOnOutside: cfg.closeOnOutside !== false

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
    // Mirrors Bar.qml: a filled bar occupies barHeight + corner radius, while
    // other styles are offset s(4) from the screen edge.
    readonly property real barThickness: {
        let h = Number(barCfg.height) || 40;
        if (isNaN(h)) h = 40;
        h = Math.max(28, Math.min(48, h));
        return Math.round(s(h) + s(barIsFill ? 12 : 4));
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
    readonly property bool barReservesSpace: !barAutohide && !isFullscreenActive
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
    // Match the right sidebar: reserve the bar's thickness plus a small gap so
    // both panels float below the bar, and stay flush with the edge otherwise.
    readonly property real panelTopMargin: belowTopBar ? barThickness + panelBarGap : 0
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

    onIsOpenChanged: {
        if (isOpen) {
            closeAnimTimer.stop();
            focusGrab.forceActiveFocus();
        } else {
            closeAnimTimer.restart();
        }
    }

    Timer {
        id: closeAnimTimer
        interval: 260
        repeat: false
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

    // Floating Glass Panel
    Rectangle {
        id: panel
        width: root.panelWidth
        x: root.panelX
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: root.panelTopMargin
        anchors.bottomMargin: root.panelBottomMargin

        radius: Math.max(root.s(14), ThemeBackend.borderRadius)
        // Float the panel with the same gap on every screen edge, so all four
        // corners can stay rounded instead of flattening against the edge.
        topLeftRadius: radius
        bottomLeftRadius: radius
        topRightRadius: radius
        bottomRightRadius: radius
        // Game mode: no glass and no see-through — fully opaque panel.
        color: panelGlass.active ? "transparent" : (ThemeBackend.gameModeOverride ? ThemeBackend.crust : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.92))
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        clip: true

        opacity: root.isOpen ? 1.0 : 0.0
        transform: Translate {
            x: root.isOpen ? 0 : (root.onRight ? root.s(36) : -root.s(36))
            Behavior on x { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        GlassFill {
            id: panelGlass
            anchors.fill: parent
            radius: parent.radius
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
            tintColor: ThemeBackend.crust
            tintAmount: 0.78
        }

        // Prevent clicks inside panel from closing backdrop
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => mouse.accepted = true
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(12)
            spacing: root.s(10)

            // ── Top Navigation Tab Bar (iNiR style: active pill with label, others icon-only) ──
            Flickable {
                id: tabBarFlick
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(38)
                // Centre the tabs when they fit, and keep normal scrolling when
                // there are too many to fit in the sidebar.
                contentWidth: Math.max(width, tabRow.implicitWidth)
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick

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
                                ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.92)
                                : (tabMa.containsMouse ? Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7) : "transparent")
                            border.width: active ? 1 : 0
                            border.color: Qt.rgba(1, 1, 1, 0.1)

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
                                        color: tabBtn.active ? ThemeBackend.text : (tabMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }
                                }

                                Text {
                                    visible: tabBtn.active
                                    text: tabBtn.modelData.label
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12)
                                    font.weight: Font.DemiBold
                                    color: ThemeBackend.text
                                    height: parent.height
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            MouseArea {
                                id: tabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeTabId = tabBtn.modelData.id
                            }
                        }
                    }
                }
            }

            // Subtle divider
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Qt.rgba(1, 1, 1, 0.07)
            }

            // ── Active Tab Content ──
            Loader {
                id: tabContentLoader
                Layout.fillWidth: true
                Layout.fillHeight: true
                active: root.visible
                source: root.activeTabObj ? root.activeTabObj.file : "SidebarWidgetsTab.qml"
                onLoaded: {
                    if (item && item.sidebarRoot !== undefined) item.sidebarRoot = root;
                }
            }
        }
    }
}
