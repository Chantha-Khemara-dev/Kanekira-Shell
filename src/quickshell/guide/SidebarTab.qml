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

    function updateField(key, val) {
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next[key] = val;
        Config.setSetting("sidebar", next);
    }

    function updateSyspanelField(key, val) {
        let next = Object.assign({}, Config.getSetting("syspanel", {}) || {});
        next[key] = val;
        Config.setSetting("syspanel", next);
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
        let next = Object.assign({}, Config.getSetting("general", {}));
        next.panelGapPx = val;
        Config.setSetting("general", next);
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
            color: ThemeBackend.mauve
        }
        Text {
            text: title.toUpperCase()
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(10)
            font.bold: true
            font.letterSpacing: 0.9
            color: ThemeBackend.subtext0
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(4)
            height: 1
            color: ThemeBackend.subtleBorder(0.06)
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

    SectionHeader { icon: "󰕮"; title: "Layout & Preview"; Layout.topMargin: rootObj.s(6) }

    SettingsBlob {
        SettingsRow {
            rootObj: sbTab.rootObj
            settingId: "sidebar_preview"
            icon: "󰕮"
            title: "Preview Panels"
            description: "Test the Widgets Sidebar (Super + B) or Control Center live"
            searchKeywords: "sidebar open toggle preview panel control center"

            RowLayout {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: rootObj.s(6)

                ClickButton {
                    implicitHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(12)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonIcon: "󰕮"
                    iconFontSize: rootObj.s(13)
                    buttonText: "Sidebar"
                    textFontSize: rootObj.s(11)
                    accentColor: ThemeBackend.surface1
                    textColor: ThemeBackend.text
                    onClicked: SidebarLeftController.toggle()
                }

                ClickButton {
                    implicitHeight: rootObj.s(32)
                    horizontalPadding: rootObj.s(12)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonIcon: "󰒓"
                    iconFontSize: rootObj.s(13)
                    buttonText: "Control Center"
                    textFontSize: rootObj.s(11)
                    accentColor: SettingsTestController.kind === "system" ? ThemeBackend.mauve : ThemeBackend.surface1
                    textColor: SettingsTestController.kind === "system" ? ThemeBackend.crust : ThemeBackend.text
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

            Switch {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(160)
                implicitHeight: rootObj.s(32)
                cornerRadius: ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                options: ["Left", "Right"]
                currentIndex: sbTab.cfg.position === "right" ? 1 : 0
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                onValueChanged: function(index, value) {
                    let pos = index === 1 ? "right" : "left";
                    sbTab.updateField("position", pos);
                    let sp = Object.assign({}, Config.getSetting("syspanel", {}));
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

            NumberSelector {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(126)
                implicitHeight: rootObj.s(32)
                from: 360; to: 1600; stepSize: 20; decimals: 0; suffix: "px"
                value: Number(sbTab.cfg.width) || 440
                fontFamily: ThemeBackend.fontFamily
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                buttonColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                buttonTextColor: ThemeBackend.subtext1
                cornerRadius: ThemeBackend.borderRadius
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

            NumberSelector {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(126)
                implicitHeight: rootObj.s(32)
                from: 0; to: 36; stepSize: 2; decimals: 0; suffix: "px"
                value: sbTab.panelGapPx
                fontFamily: ThemeBackend.fontFamily
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                buttonColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                buttonTextColor: ThemeBackend.subtext1
                cornerRadius: ThemeBackend.borderRadius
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.closeOnOutside !== false
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: val => sbTab.updateField("closeOnOutside", val)
            }
        }
    }

    // ── Sidebar & Control Center Animations ──
    SectionHeader { icon: "󰚗"; title: "Sidebar & Control Center Animations" }

    SettingsBlob {
        SettingsRow {
            rootObj: sbTab.rootObj
            settingId: "sidebar_anim_style"
            icon: "󰚗"
            title: "Left Sidebar Animation"
            description: "Open and close motion style for the left sidebar"
            searchKeywords: "sidebar animation open close slide spring elastic bounce scale fade drop rise glide"

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(190)
                implicitHeight: rootObj.s(32)
                options: sbTab.animStyles.map(s => s.label)
                currentIndex: sbTab.styleIndex(sbTab.animStyles, sbTab.cfg.animStyle || "slide")
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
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

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(190)
                implicitHeight: rootObj.s(32)
                options: sbTab.syspanelAnimStyles.map(s => s.label)
                currentIndex: sbTab.styleIndex(sbTab.syspanelAnimStyles, sbTab.cfg.syspanelAnimStyle || "same")
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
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
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                buttonColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                buttonTextColor: ThemeBackend.subtext1
                cornerRadius: ThemeBackend.borderRadius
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.animStagger !== false
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: val => sbTab.updateField("animStagger", val)
            }
        }
    }

    // ── Control Center Layout & Editable Sections ──
    SectionHeader { icon: "󰕮"; title: "Control Center (System Panel)" }
    SettingsBlob {
        SettingsRow {
            rootObj: sbTab.rootObj
            settingId: "syspanel_layout_mode"
            icon: "󰕮"
            title: "Control Center Layout"
            description: "Choose 2-column Bento (Sliders + Song side-by-side) or Stacked rows"
            searchKeywords: "syspanel control center layout bento stacked columns"

            Switch {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(180)
                implicitHeight: rootObj.s(32)
                cornerRadius: ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                options: ["2-Col Bento", "Stacked"]
                currentIndex: sbTab.spCfg.layoutMode === "stacked" ? 1 : 0
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: Boolean(sbTab.spCfg.bentoFlipped)
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.spCfg.alwaysShowMedia !== false
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            NumberSelector {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(110)
                implicitHeight: rootObj.s(32)
                from: 4; to: 16; stepSize: 2; decimals: 0; suffix: ""
                value: Number(sbTab.spCfg.leftButtonCount) || 8
                fontFamily: ThemeBackend.fontFamily
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                buttonColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                buttonTextColor: ThemeBackend.subtext1
                cornerRadius: ThemeBackend.borderRadius
                onTriggered: sbTab.updateSyspanelField("leftButtonCount", Math.round(value))
            }
        }
    }

    // ── Widgets Tab Sections ──
    SectionHeader { icon: "󰖐"; title: "Widgets Panel Sections" }
    SettingsBlob {
        SettingsRow {
            rootObj: sbTab.rootObj
            settingId: "sidebar_w_clock"
            icon: "󰖐"
            title: "Clock & Weather Header"
            description: "Show large clock, date, volume, and live weather"
            searchKeywords: "sidebar widgets clock weather"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.showClockWeather !== false
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.showWeekStrip !== false
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.showCrypto !== false
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.showWorldClock !== false
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.showWallpapers !== false
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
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

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: sbTab.cfg.showQuickNote === true
                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
                onToggled: val => sbTab.updateField("showQuickNote", val)
            }
        }
    }

    // ── Enabled Tabs ──
    SectionHeader { icon: "󰓩"; title: "Visible Sidebar Tabs" }
    SettingsBlob {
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
                rootObj: sbTab.rootObj
                settingId: "sidebar_tab_" + modelData.id
                icon: modelData.icon
                title: modelData.title
                description: modelData.desc
                searchKeywords: "sidebar tab " + modelData.id + " " + modelData.title

                Toggle {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    checked: sbTab.isTabEnabled(modelData.id)
                    accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
                    onToggled: val => sbTab.setTabEnabled(modelData.id, val)
                }
            }
        }
    }

    // ── AI Chat Configuration ──
    SectionHeader { icon: "󰧑"; title: "AI Assistant Configuration" }
    SettingsBlob {
        SettingsRow {
            rootObj: sbTab.rootObj
            settingId: "sidebar_ai_provider"
            icon: "󰧑"
            title: "AI Provider"
            description: "Choose Ollama (local), Gemini, or OpenAI-compatible"
            searchKeywords: "sidebar ai provider ollama gemini openai"

            RowLayout {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: rootObj.s(5)
                Repeater {
                    model: ["ollama", "gemini", "openai"]
                    delegate: ClickButton {
                        required property string modelData
                        readonly property bool act: (sbTab.cfg.aiProvider || "ollama") === modelData
                        implicitHeight: rootObj.s(28)
                        horizontalPadding: rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: modelData.toUpperCase()
                        textFontSize: rootObj.s(10)
                        accentColor: act ? ThemeBackend.mauve : ThemeBackend.surface0
                        textColor: act ? ThemeBackend.crust : ThemeBackend.text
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

            Input {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                Layout.preferredWidth: rootObj.s(180)
                Layout.preferredHeight: rootObj.s(32)
                text: sbTab.cfg.aiModel || ""
                placeholderText: "llama3.2"
                baseColor: ThemeBackend.surface0
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: "transparent"
                cornerRadius: ThemeBackend.borderRadius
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

            Input {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                Layout.preferredWidth: rootObj.s(180)
                Layout.preferredHeight: rootObj.s(32)
                text: sbTab.cfg.aiApiKey || ""
                placeholderText: "API Key..."
                baseColor: ThemeBackend.surface0
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: "transparent"
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: rootObj.s(10)
                fontPixelSize: rootObj.s(12)
                onTextEdited: txt => sbTab.updateField("aiApiKey", txt)
            }
        }
    }
        }
    }
}
