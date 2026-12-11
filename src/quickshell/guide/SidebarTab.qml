import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"
import "../reusables/guide"

GuideTab {
    id: sbTab

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { sbTab.cfgRev++; }
        function onSettingsLoaded() { sbTab.cfgRev++; }
        function onRawSettingsChanged() { sbTab.cfgRev++; }
    }

    readonly property var cfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
    }

    readonly property var spCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("syspanel", {}) : {}) || {};
    }

    readonly property var genCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("general", {}) : {}) || {};
    }

    readonly property var thmCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("theme", {}) : {}) || {};
    }

    // State រួមសម្រាប់ប្ដូរ UI Settings ទាំងអស់ទៅមក (Standard <-> Neo-Brutal)
    readonly property bool brutalUi: Boolean(genCfg.brutalUi || thmCfg.brutalUi)

    function setBrutalUi(enabled) {
        // Effective state is general OR theme (brutalUi below), so write BOTH
        // keys — setting only "general" while theme.brutalUi keeps its old
        // value leaves the OR unchanged and the switch appears stuck.
        let nextVal = Boolean(enabled);
        let gen = Object.assign({}, Config.getSetting("general", {}) || {});
        gen.brutalUi = nextVal;
        Config.setSetting("general", gen);
        let thm = Object.assign({}, Config.getSetting("theme", {}) || {});
        thm.brutalUi = nextVal;
        Config.setSetting("theme", thm);
        sbTab.cfgRev++;
    }

    function toggleBrutalUi() {
        setBrutalUi(!brutalUi);
    }

    // Neo-Brutal tokens
    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    function brutalAccentAt(idx) {
        const list = [brutalYellow, brutalPurple, brutalTeal, brutalCoral];
        return list[Math.abs(idx) % list.length];
    }

    function updateField(key, val) {
        let next = Object.assign({}, Config.getSetting("sidebar", {}) || {});
        next[key] = val;
        Config.setSetting("sidebar", next);
        sbTab.cfgRev++;
    }

    function updateSyspanelField(key, val) {
        let next = Object.assign({}, Config.getSetting("syspanel", {}) || {});
        next[key] = val;
        Config.setSetting("syspanel", next);
        sbTab.cfgRev++;
    }

    function isTabEnabled(tabId) {
        let dis = Array.isArray(cfg.disabledTabs) ? cfg.disabledTabs : [];
        return dis.indexOf(tabId) === -1;
    }

    function setTabEnabled(tabId, enabled) {
        let dis = Array.isArray(cfg.disabledTabs) ? cfg.disabledTabs.slice() : [];
        let idx = dis.indexOf(tabId);
        if (enabled && idx !== -1) dis.splice(idx, 1);
        else if (!enabled && idx === -1) dis.push(tabId);
        updateField("disabledTabs", dis);
    }

    readonly property var animStyles: [
        { id: "slide",      label: "Slide (Classic)" },
        { id: "spring",     label: "Spring / Bounce" },
        { id: "elastic",    label: "Elastic Snap" },
        { id: "scale",      label: "Pop / Scale" },
        { id: "slideScale", label: "Zoom Slide" },
        { id: "glide",      label: "Soft Glide" },
        { id: "fade",       label: "Fade" },
        { id: "drop",       label: "Drop Down" },
        { id: "rise",       label: "Rise Up" },
        { id: "none",       label: "Instant (None)" }
    ]

    readonly property var syspanelAnimStyles: [
        { id: "same",       label: "Same as Left Sidebar" }
    ].concat(animStyles)

    function styleIndex(list, id) {
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id) return i;
        }
        return 0;
    }

    readonly property int panelGapPx: {
        let _d = cfgRev;
        let g = (typeof Config !== "undefined" ? Config.getSetting("general", {}) : {}) || {};
        let n = Number(g.panelGapPx);
        return isNaN(n) ? 10 : Math.round(Math.max(0, Math.min(36, n)));
    }

    function updatePanelGap(val) {
        let next = Object.assign({}, Config.getSetting("general", {}) || {});
        next.panelGapPx = val;
        Config.setSetting("general", next);
        sbTab.cfgRev++;
    }

    component SectionHeader: RowLayout {
        property string icon: ""
        property string title: ""
        Layout.fillWidth: true
        Layout.preferredHeight: rootObj.s(22)
        Layout.topMargin: rootObj.s(10)
        Layout.bottomMargin: rootObj.s(2)
        Layout.leftMargin: rootObj.s(6)
        spacing: rootObj.s(6)

        Text {
            visible: icon !== ""
            text: icon
            font.family: ThemeBackend.iconFont
            font.pixelSize: rootObj.s(13)
            font.weight: sbTab.brutalUi ? Font.Black : Font.Normal
            color: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.mauve
        }
        Text {
            text: title.toUpperCase()
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(10)
            font.weight: sbTab.brutalUi ? Font.Black : Font.Bold
            font.letterSpacing: 0.9
            color: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext0
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(4)
            height: sbTab.brutalUi ? sbTab.brutalBorder : 1
            radius: sbTab.brutalUi ? 1 : 0
            color: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtleBorder(0.06)
        }
    }

    component BrutalBlobCard: Rectangle {
        id: blobCard
        default property alias content: innerCol.data
        property int cardSpacing: rootObj.s(4)
        Layout.fillWidth: true
        implicitHeight: innerCol.implicitHeight + (sbTab.brutalUi ? rootObj.s(12) : 0)
        radius: sbTab.brutalUi ? rootObj.s(10) : ThemeBackend.borderRadius
        color: sbTab.brutalUi ? sbTab.brutalCream : "transparent"
        border.width: sbTab.brutalUi ? sbTab.brutalBorder : 0
        border.color: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

        ColumnLayout {
            id: innerCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: sbTab.brutalUi ? rootObj.s(6) : 0
            anchors.rightMargin: sbTab.brutalUi ? rootObj.s(6) : 0
            anchors.topMargin: sbTab.brutalUi ? rootObj.s(6) : 0
            spacing: blobCard.cardSpacing
        }
    }

    // ── Quick Open & General ──
    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: settingsCol.implicitHeight + rootObj.s(16)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: rootObj.s(8)

            // ── Top UI Switcher (ប្ដូរ UI ទាំងអស់ទៅមក) ──
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: topSwitchRow.implicitHeight + rootObj.s(12)
                radius: sbTab.brutalUi ? rootObj.s(8) : ThemeBackend.borderRadius
                color: sbTab.brutalUi ? sbTab.brutalCreamAlt : "transparent"
                border.width: sbTab.brutalUi ? sbTab.brutalBorder : 0
                border.color: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                RowLayout {
                    id: topSwitchRow
                    anchors.fill: parent
                    anchors.leftMargin: rootObj.s(10)
                    anchors.rightMargin: rootObj.s(10)
                    spacing: rootObj.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: sbTab.brutalUi ? "Settings UI: Neo-Brutal (All Tabs)" : "Settings UI: Standard (All Tabs)"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(11)
                        font.weight: Font.Black
                        color: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext0
                    }

                    ClickButton {
                        implicitHeight: rootObj.s(28)
                        horizontalPadding: rootObj.s(12)
                        cornerRadius: sbTab.brutalUi ? rootObj.s(6) : ThemeBackend.borderRadius
                        buttonIcon: sbTab.brutalUi ? "󰕮" : "󰏘"
                        iconFontSize: rootObj.s(12)
                        buttonText: sbTab.brutalUi ? "Standard UI" : "Neo-Brutal UI"
                        textFontSize: rootObj.s(10.5)
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        onClicked: sbTab.toggleBrutalUi()
                    }
                }
            }

            SectionHeader { icon: "󰕮"; title: "Layout & Preview"; Layout.topMargin: rootObj.s(4) }

            BrutalBlobCard {
                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_preview"
                    icon: "󰕮"
                    title: "Preview Panels"
                    description: "Test the Widgets Sidebar (Super + B) or Control Center live"
                    searchKeywords: "sidebar open toggle preview panel control center"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: rootObj.s(6)

                        ClickButton {
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                            buttonIcon: "󰕮"
                            iconFontSize: rootObj.s(13)
                            buttonText: "Sidebar"
                            textFontSize: rootObj.s(11)
                            accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.surface1
                            textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                            onClicked: SidebarLeftController.toggle()
                        }

                        ClickButton {
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                            buttonIcon: "󰒓"
                            iconFontSize: rootObj.s(13)
                            buttonText: "Control Center"
                            textFontSize: rootObj.s(11)
                            accentColor: SettingsTestController.kind === "system"
                                ? (sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve)
                                : (sbTab.brutalUi ? sbTab.brutalPurple : ThemeBackend.surface1)
                            textColor: SettingsTestController.kind === "system"
                                ? (sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust)
                                : (sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text)
                            onClicked: {
                                if (SettingsTestController.kind === "system") SettingsTestController.close();
                                else SettingsTestController.open("system");
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_position"
                    icon: "󰯌"
                    title: "Sidebar Position"
                    description: "Anchor the Widgets Sidebar to the left or right (Control Center moves opposite)"
                    searchKeywords: "sidebar position left right side"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Switch {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(160)
                        implicitHeight: rootObj.s(32)
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        options: ["Left", "Right"]
                        currentIndex: sbTab.cfg.position === "right" ? 1 : 0
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        activeTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        onValueChanged: function(index, value) {
                            let pos = index === 1 ? "right" : "left";
                            sbTab.updateField("position", pos);
                            let sp = Object.assign({}, Config.getSetting("syspanel", {}) || {});
                            sp.position = pos === "right" ? "left" : "right";
                            Config.setSetting("syspanel", sp);
                        }
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_width"
                    icon: "󰘖"
                    title: "Sidebar Width"
                    description: "Panel width in pixels (360 – 1600 px)"
                    searchKeywords: "sidebar width size pixels"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    NumberSelector {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(126)
                        implicitHeight: rootObj.s(32)
                        from: 360; to: 1600; stepSize: 20; decimals: 0; suffix: "px"
                        value: Number(sbTab.cfg.width) || 440
                        fontFamily: ThemeBackend.fontFamily
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        buttonColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface1
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        buttonTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext1
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        onTriggered: sbTab.updateField("width", Math.round(value))
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_panel_gap"
                    icon: "󰩭"
                    title: "Bar-to-Panel Gap"
                    description: "Spacing between the bar and both floating sidebars"
                    searchKeywords: "sidebar gap margin spacing bar"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    NumberSelector {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(126)
                        implicitHeight: rootObj.s(32)
                        from: 0; to: 36; stepSize: 2; decimals: 0; suffix: "px"
                        value: sbTab.panelGapPx
                        fontFamily: ThemeBackend.fontFamily
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        buttonColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface1
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        buttonTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext1
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        onTriggered: sbTab.updatePanelGap(Math.round(value))
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_close_outside"
                    icon: "󰅖"
                    title: "Close on Outside Click"
                    description: "Automatically close the sidebar when clicking outside"
                    searchKeywords: "sidebar close dismiss outside click"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.closeOnOutside !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("closeOnOutside", val)
                    }
                }
            }

            // ── Sidebar & Control Center Animations ──
            SectionHeader { icon: "󰚗"; title: "Sidebar & Control Center Animations" }

            BrutalBlobCard {
                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_anim_style"
                    icon: "󰚗"
                    title: "Left Sidebar Animation"
                    description: "Open and close motion style for the left sidebar"
                    searchKeywords: "sidebar animation open close slide spring elastic bounce scale fade drop rise glide"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(190)
                        implicitHeight: rootObj.s(32)
                        options: sbTab.animStyles.map(s => s.label)
                        currentIndex: sbTab.styleIndex(sbTab.animStyles, sbTab.cfg.animStyle || "slide")
                        accentColor: sbTab.brutalUi ? sbTab.brutalPurple : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        hoverColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface1
                        dropdownColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        borderColor: sbTab.brutalUi ? sbTab.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        activeTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(index, value) {
                            if (index >= 0 && index < sbTab.animStyles.length) {
                                sbTab.updateField("animStyle", sbTab.animStyles[index].id);
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "syspanel_anim_style"
                    icon: "󰒓"
                    title: "Right Control Center Animation"
                    description: "Open and close motion style for the right system panel"
                    searchKeywords: "syspanel control center right sidebar animation slide spring elastic bounce scale fade"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(190)
                        implicitHeight: rootObj.s(32)
                        options: sbTab.syspanelAnimStyles.map(s => s.label)
                        currentIndex: sbTab.styleIndex(sbTab.syspanelAnimStyles, sbTab.cfg.syspanelAnimStyle || "same")
                        accentColor: sbTab.brutalUi ? sbTab.brutalPurple : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        hoverColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface1
                        dropdownColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        borderColor: sbTab.brutalUi ? sbTab.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        activeTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(index, value) {
                            if (index >= 0 && index < sbTab.syspanelAnimStyles.length) {
                                sbTab.updateField("syspanelAnimStyle", sbTab.syspanelAnimStyles[index].id);
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_anim_duration"
                    icon: "󰥔"
                    title: "Animation Speed (Duration)"
                    description: "Lower = snappier, higher = smoother and slower (80 – 600 ms)"
                    searchKeywords: "sidebar animation speed duration ms fast slow"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    NumberSelector {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(126)
                        implicitHeight: rootObj.s(32)
                        from: 80; to: 600; stepSize: 20; decimals: 0; suffix: "ms"
                        value: {
                            let d = Number(sbTab.cfg.animDuration);
                            return (isNaN(d) || d < 80 || d > 600) ? 240 : d;
                        }
                        fontFamily: ThemeBackend.fontFamily
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        buttonColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface1
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        buttonTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext1
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        onTriggered: sbTab.updateField("animDuration", Math.round(value))
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_anim_stagger"
                    icon: "󰓡"
                    title: "Staggered Card Entrance"
                    description: "Cascade inner cards slightly after the panel opens"
                    searchKeywords: "sidebar animation stagger cascade cards"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.animStagger !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("animStagger", val)
                    }
                }
            }

            // ── Control Center Layout & Editable Sections ──
            SectionHeader { icon: "󰕮"; title: "Control Center (System Panel)" }
            BrutalBlobCard {
                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "syspanel_layout_mode"
                    icon: "󰕮"
                    title: "Control Center Layout"
                    description: "Choose 2-column Bento (Sliders + Song side-by-side) or Stacked rows"
                    searchKeywords: "syspanel control center layout bento stacked columns"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Switch {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(32)
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        options: ["2-Col Bento", "Stacked"]
                        currentIndex: sbTab.spCfg.layoutMode === "stacked" ? 1 : 0
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        activeTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        onValueChanged: function(index, value) {
                            sbTab.updateSyspanelField("layoutMode", index === 1 ? "stacked" : "bento");
                        }
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "syspanel_bento_flip"
                    icon: "󰓡"
                    title: "Flip Left & Right Columns"
                    description: "Swap Sliders/Buttons column with Media/Song column"
                    searchKeywords: "syspanel flip swap columns left right media song"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: Boolean(sbTab.spCfg.bentoFlipped)
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateSyspanelField("bentoFlipped", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "syspanel_always_media"
                    icon: "󰎈"
                    title: "Always Show Song Card"
                    description: "Keep the Song card visible in 2-column mode even when nothing is playing"
                    searchKeywords: "syspanel song media always show card"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.spCfg.alwaysShowMedia !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateSyspanelField("alwaysShowMedia", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "syspanel_left_split"
                    icon: "󰝖"
                    title: "Left Grid Button Count"
                    description: "How many Quick Action buttons stay in the Left box (rest go under Song)"
                    searchKeywords: "syspanel quick toggles buttons count split"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    NumberSelector {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(110)
                        implicitHeight: rootObj.s(32)
                        from: 4; to: 16; stepSize: 2; decimals: 0; suffix: ""
                        value: Number(sbTab.spCfg.leftButtonCount) || 8
                        fontFamily: ThemeBackend.fontFamily
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        buttonColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface1
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        buttonTextColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext1
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        onTriggered: sbTab.updateSyspanelField("leftButtonCount", Math.round(value))
                    }
                }
            }

            // ── Widgets Tab Sections ──
            SectionHeader { icon: "󰖐"; title: "Widgets Panel Sections" }
            BrutalBlobCard {
                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_w_clock"
                    icon: "󰖐"
                    title: "Clock & Weather Header"
                    description: "Show large clock, date, volume, and live weather"
                    searchKeywords: "sidebar widgets clock weather"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.showClockWeather !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("showClockWeather", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_w_week"
                    icon: "󰃭"
                    title: "Week Calendar Strip"
                    description: "Show 7-day calendar strip under weather"
                    searchKeywords: "sidebar widgets calendar week"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.showWeekStrip !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("showWeekStrip", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_w_crypto"
                    icon: "󰠓"
                    title: "Crypto Tracker"
                    description: "Show live BTC/ETH prices and 24h sparklines"
                    searchKeywords: "sidebar widgets crypto btc eth"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.showCrypto !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("showCrypto", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_w_worldclock"
                    icon: "󰥔"
                    title: "World Clock"
                    description: "Show Phnom Penh, London, New York, and Tokyo clocks"
                    searchKeywords: "sidebar widgets world clock timezone"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.showWorldClock !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("showWorldClock", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_w_wallpapers"
                    icon: "󰸉"
                    title: "Quick Wallpapers Strip"
                    description: "Show quick-switch thumbnails from your wallpaper folder"
                    searchKeywords: "sidebar widgets wallpapers"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.showWallpapers !== false
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("showWallpapers", val)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_w_note"
                    icon: "󰎞"
                    title: "Quick Scratchpad Note"
                    description: "Show a quick note box at the bottom of Widgets"
                    searchKeywords: "sidebar widgets note scratchpad"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sbTab.cfg.showQuickNote === true
                        accentColor: sbTab.brutalUi ? sbTab.brutalTeal : ThemeBackend.mauve
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                        handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        onToggled: val => sbTab.updateField("showQuickNote", val)
                    }
                }
            }

            // ── Enabled Tabs ──
            SectionHeader { icon: "󰓩"; title: "Visible Sidebar Tabs" }
            BrutalBlobCard {
                Repeater {
                    model: [
                        { id: "ai",         icon: "󰧑", title: "AI Chat Tab",     desc: "Chat with Ollama, Gemini, or OpenAI" },
                        { id: "translator", icon: "󰗊", title: "Translator Tab",  desc: "Translate between Khmer, English, Japanese, and more" },
                        { id: "anime",      icon: "󰃀", title: "Anime Tab",       desc: "Airing schedule and anime search" },
                        { id: "wallhaven",  icon: "󰸉", title: "Wallhaven Tab",   desc: "Browse and apply Wallhaven wallpapers" },
                        { id: "news",       icon: "󰎕", title: "News Tab",        desc: "Live front-page tech news" },
                        { id: "media",      icon: "󰎆", title: "Music Tab",       desc: "MPRIS player controls and YouTube Music search" },
                        { id: "tools",      icon: "󰖷", title: "Tools Tab",       desc: "Calculator, Game Mode, Night Light, Color Picker" },
                        { id: "software",   icon: "󰏖", title: "Software Tab",    desc: "Search and install Arch packages" },
                        { id: "todo",       icon: "󰄲", title: "Notes / Todo Tab",desc: "Persistent task checklist" }
                    ]
                    delegate: SettingsRow {
                        required property var modelData
                        required property int index
                        rootObj: sbTab.rootObj
                        settingId: "sidebar_tab_" + modelData.id
                        icon: modelData.icon
                        title: modelData.title
                        description: modelData.desc
                        searchKeywords: "sidebar tab " + modelData.id + " " + modelData.title
                        baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                        hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                        borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                        borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                        Toggle {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            checked: sbTab.isTabEnabled(modelData.id)
                            accentColor: sbTab.brutalUi ? sbTab.brutalAccentAt(index) : ThemeBackend.mauve
                            baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface1
                            handleColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                            handleOffColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                            onToggled: val => sbTab.setTabEnabled(modelData.id, val)
                        }
                    }
                }
            }

            // ── AI Chat Configuration ──
            SectionHeader { icon: "󰧑"; title: "AI Assistant Configuration" }
            BrutalBlobCard {
                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_ai_provider"
                    icon: "󰧑"
                    title: "AI Provider"
                    description: "Choose Ollama (local), Gemini, or OpenAI-compatible"
                    searchKeywords: "sidebar ai provider ollama gemini openai"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: rootObj.s(5)
                        Repeater {
                            model: ["ollama", "gemini", "openai"]
                            delegate: ClickButton {
                                required property string modelData
                                required property int index
                                readonly property bool act: (sbTab.cfg.aiProvider || "ollama") === modelData
                                implicitHeight: rootObj.s(28)
                                horizontalPadding: rootObj.s(10)
                                cornerRadius: sbTab.brutalUi ? rootObj.s(6) : ThemeBackend.borderRadius
                                buttonText: modelData.toUpperCase()
                                textFontSize: rootObj.s(10)
                                accentColor: act
                                    ? (sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve)
                                    : (sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0)
                                textColor: act
                                    ? (sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust)
                                    : (sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text)
                                onClicked: sbTab.updateField("aiProvider", modelData)
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_ai_model"
                    icon: "󰘚"
                    title: "AI Model Name"
                    description: "e.g. llama3.2, gemini-2.0-flash, gpt-4o-mini"
                    searchKeywords: "sidebar ai model"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.preferredWidth: rootObj.s(180)
                        Layout.preferredHeight: rootObj.s(32)
                        text: sbTab.cfg.aiModel || ""
                        placeholderText: "llama3.2"
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        accentColor: sbTab.brutalUi ? sbTab.brutalPurple : ThemeBackend.mauve
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        subTextColor: sbTab.brutalUi ? sbTab.brutalInkSub : ThemeBackend.subtext0
                        borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        horizontalPadding: rootObj.s(10)
                        fontPixelSize: rootObj.s(12)
                        onTextEdited: txt => sbTab.updateField("aiModel", txt)
                    }
                }

                SettingsRow {
                    rootObj: sbTab.rootObj
                    settingId: "sidebar_ai_key"
                    icon: "󰌋"
                    title: "AI API Key"
                    description: "Required for Gemini or OpenAI (leave blank for Ollama)"
                    searchKeywords: "sidebar ai api key token"
                    baseColor: sbTab.brutalUi ? sbTab.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: sbTab.brutalUi ? "#ffffff" : ThemeBackend.surface1
                    borderWidth: sbTab.brutalUi ? sbTab.brutalBorder : 0
                    borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.preferredWidth: rootObj.s(180)
                        Layout.preferredHeight: rootObj.s(32)
                        text: sbTab.cfg.aiApiKey || ""
                        placeholderText: "API Key..."
                        baseColor: sbTab.brutalUi ? sbTab.brutalCream : ThemeBackend.surface0
                        accentColor: sbTab.brutalUi ? sbTab.brutalPurple : ThemeBackend.mauve
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.text
                        subTextColor: sbTab.brutalUi ? sbTab.brutalInkSub : ThemeBackend.subtext0
                        borderColor: sbTab.brutalUi ? sbTab.brutalInk : "transparent"
                        cornerRadius: sbTab.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                        horizontalPadding: rootObj.s(10)
                        fontPixelSize: rootObj.s(12)
                        onTextEdited: txt => sbTab.updateField("aiApiKey", txt)
                    }
                }
            }

            // ── Bottom UI Switcher (ប្ដូរ UI ទាំងអស់ទៅមកពីខាងក្រោម) ──
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: rootObj.s(4)
                implicitHeight: bottomSwitchRow.implicitHeight + rootObj.s(12)
                radius: sbTab.brutalUi ? rootObj.s(8) : ThemeBackend.borderRadius
                color: sbTab.brutalUi ? sbTab.brutalCreamAlt : "transparent"
                border.width: sbTab.brutalUi ? sbTab.brutalBorder : 0
                border.color: sbTab.brutalUi ? sbTab.brutalInk : "transparent"

                RowLayout {
                    id: bottomSwitchRow
                    anchors.fill: parent
                    anchors.leftMargin: rootObj.s(10)
                    anchors.rightMargin: rootObj.s(10)
                    spacing: rootObj.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: sbTab.brutalUi ? "Active Mode: Neo-Brutal (Click to revert)" : "Active Mode: Standard (Click for Neo-Brutal)"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rootObj.s(11)
                        font.weight: Font.Black
                        color: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.subtext0
                    }

                    ClickButton {
                        implicitHeight: rootObj.s(30)
                        horizontalPadding: rootObj.s(14)
                        cornerRadius: sbTab.brutalUi ? rootObj.s(6) : ThemeBackend.borderRadius
                        buttonIcon: sbTab.brutalUi ? "󰕮" : "󰏘"
                        iconFontSize: rootObj.s(12.5)
                        buttonText: sbTab.brutalUi ? "Back to Standard UI" : "Switch All to Neo-Brutal"
                        textFontSize: rootObj.s(11)
                        accentColor: sbTab.brutalUi ? sbTab.brutalYellow : ThemeBackend.mauve
                        textColor: sbTab.brutalUi ? sbTab.brutalInk : ThemeBackend.crust
                        onClicked: sbTab.toggleBrutalUi()
                    }
                }
            }
        }
    }
}