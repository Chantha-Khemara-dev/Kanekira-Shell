import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../reusables"
import "../reusables/buttons"

Rectangle {
    id: sidebar
    required property var popup
    property alias tabsView: tabsFlickable
    property alias tabsItems: tabsRepeater

    readonly property int curTab: popup ? popup.currentTab : -1
    onCurTabChanged: {
        if (curTab === 0 && tabsFlickable) tabsFlickable.contentY = 0;
    }
    readonly property int expTab: popup ? popup.expandedTab : -1
    readonly property int curSub: popup ? popup.currentSubTab : -1
    readonly property real headerH: popup.s(42)
    readonly property real subH: popup.s(34)
    readonly property real gap: popup.s(4)
    readonly property real subIndent: popup.compact ? 0 : popup.s(22)
    readonly property real iconBox: popup.s(28)
    property color activeColor: (popup && popup.currentTabModel)
        ? tabAccent(popup.currentTabModel.key || popup.currentTabModel.id)
        : ThemeBackend.mauve
    Behavior on activeColor { ColorAnimation { duration: 160 } }
    readonly property color idleColor: sidebar.brutalUiEnabled ? "#3d352e" : ThemeBackend.subtext1
    readonly property color hoverFill: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalYellow, 0.22) : ThemeBackend.subtleFill(0.055)

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { sidebar.brutalCfgRev++; }
        function onSettingsLoaded() { sidebar.brutalCfgRev++; }
        function onRawSettingsChanged() { sidebar.brutalCfgRev++; }
    }

    readonly property bool brutalUiEnabled: {
        let _d = brutalCfgRev;
        if (typeof Config === "undefined") return false;
        let gen = Config.getSetting("general", {}) || {};
        let thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    function toggleBrutalUi() {
        if (typeof Config === "undefined") return;
        // Effective state is general OR theme (brutalUiEnabled below), so the
        // toggle must write BOTH keys — flipping only "general" while
        // theme.brutalUi stays true leaves the OR true and the click looks
        // like a no-op in both directions.
        let nextVal = !sidebar.brutalUiEnabled;
        let gen = Object.assign({}, Config.getSetting("general", {}) || {});
        gen.brutalUi = nextVal;
        Config.setSetting("general", gen);
        let thm = Object.assign({}, Config.getSetting("theme", {}) || {});
        thm.brutalUi = nextVal;
        Config.setSetting("theme", thm);
        sidebar.brutalCfgRev++;
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"

    function brutalIconGlyphColor(col) {
        if (!col) return sidebar.brutalInk;
        return Qt.darker(col, 1.7);
    }

    function itemRadius(h) {
        return sidebar.brutalUiEnabled ? popup.s(9) : popup.s(12);
    }

    property bool navEditMode: false
    property var hiddenTabs: {
        const h = Config.getSetting("guide.hiddenTabs", []);
        return Array.isArray(h) ? h : [];
    }
    function isTabHidden(key) {
        return hiddenTabs.indexOf(String(key || "")) !== -1;
    }
    function toggleTabHidden(key) {
        const k = String(key || "");
        if (!k || k === "home") return;
        let arr = hiddenTabs.slice();
        const idx = arr.indexOf(k);
        if (idx >= 0) arr.splice(idx, 1);
        else arr.push(k);
        hiddenTabs = arr;
        Config.setSetting("guide.hiddenTabs", arr);
    }

    function tabAccent(key) {
        let k = (key || "").toLowerCase();
        if (k === "home" || k === "welcome") return "#89b4fa";
        if (k === "hub") return "#fab387";
        if (k === "theme") return "#cba6f7";
        if (k === "theme_wallpapers") return "#f5c2e7";
        if (k === "display_widgets") return "#f9e2af";
        if (k === "ricelin") return "#a6e3a1";
        if (k === "theme_apps") return "#b4befe";
        if (k === "bar") return "#fab387";
        if (k === "bar_modules") return "#f9e2af";
        if (k === "orbit") return "#cba6f7";
        if (k === "dock") return "#74c7ec";
        if (k === "launcher") return "#89b4fa";
        if (k === "sidebar") return "#f9e2af";
        if (k === "overlay") return "#f38ba8";
        if (k === "display_lockscreen") return "#94e2d5";
        if (k === "notifications") return "#f5c2e7";
        if (k === "notifications_styles") return "#cba6f7";
        if (k === "osd") return "#74c7ec";
        if (k === "screenshot") return "#a6e3a1";
        if (k === "general_weather") return "#89b4fa";
        if (k === "general") return "#b4befe";
        if (k === "display") return "#74c7ec";
        if (k === "general_presets") return "#fab387";
        if (k === "hyprland") return "#a6e3a1";
        if (k === "shortcuts") return "#f9e2af";
        if (k === "wellbeing") return "#94e2d5";
        if (k === "idle") return "#cba6f7";
        if (k === "about") return "#bac2de";
        return ThemeBackend.mauve;
    }

    function sectionLabelFor(key) {
        let k = (key || "").toLowerCase();
        if (k === "home") return "Essentials";
        if (k === "theme") return "Appearance";
        if (k === "bar") return "Shell";
        if (k === "notifications") return "Tools & Feed";
        if (k === "general") return "System & Core";
        if (k === "about") return "Information";
        return "";
    }

    x: I18n.rtl ? (parent.width - width) : 0
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: popup.compact ? popup.s(64) : (popup.width < popup.s(960) ? popup.s(220) : popup.s(280))
    color: sidebar.brutalUiEnabled
        ? sidebar.brutalCream
        : (sidebarGlass.active ? "transparent" : Qt.rgba(ThemeBackend.mantle.r, ThemeBackend.mantle.g, ThemeBackend.mantle.b, 0.78))

    topLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    topRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0

    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    opacity: popup.introSidebar
    transform: Translate { x: (I18n.rtl ? popup.s(30) : popup.s(-30)) * (1.0 - popup.introSidebar) }

    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: !I18n.rtl ? parent.right : undefined
        anchors.left: I18n.rtl ? parent.left : undefined
        width: sidebar.brutalUiEnabled ? 2 : 1
        color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtleBorder(0.08)
    }

    GlassFill {
        id: sidebarGlass
        visible: !sidebar.brutalUiEnabled
        anchors.fill: parent
        topLeftRadius: sidebar.topLeftRadius
        topRightRadius: sidebar.topRightRadius
        bottomLeftRadius: sidebar.bottomLeftRadius
        bottomRightRadius: sidebar.bottomRightRadius
        tintColor: ThemeBackend.mantle
        tintAmount: 0.25
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: popup.s(12)
        spacing: popup.s(10)

        // ── Material 3 Expressive Settings Header Row ──
        RowLayout {
            visible: !popup.compact
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            Layout.leftMargin: popup.s(6)
            Layout.rightMargin: popup.s(4)
            Layout.topMargin: popup.s(4)
            Layout.preferredHeight: popup.s(36)
            spacing: popup.s(6)

            Text {
                Layout.fillWidth: true
                horizontalAlignment: I18n.textAlignment
                text: I18n.t("guide.settings", "Settings")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(20)
                font.weight: sidebar.brutalUiEnabled ? Font.Black : Font.Bold
                color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.text
            }

            IconButton {
                id: brutalTopBtn
                size: popup.s(28)
                cornerRadius: popup.s(14)
                buttonIcon: "󰏘"
                iconFontSize: popup.s(14)
                accentColor: sidebar.brutalUiEnabled ? sidebar.brutalYellow : ThemeBackend.subtleFill(0.06)
                textColor: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtext0
                onClicked: sidebar.toggleBrutalUi()
                ToolTip {
                    id: brutalTopTip
                    visible: brutalTopBtn.isHoveredOrHighlighted
                    delay: 200
                    y: brutalTopBtn.height + popup.s(6)
                    padding: popup.s(7)
                    text: sidebar.brutalUiEnabled ? "Switch all tabs to Standard UI" : "Switch all tabs to Neo-Brutal UI"
                    contentItem: Text { text: brutalTopTip.text; color: sidebar.brutalUiEnabled ? sidebar.brutalCream : ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: popup.s(10.5) }
                    background: Rectangle { color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.surface0; radius: popup.s(8); border.width: sidebar.brutalUiEnabled ? 2 : 1; border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtleBorder(0.14) }
                }
            }

            IconButton {
                id: histBtn
                size: popup.s(28)
                cornerRadius: popup.s(14)
                buttonIcon: "󰋚"
                iconFontSize: popup.s(14)
                accentColor: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalTeal, 0.26) : ThemeBackend.subtleFill(0.06)
                textColor: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtext0
                onClicked: if (popup && typeof popup.goBackTab === "function") popup.goBackTab()
                ToolTip {
                    id: histTip
                    visible: histBtn.isHoveredOrHighlighted
                    delay: 200
                    y: histBtn.height + popup.s(6)
                    padding: popup.s(7)
                    text: "Previous page"
                    contentItem: Text { text: histTip.text; color: sidebar.brutalUiEnabled ? sidebar.brutalCream : ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: popup.s(10.5) }
                    background: Rectangle { color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.surface0; radius: popup.s(8); border.width: sidebar.brutalUiEnabled ? 2 : 1; border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtleBorder(0.14) }
                }
            }

            IconButton {
                id: editNavBtn
                size: popup.s(28)
                cornerRadius: popup.s(14)
                buttonIcon: sidebar.navEditMode ? "󰄬" : "󰏫"
                iconFontSize: popup.s(14)
                accentColor: sidebar.navEditMode
                    ? (sidebar.brutalUiEnabled ? sidebar.brutalTeal : ThemeBackend.green)
                    : (sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalPurple, 0.24) : ThemeBackend.subtleFill(0.06))
                textColor: sidebar.navEditMode
                    ? (sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.onColor(ThemeBackend.green))
                    : (sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtext0)
                onClicked: sidebar.navEditMode = !sidebar.navEditMode
                ToolTip {
                    id: editNavTip
                    visible: editNavBtn.isHoveredOrHighlighted
                    delay: 200
                    y: editNavBtn.height + popup.s(6)
                    padding: popup.s(7)
                    text: sidebar.navEditMode ? "Done editing" : "Edit navigation"
                    contentItem: Text { text: editNavTip.text; color: sidebar.brutalUiEnabled ? sidebar.brutalCream : ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: popup.s(10.5) }
                    background: Rectangle { color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.surface0; radius: popup.s(8); border.width: sidebar.brutalUiEnabled ? 2 : 1; border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtleBorder(0.14) }
                }
            }

            IconButton {
                id: popoutBtn
                size: popup.s(28)
                cornerRadius: popup.s(14)
                buttonIcon: (popup && popup.hostWindow && typeof popup.hostWindow.openAsOverlay === "function") ? "󰌨" : "󰏌"
                iconFontSize: popup.s(14)
                accentColor: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalCoral, 0.24) : ThemeBackend.subtleFill(0.06)
                textColor: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtext0
                onClicked: {
                    const key = (popup && popup.currentTabModel) ? String(popup.currentTabModel.key || "home") : "home";
                    if (popup && popup.hostWindow && typeof popup.hostWindow.openAsWindow === "function") {
                        popup.hostWindow.openAsWindow(key);
                    } else if (popup && popup.hostWindow && typeof popup.hostWindow.openAsOverlay === "function") {
                        popup.hostWindow.openAsOverlay(key);
                    }
                }
                ToolTip {
                    id: popoutTip
                    visible: popoutBtn.isHoveredOrHighlighted
                    delay: 200
                    y: popoutBtn.height + popup.s(6)
                    padding: popup.s(7)
                    text: (popup && popup.hostWindow && typeof popup.hostWindow.openAsOverlay === "function") ? "Switch to popup" : "Open as a window"
                    contentItem: Text { text: popoutTip.text; color: sidebar.brutalUiEnabled ? sidebar.brutalCream : ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: popup.s(10.5) }
                    background: Rectangle { color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.surface0; radius: popup.s(8); border.width: sidebar.brutalUiEnabled ? 2 : 1; border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtleBorder(0.14) }
                }
            }
        }

        // Editing navigation banner (when navEditMode active)
        Rectangle {
            visible: !popup.compact && sidebar.navEditMode
            Layout.fillWidth: true
            Layout.preferredHeight: popup.s(32)
            radius: popup.s(10)
            color: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalTeal, 0.28) : Qt.rgba(0.65, 0.89, 0.63, 0.16)
            border.width: sidebar.brutalUiEnabled ? 2 : 1
            border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : Qt.rgba(0.65, 0.89, 0.63, 0.35)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: popup.s(10)
                anchors.rightMargin: popup.s(10)
                spacing: popup.s(6)
                Text { text: "󰏫"; font.family: ThemeBackend.iconFont; font.pixelSize: popup.s(12); color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.green }
                Text { Layout.fillWidth: true; text: "Editing navigation"; font.family: ThemeBackend.fontFamily; font.pixelSize: popup.s(11); font.bold: true; color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.green }
                Text { text: "󰄬"; font.family: ThemeBackend.iconFont; font.pixelSize: popup.s(13); color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.green }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: sidebar.navEditMode = false
            }
        }

        // ── Sleek Recessed Search Pill with Keycap Hint ──
        Rectangle {
            visible: !popup.compact
            Layout.fillWidth: true
            Layout.preferredHeight: popup.s(36)
            radius: sidebar.brutalUiEnabled ? popup.s(10) : popup.s(12)
            color: sidebar.brutalUiEnabled
                ? (popup.searchActive ? Qt.alpha(sidebar.brutalPurple, 0.22) : sidebar.brutalCreamAlt)
                : (popup.searchActive
                    ? Qt.alpha(ThemeBackend.mauve, 0.12)
                    : (searchPillHover.containsMouse ? ThemeBackend.subtleFill(0.085) : ThemeBackend.subtleFill(0.045)))
            border.width: sidebar.brutalUiEnabled ? 2 : 1
            border.color: sidebar.brutalUiEnabled
                ? (popup.searchActive ? sidebar.brutalPurple : sidebar.brutalInk)
                : (popup.searchActive
                    ? Qt.alpha(ThemeBackend.mauve, 0.65)
                    : (searchPillHover.containsMouse ? ThemeBackend.subtleBorder(0.16) : ThemeBackend.subtleBorder(0.08)))
            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: popup.s(11)
                anchors.rightMargin: popup.s(8)
                spacing: popup.s(8)
                Text {
                    text: "󰍉"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(14)
                    color: sidebar.brutalUiEnabled
                        ? sidebar.brutalInk
                        : (popup.searchActive ? ThemeBackend.mauve : ThemeBackend.subtext0)
                }
                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.search.placeholder", "Search settings...")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(12)
                    font.weight: sidebar.brutalUiEnabled ? Font.Medium : Font.Normal
                    color: sidebar.brutalUiEnabled ? sidebar.brutalInkSub : ThemeBackend.subtext0
                    elide: Text.ElideRight
                }
                Rectangle {
                    implicitWidth: popup.s(20)
                    implicitHeight: popup.s(19)
                    radius: popup.s(5)
                    color: sidebar.brutalUiEnabled ? sidebar.brutalYellow : ThemeBackend.subtleFill(0.07)
                    border.width: sidebar.brutalUiEnabled ? 1.5 : 1
                    border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtleBorder(0.10)
                    Text {
                        anchors.centerIn: parent
                        text: "/"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(10)
                        font.bold: true
                        color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtext0
                    }
                }
            }

            MouseArea {
                id: searchPillHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: popup.searchActive ? popup.closeSearch() : popup.openSearch()
            }
        }

        IconButton {
            visible: popup.compact
            size: popup.s(34)
            Layout.preferredWidth: popup.s(34)
            Layout.preferredHeight: popup.s(34)
            Layout.alignment: Qt.AlignHCenter
            cornerRadius: popup.s(10)
            buttonIcon: "󰍉"
            iconFontSize: popup.s(15)
            glassShadow: 0
            accentColor: sidebar.brutalUiEnabled
                ? (popup.searchActive ? sidebar.brutalYellow : Qt.alpha(sidebar.brutalPurple, 0.24))
                : (popup.searchActive ? Qt.alpha(ThemeBackend.mauve, 0.18) : Qt.alpha(ThemeBackend.surface0, 0.7))
            textColor: sidebar.brutalUiEnabled ? sidebar.brutalInk : (popup.searchActive ? ThemeBackend.mauve : ThemeBackend.text)
            onClicked: popup.searchActive ? popup.closeSearch() : popup.openSearch()
        }

        // ── Navigation List ──
        Flickable {
            id: tabsFlickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: Math.max(tabsCol.implicitHeight + popup.s(10), navDragOverlay.lockedContentH)
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: !(sidebar.navEditMode && navDragOverlay.pressed)

            Rectangle {
                id: activeHighlight
                z: -1
                radius: sidebar.itemRadius(height)
                color: sidebar.brutalUiEnabled
                    ? Qt.alpha(sidebar.activeColor, 0.25)
                    : (activeGlass.active ? "transparent" : Qt.alpha(sidebar.activeColor, 0.16))
                border.width: sidebar.brutalUiEnabled ? 2 : 1
                border.color: sidebar.brutalUiEnabled ? sidebar.brutalInk : Qt.alpha(sidebar.activeColor, 0.30)
                visible: activeDelegate !== null
                property bool ready: false
                Timer { interval: 500; running: true; onTriggered: activeHighlight.ready = true }

                GlassFill {
                    id: activeGlass
                    visible: !sidebar.brutalUiEnabled
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: sidebar.activeColor
                    tintAmount: 0.24
                    press: 0.3 + 0.7 * activeHighlight.lift
                }

                // Glowing active side accent pill
                Rectangle {
                    visible: !popup.compact
                    width: sidebar.brutalUiEnabled ? popup.s(4) : popup.s(3)
                    height: Math.max(popup.s(14), parent.height - popup.s(14))
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: !I18n.rtl ? parent.left : undefined
                    anchors.right: I18n.rtl ? parent.right : undefined
                    anchors.leftMargin: popup.s(3)
                    anchors.rightMargin: popup.s(3)
                    color: sidebar.brutalUiEnabled ? sidebar.brutalInk : sidebar.activeColor
                }

                readonly property bool isMoving: Math.abs(y - targetY) > 0.5 || Math.abs(subMix - (isSub ? 1 : 0)) > 0.01
                property real lift: (!sidebar.brutalUiEnabled && activeGlass.active && isMoving) ? 1.0 : 0.0
                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                scale: 1.0 + 0.03 * lift
                opacity: popup.getTabOpacity(sidebar.curTab)
                transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(sidebar.curTab)) }

                readonly property Item activeDelegate: { void tabsRepeater.count; return (sidebar.curTab >= 0) ? tabsRepeater.itemAt(sidebar.curTab) : null; }
                readonly property bool isSub: sidebar.curTab === sidebar.expTab && sidebar.expTab !== -1
                readonly property real baseY: activeDelegate ? activeDelegate.y + activeDelegate.sepH : 0
                readonly property real subIndent: sidebar.subIndent
                property real subMix: isSub ? 1.0 : 0.0
                Behavior on subMix { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                readonly property real targetX: subIndent * subMix
                readonly property real targetY: isSub ? baseY + sidebar.headerH + popup.s(4) + sidebar.curSub * (sidebar.subH + sidebar.gap) : baseY
                readonly property real targetW: tabsCol.width - subIndent * subMix
                readonly property real targetH: isSub ? sidebar.subH : sidebar.headerH

                x: targetX
                y: targetY
                width: targetW
                height: targetH

                Behavior on y { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                Behavior on height { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
            }

            MouseArea {
                id: navDragOverlay
                visible: sidebar.navEditMode && !popup.compact
                x: 0
                y: 0
                width: Math.max(popup.s(42), tabsCol.width - popup.s(40))
                height: Math.max(tabsFlickable.height, tabsCol.height, lockedContentH)
                z: 100
                preventStealing: true
                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                property int dragIdx: -1
                property real startViewY: 0
                property real lastSwapViewY: 0
                property real lockedContentH: 0
                property bool dragMoved: false

                function indexAtY(py) {
                    for (let i = 0; i < tabsRepeater.count; i++) {
                        const item = tabsRepeater.itemAt(i);
                        if (item && item.visible && py >= item.y && py <= item.y + item.height) {
                            return i;
                        }
                    }
                    return -1;
                }

                onWheel: (wheel) => { wheel.accepted = false; }
                onPressed: (mouse) => {
                    const idx = indexAtY(mouse.y);
                    const vy = mouse.y - tabsFlickable.contentY;
                    dragMoved = false;
                    startViewY = vy;
                    lastSwapViewY = vy;
                    lockedContentH = tabsCol.implicitHeight + popup.s(10);
                    dragIdx = idx >= 0 ? idx : -1;
                }
                onPositionChanged: (mouse) => {
                    if (!pressed || dragIdx <= 0) return;
                    const vy = mouse.y - tabsFlickable.contentY;
                    if (!dragMoved && Math.abs(vy - startViewY) < popup.s(6)) return;
                    dragMoved = true;
                    const step = popup.s(34);
                    const dy = vy - lastSwapViewY;
                    if (dy >= step && dragIdx < popup.tabsModel.length - 1) {
                        popup.moveTab(dragIdx, 1);
                        dragIdx++;
                        lastSwapViewY += step;
                    } else if (dy <= -step && dragIdx > 1) {
                        popup.moveTab(dragIdx, -1);
                        dragIdx--;
                        lastSwapViewY -= step;
                    }
                }
                onReleased: {
                    if (!dragMoved && dragIdx >= 0) popup.gotoTab(dragIdx, 0);
                    dragIdx = -1;
                    dragMoved = false;
                    lockedContentH = 0;
                }
                onCanceled: {
                    dragIdx = -1;
                    dragMoved = false;
                    lockedContentH = 0;
                }
            }

            ColumnLayout {
                id: tabsCol
                width: tabsFlickable.width
                spacing: sidebar.gap

                Repeater {
                    id: tabsRepeater
                    model: popup.tabsModel
                    delegate: ColumnLayout {
                        id: tabDelegate
                        required property var modelData
                        required property int index

                        readonly property int tabIndex: index
                        readonly property string tabKey: String(modelData.key || modelData.id || "")
                        readonly property bool isHidden: sidebar.isTabHidden(tabKey)
                        visible: sidebar.navEditMode || !isHidden
                        readonly property color tabColor: sidebar.tabAccent(modelData.key || modelData.id)
                        readonly property string secLabel: sidebar.sectionLabelFor(modelData.key || modelData.id)
                        opacity: isHidden ? 0.45 : popup.getTabOpacity(tabIndex)
                        transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(tabIndex)) }
                        readonly property bool hasSubtabs: Boolean(modelData.subtabs && modelData.subtabs.length > 0)
                        readonly property bool isExpanded: hasSubtabs && sidebar.expTab === tabIndex
                        readonly property real fullSubtabsHeight: hasSubtabs ? (modelData.subtabs.length * sidebar.subH + (modelData.subtabs.length - 1) * sidebar.gap + popup.s(8)) : 0
                        readonly property real sepH: modelData.separatorBefore ? (popup.compact ? (popup.s(14) + 1) : popup.s(26)) : 0
                        property real expandProgress: isExpanded ? 1.0 : 0.0
                        Behavior on expandProgress { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Layout.fillWidth: true
                        spacing: 0

                        // Category divider (labeled in expanded mode, crisp line in compact mode)
                        Item {
                            visible: !!tabDelegate.modelData.separatorBefore
                            Layout.fillWidth: true
                            Layout.preferredHeight: tabDelegate.sepH

                            Rectangle {
                                visible: popup.compact
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: popup.s(10)
                                anchors.rightMargin: popup.s(10)
                                height: sidebar.brutalUiEnabled ? 2 : 1
                                color: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalInk, 0.25) : Qt.alpha(ThemeBackend.surface2, 0.45)
                            }

                            RowLayout {
                                visible: !popup.compact
                                anchors.fill: parent
                                anchors.leftMargin: popup.s(10)
                                anchors.rightMargin: popup.s(10)
                                anchors.topMargin: popup.s(8)
                                spacing: popup.s(8)

                                Text {
                                    visible: tabDelegate.secLabel !== ""
                                    Layout.maximumWidth: parent.width - popup.s(24)
                                    text: tabDelegate.secLabel.toUpperCase()
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: popup.s(9.5)
                                    font.weight: sidebar.brutalUiEnabled ? Font.Black : Font.Bold
                                    font.letterSpacing: 1.1
                                    elide: Text.ElideRight
                                    color: sidebar.brutalUiEnabled ? sidebar.brutalInkSub : ThemeBackend.subtext0
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: sidebar.brutalUiEnabled ? 2 : 1
                                    color: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalInk, 0.22) : Qt.alpha(ThemeBackend.surface2, 0.45)
                                }
                            }
                        }

                        Rectangle {
                            id: header
                            Layout.fillWidth: true
                            Layout.preferredHeight: sidebar.headerH
                            radius: sidebar.itemRadius(height)
                            property bool active: false
                            Component.onCompleted: active = Qt.binding(() => tabDelegate.hasSubtabs ? (sidebar.curTab === tabDelegate.tabIndex && !tabDelegate.isExpanded) : (sidebar.curTab === tabDelegate.tabIndex))
                            readonly property bool branchActive: sidebar.curTab === tabDelegate.tabIndex
                            readonly property color fg: sidebar.brutalUiEnabled
                                ? ((active || branchActive) ? sidebar.brutalInk : (headerMa.containsMouse ? sidebar.brutalInk : sidebar.brutalInkSub))
                                : ((active || branchActive) ? ThemeBackend.text : (headerMa.containsMouse ? ThemeBackend.text : sidebar.idleColor))
                            color: (!active && headerMa.containsMouse && !headerHoverGlass.active) ? sidebar.hoverFill : "transparent"
                            Behavior on color { ColorAnimation { duration: 100 } }

                            GlassFill {
                                id: headerHoverGlass
                                visible: !sidebar.brutalUiEnabled
                                anchors.fill: parent
                                radius: parent.radius
                                allowed: headerMa.containsMouse && !header.active
                                tintColor: ThemeBackend.surface1
                                tintAmount: 0.22
                                press: headerMa.pressed ? 0.8 : 0.2
                            }

                            RowLayout {
                                layoutDirection: I18n.layoutDirection
                                anchors.fill: parent
                                anchors.leftMargin: popup.compact ? (header.width - sidebar.iconBox) / 2 : popup.s(10)
                                anchors.rightMargin: popup.compact ? (header.width - sidebar.iconBox) / 2 : popup.s(10)
                                spacing: popup.s(10)

                                // Drag handle (⋮⋮) in navEditMode like inir
                                Text {
                                    visible: sidebar.navEditMode && !popup.compact && tabDelegate.tabKey !== "home"
                                    text: "󰇙"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(15)
                                    color: (navDragOverlay.pressed && navDragOverlay.dragIdx === tabDelegate.tabIndex)
                                        ? (sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.mauve)
                                        : (sidebar.brutalUiEnabled ? sidebar.brutalInkSub : ThemeBackend.subtext0)
                                    Layout.alignment: Qt.AlignVCenter
                                }

                                // Soft Pastel Icon Badge (Material 3 / Neo-Brutal Pastel Pill)
                                Rectangle {
                                    Layout.preferredWidth: sidebar.iconBox
                                    Layout.preferredHeight: sidebar.iconBox
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: sidebar.brutalUiEnabled ? popup.s(8) : (sidebar.iconBox / 2)
                                    // Brutal: solid vivid chip (translucent fills washed
                                    // out to faint grey against the tinted background).
                                    color: sidebar.brutalUiEnabled
                                        ? ((header.active || header.branchActive)
                                            ? tabDelegate.tabColor
                                            : (headerMa.containsMouse ? Qt.lighter(tabDelegate.tabColor, 1.10) : tabDelegate.tabColor))
                                        : ((header.active || header.branchActive)
                                            ? tabDelegate.tabColor
                                            : (headerMa.containsMouse ? Qt.alpha(tabDelegate.tabColor, 0.85) : Qt.alpha(tabDelegate.tabColor, 0.72)))
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        width: popup.s(16)
                                        height: popup.s(16)
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: tabDelegate.modelData.icon || "󰒓"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: popup.s(14)
                                        fontSizeMode: Text.Fit
                                        minimumPixelSize: popup.s(10)
                                        color: sidebar.brutalUiEnabled
                                            ? sidebar.brutalIconGlyphColor(tabDelegate.tabColor)
                                            : ThemeBackend.onColor(tabDelegate.tabColor)
                                    }
                                }

                                Text {
                                    visible: !popup.compact
                                    text: I18n.t("guide.tabs." + (tabDelegate.modelData.key || tabDelegate.modelData.id).toLowerCase(), tabDelegate.modelData.name || tabDelegate.modelData.id)
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: (header.active || header.branchActive)
                                        ? (sidebar.brutalUiEnabled ? Font.Bold : Font.DemiBold)
                                        : (sidebar.brutalUiEnabled ? Font.Medium : Font.Medium)
                                    font.pixelSize: popup.s(12.5)
                                    color: header.fg
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    horizontalAlignment: I18n.textAlignment
                                    elide: Text.ElideRight
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                }

                                Text {
                                    visible: sidebar.navEditMode && !popup.compact && tabDelegate.tabKey !== "home"
                                    text: tabDelegate.isHidden ? "󰈉" : "󰈈"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(15)
                                    color: tabDelegate.isHidden
                                        ? (sidebar.brutalUiEnabled ? sidebar.brutalInkSub : ThemeBackend.subtext0)
                                        : (sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.green)
                                    Layout.alignment: Qt.AlignVCenter
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: -popup.s(4)
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: sidebar.toggleTabHidden(tabDelegate.tabKey)
                                    }
                                }

                                Text {
                                    visible: !sidebar.navEditMode && tabDelegate.hasSubtabs && !popup.compact
                                    text: "󰅀"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(14)
                                    color: header.branchActive
                                        ? (sidebar.brutalUiEnabled ? sidebar.brutalInk : sidebar.activeColor)
                                        : (sidebar.brutalUiEnabled ? sidebar.brutalInkSub : ThemeBackend.subtext0)
                                    Layout.alignment: Qt.AlignVCenter
                                    rotation: tabDelegate.expandProgress * 180
                                }
                            }

                            MouseArea {
                                id: headerMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (sidebar.navEditMode) {
                                        sidebar.toggleTabHidden(tabDelegate.tabKey);
                                        return;
                                    }
                                    popup.closeSearch();
                                    popup.forceActiveFocus();
                                    if (tabDelegate.hasSubtabs) {
                                        if (popup.expandedTab === tabDelegate.tabIndex) {
                                            popup.expandedTab = -1;
                                        } else {
                                            popup.expandedTab = tabDelegate.tabIndex;
                                            if (popup.currentTab !== tabDelegate.tabIndex) {
                                                popup.currentTab = tabDelegate.tabIndex;
                                                popup.currentSubTab = 0;
                                            }
                                        }
                                    } else {
                                        popup.expandedTab = -1;
                                        popup.currentTab = tabDelegate.tabIndex;
                                        popup.currentSubTab = 0;
                                    }
                                }
                            }
                        }

                        Item {
                            visible: tabDelegate.hasSubtabs && tabDelegate.expandProgress > 0.001
                            Layout.fillWidth: true
                            Layout.preferredHeight: tabDelegate.fullSubtabsHeight * tabDelegate.expandProgress
                            opacity: Math.max(0.0, (tabDelegate.expandProgress - 0.15) / 0.85)
                            clip: true

                            // Subtle vertical tree guide line for expanded subtabs
                            Rectangle {
                                visible: !popup.compact
                                x: I18n.rtl ? (parent.width - popup.s(16)) : popup.s(15)
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: popup.s(6)
                                anchors.bottomMargin: popup.s(6)
                                width: popup.s(2)
                                radius: width / 2
                                color: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalInk, 0.35) : Qt.alpha(tabDelegate.tabColor, 0.28)
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: popup.s(2)
                                anchors.bottomMargin: popup.s(2)
                                radius: ThemeBackend.borderRadius
                                color: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalCreamAlt, 0.8) : Qt.alpha(ThemeBackend.surface1, 0.45)
                                visible: popup.compact
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.topMargin: popup.s(4)
                                anchors.bottomMargin: popup.s(4)
                                anchors.leftMargin: I18n.rtl ? 0 : sidebar.subIndent
                                anchors.rightMargin: I18n.rtl ? sidebar.subIndent : 0
                                spacing: sidebar.gap

                                Repeater {
                                    model: tabDelegate.hasSubtabs ? tabDelegate.modelData.subtabs : []
                                    delegate: Rectangle {
                                        id: sub
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: sidebar.subH
                                        radius: sidebar.itemRadius(height)

                                        readonly property int subIndex: index
                                        readonly property int parentIndex: tabDelegate.tabIndex
                                        property bool isCurrent: false
                                        Component.onCompleted: isCurrent = Qt.binding(() => sidebar.curTab === parentIndex && sidebar.expTab === parentIndex && sidebar.curSub === subIndex)
                                        readonly property color activeInk: sidebar.brutalUiEnabled
                                            ? sidebar.brutalInk
                                            : (ThemeBackend.isLight ? Qt.darker(tabDelegate.tabColor, 1.8) : sidebar.activeColor)
                                        readonly property color fg: isCurrent
                                            ? activeInk
                                            : (subMa.containsMouse
                                                ? (sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.text)
                                                : sidebar.idleColor)
                                        color: (!isCurrent && subMa.containsMouse && !subHoverGlass.active) ? sidebar.hoverFill : "transparent"
                                        Behavior on color { ColorAnimation { duration: 100 } }

                                        GlassFill {
                                            id: subHoverGlass
                                            visible: !sidebar.brutalUiEnabled
                                            anchors.fill: parent
                                            radius: parent.radius
                                            allowed: subMa.containsMouse && !sub.isCurrent
                                            tintColor: ThemeBackend.surface1
                                            tintAmount: 0.22
                                            press: subMa.pressed ? 0.8 : 0.2
                                        }

                                        RowLayout {
                                            layoutDirection: I18n.layoutDirection
                                            anchors.fill: parent
                                            anchors.leftMargin: popup.compact ? (sub.width - sidebar.iconBox) / 2 : popup.s(11)
                                            anchors.rightMargin: popup.compact ? (sub.width - sidebar.iconBox) / 2 : popup.s(10)
                                            spacing: popup.s(9)

                                            Rectangle {
                                                Layout.preferredWidth: popup.s(20)
                                                Layout.preferredHeight: popup.s(20)
                                                Layout.alignment: Qt.AlignVCenter | (popup.compact ? Qt.AlignHCenter : Qt.AlignLeft)
                                                radius: popup.s(6)
                                                color: sidebar.brutalUiEnabled
                                                    ? (sub.isCurrent ? tabDelegate.tabColor : (subMa.containsMouse ? Qt.lighter(tabDelegate.tabColor, 1.10) : tabDelegate.tabColor))
                                                    : (sub.isCurrent
                                                        ? Qt.alpha(tabDelegate.tabColor, 0.22)
                                                        : (subMa.containsMouse ? ThemeBackend.subtleFill(0.08) : ThemeBackend.subtleFill(0.03)))
                                                Behavior on color { ColorAnimation { duration: 120 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    width: popup.s(14)
                                                    height: popup.s(14)
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: sub.modelData.icon || "󰒓"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: popup.s(12)
                                                    fontSizeMode: Text.Fit
                                                    minimumPixelSize: popup.s(9)
                                                    color: sidebar.brutalUiEnabled
                                                        ? sidebar.brutalIconGlyphColor(tabDelegate.tabColor)
                                                        : (sub.isCurrent ? sub.activeInk : sub.fg)
                                                    Behavior on color { ColorAnimation { duration: 100 } }
                                                }
                                            }

                                            Text {
                                                visible: !popup.compact
                                                text: I18n.t("guide.tabs." + (sub.modelData.key || sub.modelData.id).toLowerCase(), sub.modelData.name || sub.modelData.id)
                                                font.family: ThemeBackend.fontFamily
                                                font.weight: sub.isCurrent ? Font.DemiBold : Font.Medium
                                                font.pixelSize: popup.s(12)
                                                color: sub.fg
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                horizontalAlignment: I18n.textAlignment
                                                elide: Text.ElideRight
                                                Behavior on color { ColorAnimation { duration: 100 } }
                                            }
                                        }

                                        MouseArea {
                                            id: subMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                popup.closeSearch();
                                                popup.forceActiveFocus();
                                                popup.currentTab = tabDelegate.tabIndex;
                                                popup.expandedTab = tabDelegate.tabIndex;
                                                popup.currentSubTab = sub.index;
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Bottom UI Switcher Button (ប្ដូរ UI ទាំងអស់ទៅមក) ──
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: popup.compact ? popup.s(34) : popup.s(36)
            radius: sidebar.brutalUiEnabled ? popup.s(8) : popup.s(11)
            color: sidebar.brutalUiEnabled
                ? (bottomUiMa.containsMouse ? Qt.lighter(sidebar.brutalYellow, 1.05) : sidebar.brutalYellow)
                : (bottomUiMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : Qt.alpha(ThemeBackend.surface0, 0.85))
            border.width: sidebar.brutalUiEnabled ? 2 : 1
            border.color: sidebar.brutalUiEnabled
                ? sidebar.brutalInk
                : (bottomUiMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.55) : ThemeBackend.subtleBorder(0.12))
            Behavior on color { ColorAnimation { duration: 120 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: popup.compact ? 0 : popup.s(10)
                anchors.rightMargin: popup.compact ? 0 : popup.s(10)
                spacing: popup.s(8)

                Text {
                    Layout.alignment: Qt.AlignVCenter | (popup.compact ? Qt.AlignHCenter : Qt.AlignLeft)
                    text: "󰏘"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(14)
                    color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.mauve
                }

                Text {
                    visible: !popup.compact
                    Layout.fillWidth: true
                    text: sidebar.brutalUiEnabled ? "UI: Neo-Brutal (All)" : "UI: Standard (All)"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(11.5)
                    font.weight: sidebar.brutalUiEnabled ? Font.Black : Font.DemiBold
                    color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.text
                    elide: Text.ElideRight
                }

                Text {
                    visible: !popup.compact
                    text: sidebar.brutalUiEnabled ? "󰕮" : "󰐕"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(13)
                    color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.subtext0
                }
            }

            MouseArea {
                id: bottomUiMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: sidebar.toggleBrutalUi()
            }
        }

        // ── Sleek Emerald Glass Update Banner ──
        Rectangle {
            visible: Updater.updateAvailable
            Layout.fillWidth: true
            Layout.preferredHeight: popup.compact ? popup.s(38) : popup.s(44)
            radius: popup.s(11)
            color: sidebar.brutalUiEnabled
                ? Qt.alpha(sidebar.brutalTeal, 0.25)
                : (updateMa.containsMouse ? Qt.alpha(ThemeBackend.green, 0.22) : Qt.alpha(ThemeBackend.green, 0.13))
            border.width: sidebar.brutalUiEnabled ? 2 : 1
            border.color: sidebar.brutalUiEnabled
                ? sidebar.brutalInk
                : (updateMa.containsMouse ? Qt.alpha(ThemeBackend.green, 0.55) : Qt.alpha(ThemeBackend.green, 0.32))
            Behavior on color { ColorAnimation { duration: 130 } }
            Behavior on border.color { ColorAnimation { duration: 130 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: popup.compact ? 0 : popup.s(9)
                anchors.rightMargin: popup.compact ? 0 : popup.s(10)
                spacing: popup.s(9)

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter | (popup.compact ? Qt.AlignHCenter : Qt.AlignLeft)
                    Layout.preferredWidth: popup.s(26)
                    Layout.preferredHeight: popup.s(26)
                    radius: popup.s(8)
                    color: sidebar.brutalUiEnabled ? Qt.alpha(sidebar.brutalTeal, 0.36) : Qt.alpha(ThemeBackend.green, 0.22)

                    Text {
                        anchors.centerIn: parent
                        text: "󰚰"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: popup.s(15)
                        color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.green
                    }
                }

                ColumnLayout {
                    visible: !popup.compact
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: I18n.t("guide.update_available", "Update available")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(12)
                        font.bold: true
                        color: sidebar.brutalUiEnabled ? sidebar.brutalInk : ThemeBackend.green
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "Click to view changelog"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(9.5)
                        color: sidebar.brutalUiEnabled ? sidebar.brutalInkSub : Qt.alpha(ThemeBackend.text, 0.7)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Text {
                    visible: !popup.compact
                    text: "󰅂"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(14)
                    color: sidebar.brutalUiEnabled ? sidebar.brutalInk : Qt.alpha(ThemeBackend.green, 0.85)
                }
            }

            MouseArea {
                id: updateMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: popup.gotoTab("about")
            }
        }
    }
}