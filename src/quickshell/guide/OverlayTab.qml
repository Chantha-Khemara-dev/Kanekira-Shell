import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"
import "../reusables/guide"

GuideTab {
    id: overlayTab

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { overlayTab.cfgRev++; }
        function onRawSettingsChanged() { overlayTab.cfgRev++; }
    }

    readonly property bool avoidBar: {
        let _d = cfgRev;
        return Config.getSetting("overlay.avoidBar", true) !== false;
    }
    readonly property string taskbarPosition: {
        let _d = cfgRev;
        return String(Config.getSetting("overlay.taskbarPosition", "top")) === "bottom" ? "bottom" : "top";
    }
    readonly property int barGap: {
        let _d = cfgRev;
        let n = Number(Config.getSetting("overlay.barGap", 12));
        return isFinite(n) ? Math.round(Math.max(0, Math.min(48, n))) : 12;
    }
    readonly property bool darkenScreen: {
        let _d = cfgRev;
        return Config.getSetting("overlay.darkenScreen", true) !== false;
    }
    readonly property int scrimDim: {
        let _d = cfgRev;
        let n = Number(Config.getSetting("overlay.scrimDim", 35));
        return isFinite(n) ? Math.round(Math.max(0, Math.min(80, n))) : 35;
    }
    readonly property int backgroundOpacityPct: {
        let _d = cfgRev;
        let n = Number(Config.getSetting("overlay.backgroundOpacity", 0.92));
        return isFinite(n) ? Math.round(Math.max(30, Math.min(100, n * 100))) : 92;
    }
    readonly property int clickthroughOpacityPct: {
        let _d = cfgRev;
        let n = Number(Config.getSetting("overlay.clickthroughOpacity", 0.80));
        return isFinite(n) ? Math.round(Math.max(20, Math.min(100, n * 100))) : 80;
    }
    readonly property string audioMode: {
        let _d = cfgRev;
        let m = String(Config.getSetting("overlay.recorder.audioMode", "system"));
        return ["none", "system", "microphone", "both"].includes(m) ? m : "system";
    }
    readonly property string clockFace: {
        let _d = cfgRev;
        return Config.getSetting("overlay.clock.face", "digital") === "analog" ? "analog" : "digital";
    }
    readonly property bool clockSeconds: {
        let _d = cfgRev;
        return Config.getSetting("overlay.clock.seconds", false) === true;
    }
    readonly property bool clockDate: {
        let _d = cfgRev;
        return Config.getSetting("overlay.clock.date", true) === true;
    }
    readonly property int focusMin: {
        let _d = cfgRev;
        let n = Number(Config.getSetting("overlay.timer.focusMin", 25));
        return isFinite(n) ? Math.round(Math.max(5, Math.min(90, n))) : 25;
    }
    readonly property int breakMin: {
        let _d = cfgRev;
        let n = Number(Config.getSetting("overlay.timer.breakMin", 5));
        return isFinite(n) ? Math.round(Math.max(1, Math.min(30, n))) : 5;
    }
    readonly property string networkTarget: {
        let _d = cfgRev;
        let t = String(Config.getSetting("overlay.network.target", "cloudflare"));
        return ["cloudflare", "google", "router"].includes(t) ? t : "cloudflare";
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
            color: ThemeBackend.teal
        }
        Text {
            text: title.toUpperCase()
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(10)
            font.bold: true
            font.letterSpacing: 0.9
            color: overlayTab.isBrutal ? overlayTab.brutalInkSub : ThemeBackend.subtext0
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(4)
            height: overlayTab.isBrutal ? Math.max(1.5, Math.round(rootObj.s(1.6))) : 1
            color: overlayTab.isBrutal ? overlayTab.brutalInk : ThemeBackend.subtleBorder(0.06)
        }
    }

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

            SectionHeader { icon: "󰕰"; title: "Taskbar & Navbar Placement"; Layout.topMargin: rootObj.s(4) }

            SettingsBlob {
                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_preview"
                    icon: "󰕰"
                    title: "Overlay Controls"
                    description: "Open the Overlay Taskbar or auto-arrange open widgets without overlapping the Navbar"
                    searchKeywords: "overlay taskbar toggle open arrange preview"

                    RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: rootObj.s(6)

                        ClickButton {
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonIcon: OverlayController.isVisible ? "󰅖" : "󰕰"
                            iconFontSize: rootObj.s(13)
                            buttonText: OverlayController.isVisible ? "Hide Overlay" : "Open Overlay"
                            textFontSize: rootObj.s(11)
                            accentColor: ThemeBackend.surface1
                            textColor: ThemeBackend.text
                            onClicked: OverlayController.toggle()
                        }

                        ClickButton {
                            implicitHeight: rootObj.s(32)
                            horizontalPadding: rootObj.s(12)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonIcon: "󰕮"
                            iconFontSize: rootObj.s(13)
                            buttonText: "Arrange"
                            textFontSize: rootObj.s(11)
                            accentColor: ThemeBackend.teal
                            textColor: ThemeBackend.crust
                            onClicked: OverlayContext.arrange()
                        }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_avoid_bar"
                    icon: "󰖲"
                    title: "Auto-adjust around Navbar"
                    description: "Automatically shift Overlay Taskbar and widgets so they never overlap the Top, Bottom, or Side Navbar"
                    searchKeywords: "overlay navbar bar overlap avoid auto margin top"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: overlayTab.avoidBar
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { Config.setSetting("overlay.avoidBar", c); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_taskbar_position"
                    icon: "󱂬"
                    title: "Taskbar position"
                    description: "Place the Overlay Taskbar at the top or bottom of the screen"
                    searchKeywords: "overlay taskbar position top bottom"

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(170)
                        implicitHeight: rootObj.s(32)
                        options: ["Top", "Bottom"]
                        currentIndex: overlayTab.taskbarPosition === "bottom" ? 1 : 0
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(idx, _val) {
                            Config.setSetting("overlay.taskbarPosition", idx === 1 ? "bottom" : "top");
                        }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_bar_gap"
                    icon: "󰘖"
                    title: "Navbar spacing gap"
                    description: "Distance between the Navbar (or screen edge) and the Overlay Taskbar"
                    searchKeywords: "overlay gap margin spacing navbar offset"

                    Draggable {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(210)
                        implicitHeight: rootObj.s(18)
                        from: 0
                        to: 48
                        stepSize: 1
                        defaultValue: 12
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + " px" }
                        value: overlayTab.barGap
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.teal
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) { Config.setSetting("overlay.barGap", Math.round(v)); }
                        onDragFinished: function(v) { Config.setSetting("overlay.barGap", Math.round(v)); }
                    }
                }
            }

            SectionHeader { icon: "󰏘"; title: "Appearance & Opacity" }

            SettingsBlob {
                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_darken_screen"
                    icon: "󰃟"
                    title: "Darken screen when open"
                    description: "Dim the desktop background behind the Overlay workbench"
                    searchKeywords: "overlay darken scrim dim background"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: overlayTab.darkenScreen
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { Config.setSetting("overlay.darkenScreen", c); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_scrim_dim"
                    icon: "󰃠"
                    title: "Screen dim intensity"
                    description: "Strength of background dimming when Overlay is open"
                    searchKeywords: "overlay scrim dim opacity intensity"

                    Draggable {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(210)
                        implicitHeight: rootObj.s(18)
                        from: 0
                        to: 80
                        stepSize: 1
                        defaultValue: 35
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + "%" }
                        value: overlayTab.scrimDim
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.teal
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) { Config.setSetting("overlay.scrimDim", Math.round(v)); }
                        onDragFinished: function(v) { Config.setSetting("overlay.scrimDim", Math.round(v)); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_bg_opacity"
                    icon: "󰂵"
                    title: "Panel background opacity"
                    description: "Opacity of the Overlay Taskbar and widget cards"
                    searchKeywords: "overlay background opacity transparency"

                    Draggable {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(210)
                        implicitHeight: rootObj.s(18)
                        from: 30
                        to: 100
                        stepSize: 1
                        defaultValue: 92
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + "%" }
                        value: overlayTab.backgroundOpacityPct
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.teal
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) { Config.setSetting("overlay.backgroundOpacity", Math.round(v) / 100.0); }
                        onDragFinished: function(v) { Config.setSetting("overlay.backgroundOpacity", Math.round(v) / 100.0); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_clickthrough_opacity"
                    icon: "󰈈"
                    title: "Pinned click-through opacity"
                    description: "Opacity of pinned widgets when Overlay is closed and click-through is active"
                    searchKeywords: "overlay clickthrough pinned opacity"

                    Draggable {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(210)
                        implicitHeight: rootObj.s(18)
                        from: 20
                        to: 100
                        stepSize: 1
                        defaultValue: 80
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + "%" }
                        value: overlayTab.clickthroughOpacityPct
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.teal
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) { Config.setSetting("overlay.clickthroughOpacity", Math.round(v) / 100.0); }
                        onDragFinished: function(v) { Config.setSetting("overlay.clickthroughOpacity", Math.round(v) / 100.0); }
                    }
                }
            }

            SectionHeader { icon: "󰑋"; title: "Recorder, Clock, Timer & Network" }

            SettingsBlob {
                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_recorder_audio"
                    icon: "󰍬"
                    title: "Screen recorder audio"
                    description: "Audio source captured by the Overlay screen recorder"
                    searchKeywords: "overlay recorder audio mic system"

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(32)
                        options: ["No audio", "System audio", "Microphone", "System + mic"]
                        currentIndex: {
                            let idx = ["none", "system", "microphone", "both"].indexOf(overlayTab.audioMode);
                            return idx >= 0 ? idx : 1;
                        }
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(idx, _val) {
                            let vals = ["none", "system", "microphone", "both"];
                            OverlayContext.setAudioMode(vals[idx] || "system");
                        }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_clock_face"
                    icon: "󰥔"
                    title: "Clock face style"
                    description: "Display the Overlay Clock widget as Digital or Analog"
                    searchKeywords: "overlay clock face digital analog"

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(170)
                        implicitHeight: rootObj.s(32)
                        options: ["Digital", "Analog"]
                        currentIndex: overlayTab.clockFace === "analog" ? 1 : 0
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(idx, _val) {
                            Config.setSetting("overlay.clock.face", idx === 1 ? "analog" : "digital");
                        }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_clock_seconds"
                    icon: "󰔛"
                    title: "Clock show seconds"
                    description: "Show seconds on the Overlay Clock widget"
                    searchKeywords: "overlay clock seconds"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: overlayTab.clockSeconds
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { Config.setSetting("overlay.clock.seconds", c); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_clock_date"
                    icon: "󰃭"
                    title: "Clock show date"
                    description: "Display the date under the Overlay Clock widget"
                    searchKeywords: "overlay clock date"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: overlayTab.clockDate
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) { Config.setSetting("overlay.clock.date", c); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_timer_focus"
                    icon: "󰔟"
                    title: "Timer focus length"
                    description: "Pomodoro focus interval in minutes"
                    searchKeywords: "overlay timer focus pomodoro minutes"

                    Draggable {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(210)
                        implicitHeight: rootObj.s(18)
                        from: 5
                        to: 90
                        stepSize: 1
                        defaultValue: 25
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + " min" }
                        value: overlayTab.focusMin
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.teal
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) { Config.setSetting("overlay.timer.focusMin", Math.round(v)); }
                        onDragFinished: function(v) { Config.setSetting("overlay.timer.focusMin", Math.round(v)); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_timer_break"
                    icon: "󰒲"
                    title: "Timer break length"
                    description: "Pomodoro break interval in minutes"
                    searchKeywords: "overlay timer break pomodoro minutes"

                    Draggable {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(210)
                        implicitHeight: rootObj.s(18)
                        from: 1
                        to: 30
                        stepSize: 1
                        defaultValue: 5
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + " min" }
                        value: overlayTab.breakMin
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.teal
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) { Config.setSetting("overlay.timer.breakMin", Math.round(v)); }
                        onDragFinished: function(v) { Config.setSetting("overlay.timer.breakMin", Math.round(v)); }
                    }
                }

                SettingsRow {
                    rootObj: overlayTab.rootObj
                    settingId: "overlay_network_target"
                    icon: "󰖟"
                    title: "Network latency target"
                    description: "Host used by the Overlay Network widget to measure ping and jitter"
                    searchKeywords: "overlay network target ping cloudflare google router"

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(170)
                        implicitHeight: rootObj.s(32)
                        options: ["Cloudflare", "Google", "Router"]
                        currentIndex: {
                            let idx = ["cloudflare", "google", "router"].indexOf(overlayTab.networkTarget);
                            return idx >= 0 ? idx : 0;
                        }
                        accentColor: ThemeBackend.teal
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(idx, _val) {
                            let vals = ["cloudflare", "google", "router"];
                            Config.setSetting("overlay.network.target", vals[idx] || "cloudflare");
                        }
                    }
                }
            }

            SectionHeader { icon: "󰕰"; title: "Overlay Widgets" }

            SettingsBlob {
                Repeater {
                    model: OverlayContext.availableWidgets
                    delegate: SettingsRow {
                        required property var modelData
                        readonly property string wid: modelData.identifier
                        readonly property bool isOpen: OverlayContext.openIds.includes(wid)
                        readonly property bool isPinned: isOpen && (OverlayContext.widgetStates[wid]?.pinned === true)

                        rootObj: overlayTab.rootObj
                        settingId: "overlay_widget_" + wid
                        icon: "󰕰"
                        title: modelData.title
                        description: isPinned ? "Open and pinned on desktop" : (isOpen ? "Open in Overlay" : "Hidden")
                        searchKeywords: "overlay widget " + modelData.title + " " + wid

                        RowLayout {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            spacing: rootObj.s(10)

                            ClickButton {
                                visible: isOpen
                                implicitHeight: rootObj.s(28)
                                horizontalPadding: rootObj.s(10)
                                cornerRadius: ThemeBackend.borderRadius
                                buttonIcon: isPinned ? "󰐃" : "󰐄"
                                iconFontSize: rootObj.s(12)
                                buttonText: isPinned ? "Pinned" : "Pin"
                                textFontSize: rootObj.s(10)
                                accentColor: isPinned ? ThemeBackend.teal : ThemeBackend.surface0
                                textColor: isPinned ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                                onClicked: OverlayContext.setEntryProp(wid, "pinned", !isPinned)
                            }

                            Toggle {
                                Layout.alignment: Qt.AlignVCenter
                                checked: isOpen
                                accentColor: ThemeBackend.teal
                                baseColor: ThemeBackend.surface1
                                handleColor: ThemeBackend.crust
                                handleOffColor: ThemeBackend.text
                                onToggled: function(c) { OverlayContext.setOpen(wid, c); }
                            }
                        }
                    }
                }
            }
        }
    }
}
