import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/guide"

GuideTab {
    id: hyprTab

    property bool animEnabled: true
    property int gapsIn: 4
    property int gapsOut: 6
    property int borderSize: 0
    property int rounding: 12
    property bool blurEnabled: true
    property int blurSize: 8
    property int blurPasses: 2
    property bool shadowEnabled: false
    property real activeOpacity: 1.0
    property real inactiveOpacity: 0.92
    property bool dimInactive: false
    property bool naturalScroll: true
    property bool followMouse: true
    property string accelProfile: "flat"

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { hyprTab.cfgRev++; }
        function onRawSettingsChanged() { hyprTab.cfgRev++; }
    }

    readonly property var animCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("hyprlandAnim", {}) : {}) || {};
    }

    property string winOpenStyle: animCfg.winOpenStyle || "popin 80%"
    property string winCloseStyle: animCfg.winCloseStyle || "popin 80%"
    property string winMoveStyle: animCfg.winMoveStyle || "slide"
    property string wsStyle: animCfg.wsStyle || "slide"
    property string curveId: animCfg.curveId || "fluent"
    property int animSpeed: {
        let s = Number(animCfg.speed);
        return (isNaN(s) || s < 1 || s > 12) ? 5 : Math.round(s);
    }

    readonly property var windowAnimStyles: [
        { id: "popin 80%",    label: "Pop In (80%)" },
        { id: "popin 60%",    label: "Deep Pop (60%)" },
        { id: "popin 90%",    label: "Subtle Pop (90%)" },
        { id: "slide",        label: "Slide" },
        { id: "slide top",    label: "Slide from Top" },
        { id: "slide bottom", label: "Slide from Bottom" },
        { id: "slide left",   label: "Slide from Left" },
        { id: "slide right",  label: "Slide from Right" },
        { id: "gnomed",       label: "GNOME Scale" }
    ]

    readonly property var moveAnimStyles: [
        { id: "slide",     label: "Slide" },
        { id: "popin 80%", label: "Pop" },
        { id: "default",   label: "Default" }
    ]

    readonly property var workspaceAnimStyles: [
        { id: "slide",             label: "Slide Horizontal" },
        { id: "slidevert",         label: "Slide Vertical" },
        { id: "fade",              label: "Fade" },
        { id: "slidefade 20%",     label: "Slide + Fade" },
        { id: "slidefadevert 20%", label: "Vertical Slide + Fade" }
    ]

    readonly property var bezierCurves: [
        { id: "fluent",   label: "Fluent (Soft Bounce)", p1x: 0.05, p1y: 0.9,  p2x: 0.1,  p2y: 1.05 },
        { id: "bouncy",   label: "Bouncy / Spring",      p1x: 0.18, p1y: 1.22, p2x: 0.22, p2y: 1.0  },
        { id: "snappy",   label: "Snappy / Fast",        p1x: 0.15, p1y: 0.0,  p2x: 0.1,  p2y: 1.0  },
        { id: "quint",    label: "Silky OutQuint",       p1x: 0.23, p1y: 1.0,  p2x: 0.32, p2y: 1.0  },
        { id: "expo",     label: "Butter OutExpo",       p1x: 0.16, p1y: 1.0,  p2x: 0.3,  p2y: 1.0  },
        { id: "linear",   label: "Linear",               p1x: 0.0,  p1y: 0.0,  p2x: 1.0,  p2y: 1.0  }
    ]

    function optIndex(list, id) {
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id) return i;
        }
        return 0;
    }

    readonly property bool isNiri: (typeof Compositor !== "undefined" && Compositor.name === "niri") || Boolean(Quickshell.env("NIRI_SOCKET"))
    readonly property string compositorName: isNiri ? "Niri" : "Hyprland"
    readonly property string niriHelper: Caching.serpantinumDir + "/scripts/niri_settings.py"

    function applyNiriPatch(patchObj) {
        Quickshell.execDetached(["python3", hyprTab.niriHelper, "set", JSON.stringify(patchObj)]);
    }

    function applySetting(key, val, hyprLua) {
        if (hyprTab.isNiri) {
            let patch = {};
            patch[key] = val;
            hyprTab.applyNiriPatch(patch);
        } else {
            hyprTab.runEval(hyprLua);
        }
    }

    function saveAndApplyAnimations() {
        if (typeof Config !== "undefined") {
            Config.setSetting("hyprlandAnim", {
                winOpenStyle: hyprTab.winOpenStyle,
                winCloseStyle: hyprTab.winCloseStyle,
                winMoveStyle: hyprTab.winMoveStyle,
                wsStyle: hyprTab.wsStyle,
                curveId: hyprTab.curveId,
                speed: hyprTab.animSpeed
            });
        }
        if (hyprTab.isNiri) {
            hyprTab.applyNiriPatch({
                animEnabled: hyprTab.animEnabled,
                winOpenStyle: hyprTab.winOpenStyle,
                winCloseStyle: hyprTab.winCloseStyle,
                winMoveStyle: hyprTab.winMoveStyle,
                wsStyle: hyprTab.wsStyle,
                curveId: hyprTab.curveId,
                animSpeed: hyprTab.animSpeed
            });
            return;
        }
        let c = bezierCurves[optIndex(bezierCurves, hyprTab.curveId)];
        let sp = hyprTab.animSpeed;
        let lua =
            'hl.curve("serpAnim", { type = "bezier", points = { {' + c.p1x + ', ' + c.p1y + '}, {' + c.p2x + ', ' + c.p2y + '} } }); ' +
            'hl.animation({ leaf = "windows", enabled = true, speed = ' + sp + ', bezier = "serpAnim", style = "' + hyprTab.winOpenStyle + '" }); ' +
            'hl.animation({ leaf = "windowsIn", enabled = true, speed = ' + sp + ', bezier = "serpAnim", style = "' + hyprTab.winOpenStyle + '" }); ' +
            'hl.animation({ leaf = "windowsOut", enabled = true, speed = ' + sp + ', bezier = "serpAnim", style = "' + hyprTab.winCloseStyle + '" }); ' +
            'hl.animation({ leaf = "windowsMove", enabled = true, speed = ' + sp + ', bezier = "serpAnim", style = "' + hyprTab.winMoveStyle + '" }); ' +
            'hl.animation({ leaf = "workspaces", enabled = true, speed = ' + sp + ', bezier = "serpAnim", style = "' + hyprTab.wsStyle + '" }); ' +
            'hl.animation({ leaf = "fade", enabled = true, speed = ' + sp + ', bezier = "serpAnim" })';
        hyprTab.runEval(lua);
    }

    property string activePresetId: ""

    function applyAnimPreset(presetId) {
        activePresetId = presetId;
        if (presetId === "smooth") {
            winOpenStyle = "popin 80%"; winCloseStyle = "popin 80%"; winMoveStyle = "slide"; wsStyle = "slide"; curveId = "fluent"; animSpeed = 5;
        } else if (presetId === "bouncy") {
            winOpenStyle = "popin 60%"; winCloseStyle = "popin 60%"; winMoveStyle = "popin 80%"; wsStyle = "slide"; curveId = "bouncy"; animSpeed = 6;
        } else if (presetId === "snappy") {
            winOpenStyle = "popin 90%"; winCloseStyle = "popin 90%"; winMoveStyle = "default"; wsStyle = "slidefade 20%"; curveId = "snappy"; animSpeed = 3;
        } else if (presetId === "macos") {
            winOpenStyle = "popin 90%"; winCloseStyle = "popin 90%"; winMoveStyle = "slide"; wsStyle = "slidefade 20%"; curveId = "quint"; animSpeed = 6;
        } else if (presetId === "slide") {
            winOpenStyle = "slide bottom"; winCloseStyle = "slide bottom"; winMoveStyle = "slide"; wsStyle = "slidevert"; curveId = "expo"; animSpeed = 5;
        }
        animEnabled = true;
        if (!hyprTab.isNiri) {
            runEval("hl.config({ animations = { enabled = true } })");
        }
        saveAndApplyAnimations();
    }

    function runEval(luaCode) {
        if (hyprTab.isNiri) return;
        Quickshell.execDetached(["hyprctl", "eval", luaCode]);
    }

    function readOption(opt, cb) {
        let p = Qt.createQmlObject('import Quickshell.Io; Process { running: true; stdout: StdioCollector {} }', hyprTab);
        p.command = ["hyprctl", "getoption", opt, "-j"];
        p.stdout.onStreamFinished.connect(function() {
            try {
                let obj = JSON.parse(p.stdout.text);
                cb(obj);
            } catch (e) {}
            p.destroy();
        });
    }

    function syncFromNiri() {
        let p = Qt.createQmlObject('import Quickshell.Io; Process { running: true; stdout: StdioCollector {} }', hyprTab);
        p.command = ["python3", hyprTab.niriHelper, "get"];
        p.stdout.onStreamFinished.connect(function() {
            try {
                let o = JSON.parse(p.stdout.text);
                if (o.animEnabled !== undefined) hyprTab.animEnabled = Boolean(o.animEnabled);
                if (o.winOpenStyle) hyprTab.winOpenStyle = o.winOpenStyle;
                if (o.winCloseStyle) hyprTab.winCloseStyle = o.winCloseStyle;
                if (o.winMoveStyle) hyprTab.winMoveStyle = o.winMoveStyle;
                if (o.wsStyle) hyprTab.wsStyle = o.wsStyle;
                if (o.curveId) hyprTab.curveId = o.curveId;
                if (o.animSpeed !== undefined) hyprTab.animSpeed = Math.round(Number(o.animSpeed));
                if (o.gapsIn !== undefined) hyprTab.gapsIn = Math.round(Number(o.gapsIn));
                if (o.gapsOut !== undefined) hyprTab.gapsOut = Math.round(Number(o.gapsOut));
                if (o.borderSize !== undefined) hyprTab.borderSize = Math.round(Number(o.borderSize));
                if (o.rounding !== undefined) hyprTab.rounding = Math.round(Number(o.rounding));
                if (o.blurEnabled !== undefined) hyprTab.blurEnabled = Boolean(o.blurEnabled);
                if (o.blurSize !== undefined) hyprTab.blurSize = Math.round(Number(o.blurSize));
                if (o.blurPasses !== undefined) hyprTab.blurPasses = Math.round(Number(o.blurPasses));
                if (o.shadowEnabled !== undefined) hyprTab.shadowEnabled = Boolean(o.shadowEnabled);
                if (o.activeOpacity !== undefined) hyprTab.activeOpacity = Math.round(Number(o.activeOpacity) * 100) / 100;
                if (o.inactiveOpacity !== undefined) hyprTab.inactiveOpacity = Math.round(Number(o.inactiveOpacity) * 100) / 100;
                if (o.dimInactive !== undefined) hyprTab.dimInactive = Boolean(o.dimInactive);
                if (o.naturalScroll !== undefined) hyprTab.naturalScroll = Boolean(o.naturalScroll);
                if (o.followMouse !== undefined) hyprTab.followMouse = Boolean(o.followMouse);
                if (o.accelProfile) hyprTab.accelProfile = o.accelProfile === "adaptive" ? "adaptive" : "flat";
            } catch (e) {}
            p.destroy();
        });
    }

    function syncFromHyprland() {
        readOption("animations:enabled", o => { hyprTab.animEnabled = (o.bool !== undefined) ? o.bool : (o.int !== 0); });
        readOption("general:gaps_in", o => { if (o.custom) { let n = parseInt(o.custom); if (!isNaN(n)) hyprTab.gapsIn = n; } else if (o.int !== undefined) hyprTab.gapsIn = o.int; });
        readOption("general:gaps_out", o => { if (o.custom) { let n = parseInt(o.custom); if (!isNaN(n)) hyprTab.gapsOut = n; } else if (o.int !== undefined) hyprTab.gapsOut = o.int; });
        readOption("general:border_size", o => { if (o.int !== undefined) hyprTab.borderSize = o.int; });
        readOption("decoration:rounding", o => { if (o.int !== undefined) hyprTab.rounding = o.int; });
        readOption("decoration:blur:enabled", o => { hyprTab.blurEnabled = (o.bool !== undefined) ? o.bool : (o.int !== 0); });
        readOption("decoration:blur:size", o => { if (o.int !== undefined) hyprTab.blurSize = o.int; });
        readOption("decoration:blur:passes", o => { if (o.int !== undefined) hyprTab.blurPasses = o.int; });
        readOption("decoration:shadow:enabled", o => { hyprTab.shadowEnabled = (o.bool !== undefined) ? o.bool : (o.int !== 0); });
        readOption("decoration:active_opacity", o => { if (o.float !== undefined) hyprTab.activeOpacity = Math.round(o.float * 100) / 100; });
        readOption("decoration:inactive_opacity", o => { if (o.float !== undefined) hyprTab.inactiveOpacity = Math.round(o.float * 100) / 100; });
        readOption("decoration:dim_inactive", o => { hyprTab.dimInactive = (o.bool !== undefined) ? o.bool : (o.int !== 0); });
        readOption("input:touchpad:natural_scroll", o => { hyprTab.naturalScroll = (o.bool !== undefined) ? o.bool : (o.int !== 0); });
        readOption("input:follow_mouse", o => { if (o.int !== undefined) hyprTab.followMouse = o.int > 0; });
        readOption("input:accel_profile", o => { if (o.str) hyprTab.accelProfile = o.str === "adaptive" ? "adaptive" : "flat"; });
    }

    function syncFromCompositor() {
        if (hyprTab.isNiri) syncFromNiri();
        else syncFromHyprland();
    }

    Component.onCompleted: syncFromCompositor()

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
            color: hyprTab.isBrutal ? hyprTab.brutalInkSub : ThemeBackend.subtext0
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(4)
            height: hyprTab.isBrutal ? Math.max(1.5, Math.round(rootObj.s(1.6))) : 1
            color: hyprTab.isBrutal ? hyprTab.brutalInk : ThemeBackend.subtleBorder(0.06)
        }
    }

    // ── Quick Reload Defaults ──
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

    SectionHeader { icon: "󰑐"; title: hyprTab.compositorName + " Session"; Layout.topMargin: rootObj.s(6) }

    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_reload"
            icon: "󰑐"
            title: "Reload " + hyprTab.compositorName + " Config"
            description: hyprTab.isNiri ? "Reset live overrides & reload ~/.config/niri/" : "Restore all settings from ~/.config/hypr/"
            searchKeywords: "hyprland niri compositor reload reset defaults"

            ClickButton {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitHeight: rootObj.s(32)
                horizontalPadding: rootObj.s(14)
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰑐"
                iconFontSize: rootObj.s(13)
                buttonText: "Reload"
                textFontSize: rootObj.s(11)
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
                onClicked: {
                    if (hyprTab.isNiri) {
                        Quickshell.execDetached(["python3", hyprTab.niriHelper, "reset"]);
                    } else {
                        Quickshell.execDetached(["hyprctl", "reload"]);
                    }
                    reloadDelay.restart();
                }
            }

            Timer {
                id: reloadDelay
                interval: 400
                onTriggered: hyprTab.syncFromCompositor()
            }
        }
    }

    // ── App & Window Animations ──
    SectionHeader { icon: "󰚗"; title: "App Open, Close & Workspace Animations" }

    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_animations"
            icon: "󰚗"
            title: "Enable Window & Layer Animations"
            description: "Master toggle for all " + hyprTab.compositorName + " open, close, and workspace motion"
            searchKeywords: "hyprland niri animations enable disable smooth app open close"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.animEnabled
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.animEnabled = val;
                    hyprTab.applySetting("animEnabled", val, "hl.config({ animations = { enabled = " + (val ? "true" : "false") + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_presets"
            icon: "󰔎"
            title: "Animation Presets"
            description: "Apply a curated animation feel with one click"
            searchKeywords: "hyprland animation preset smooth bouncy snappy macos slide"

            RowLayout {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: rootObj.s(5)
                Repeater {
                    model: [
                        { id: "smooth", label: "Smooth" },
                        { id: "bouncy", label: "Bouncy" },
                        { id: "snappy", label: "Snappy" },
                        { id: "macos",  label: "macOS" },
                        { id: "slide",  label: "Slide" }
                    ]
                    delegate: ClickButton {
                        required property var modelData
                        readonly property bool isSelected: hyprTab.activePresetId === modelData.id
                        implicitHeight: rootObj.s(28)
                        horizontalPadding: rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: modelData.label
                        textFontSize: rootObj.s(10)
                        accentColor: isSelected ? ThemeBackend.mauve : ThemeBackend.surface1
                        textColor: isSelected ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                        onClicked: hyprTab.applyAnimPreset(modelData.id)
                    }
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_win_open"
            icon: "󰏌"
            title: "App Open Animation"
            description: hyprTab.isNiri ? "Shader style when launching or opening a window (window-open)" : "Animation style when launching or opening a window (windowsIn)"
            searchKeywords: "hyprland app open window launch animation popin slide gnomed"

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(186)
                implicitHeight: rootObj.s(32)
                options: hyprTab.windowAnimStyles.map(s => s.label)
                currentIndex: hyprTab.optIndex(hyprTab.windowAnimStyles, hyprTab.winOpenStyle)
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    if (index >= 0 && index < hyprTab.windowAnimStyles.length) {
                        hyprTab.winOpenStyle = hyprTab.windowAnimStyles[index].id;
                        hyprTab.saveAndApplyAnimations();
                    }
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_win_close"
            icon: "󰅖"
            title: "App Close Animation"
            description: hyprTab.isNiri ? "Shader style when closing a window (window-close)" : "Animation style when closing a window (windowsOut)"
            searchKeywords: "hyprland app close window exit animation popin slide gnomed"

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(186)
                implicitHeight: rootObj.s(32)
                options: hyprTab.windowAnimStyles.map(s => s.label)
                currentIndex: hyprTab.optIndex(hyprTab.windowAnimStyles, hyprTab.winCloseStyle)
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    if (index >= 0 && index < hyprTab.windowAnimStyles.length) {
                        hyprTab.winCloseStyle = hyprTab.windowAnimStyles[index].id;
                        hyprTab.saveAndApplyAnimations();
                    }
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_win_move"
            icon: "󰆾"
            title: "Window Move & Resize Animation"
            description: "Motion style when tiling, moving, or resizing windows"
            searchKeywords: "hyprland window move resize animation"

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(186)
                implicitHeight: rootObj.s(32)
                options: hyprTab.moveAnimStyles.map(s => s.label)
                currentIndex: hyprTab.optIndex(hyprTab.moveAnimStyles, hyprTab.winMoveStyle)
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    if (index >= 0 && index < hyprTab.moveAnimStyles.length) {
                        hyprTab.winMoveStyle = hyprTab.moveAnimStyles[index].id;
                        hyprTab.saveAndApplyAnimations();
                    }
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_ws"
            icon: "󰨇"
            title: "Workspace Switch Animation"
            description: "Transition effect when switching between workspaces"
            searchKeywords: "hyprland workspace switch animation slide fade vertical"

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(186)
                implicitHeight: rootObj.s(32)
                options: hyprTab.workspaceAnimStyles.map(s => s.label)
                currentIndex: hyprTab.optIndex(hyprTab.workspaceAnimStyles, hyprTab.wsStyle)
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    if (index >= 0 && index < hyprTab.workspaceAnimStyles.length) {
                        hyprTab.wsStyle = hyprTab.workspaceAnimStyles[index].id;
                        hyprTab.saveAndApplyAnimations();
                    }
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_curve"
            icon: "󰡷"
            title: "Animation Curve (Bezier)"
            description: "Easing curve controlling acceleration and bounce feel"
            searchKeywords: "hyprland bezier curve easing spring fluent bouncy snappy"

            Dropdown {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(186)
                implicitHeight: rootObj.s(32)
                options: hyprTab.bezierCurves.map(c => c.label)
                currentIndex: hyprTab.optIndex(hyprTab.bezierCurves, hyprTab.curveId)
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface0
                hoverColor: ThemeBackend.surface1
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    if (index >= 0 && index < hyprTab.bezierCurves.length) {
                        hyprTab.curveId = hyprTab.bezierCurves[index].id;
                        hyprTab.saveAndApplyAnimations();
                    }
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_anim_speed"
            icon: "󰥔"
            title: "Animation Speed"
            description: "Lower = faster & snappier, higher = slower & smoother (1 – 12)"
            searchKeywords: "hyprland animation speed fast slow duration"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 1; to: 12; stepSize: 1; decimals: 0
                value: hyprTab.animSpeed
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    hyprTab.animSpeed = Math.round(value);
                    hyprTab.saveAndApplyAnimations();
                }
            }
        }
    }

    // ── Blur, Opacity & Shadows ──
    SectionHeader { icon: "󰂵"; title: "Blur, Opacity & Shadows" }

    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_blur"
            icon: "󰂵"
            title: "Window Background Blur"
            description: "Enable compositor blur behind translucent windows"
            searchKeywords: "hyprland blur decoration"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.blurEnabled
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.blurEnabled = val;
                    hyprTab.applySetting("blurEnabled", val, "hl.config({ decoration = { blur = { enabled = " + (val ? "true" : "false") + " } } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_blur_size"
            icon: "󰖲"
            title: "Blur Radius"
            description: "Blur kernel distance (higher = softer, more frosted)"
            searchKeywords: "hyprland niri blur size radius strength"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 1; to: 20; stepSize: 1; decimals: 0; suffix: "px"
                value: hyprTab.blurSize
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value);
                    hyprTab.blurSize = v;
                    hyprTab.applySetting("blurSize", v, "hl.config({ decoration = { blur = { size = " + v + " } } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_blur_passes"
            icon: "󰌨"
            title: "Blur Passes"
            description: "Number of blur passes (2–4 recommended for smooth glass)"
            searchKeywords: "hyprland niri blur passes quality"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 1; to: 6; stepSize: 1; decimals: 0
                value: hyprTab.blurPasses
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value);
                    hyprTab.blurPasses = v;
                    hyprTab.applySetting("blurPasses", v, "hl.config({ decoration = { blur = { passes = " + v + " } } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_active_opacity"
            icon: "󰂷"
            title: "Active Window Opacity"
            description: "Transparency of the currently focused window"
            searchKeywords: "hyprland niri active opacity transparency"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 0.5; to: 1.0; stepSize: 0.05; decimals: 2
                value: hyprTab.activeOpacity
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value * 100) / 100;
                    hyprTab.activeOpacity = v;
                    hyprTab.applySetting("activeOpacity", v, "hl.config({ decoration = { active_opacity = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_inactive_opacity"
            icon: "󰂸"
            title: "Inactive Window Opacity"
            description: "Transparency of unfocused background windows"
            searchKeywords: "hyprland niri inactive opacity transparency"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 0.4; to: 1.0; stepSize: 0.05; decimals: 2
                value: hyprTab.inactiveOpacity
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value * 100) / 100;
                    hyprTab.inactiveOpacity = v;
                    hyprTab.applySetting("inactiveOpacity", v, "hl.config({ decoration = { inactive_opacity = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_dim_inactive"
            icon: "󰃞"
            title: "Dim Inactive Windows"
            description: "Slightly darken unfocused windows to highlight the active app"
            searchKeywords: "hyprland niri dim inactive focus"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.dimInactive
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.dimInactive = val;
                    hyprTab.applySetting("dimInactive", val, "hl.config({ decoration = { dim_inactive = " + (val ? "true" : "false") + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_shadow"
            icon: "󰗘"
            title: "Window Shadows"
            description: "Drop shadow around floating and tiled windows"
            searchKeywords: "hyprland niri shadow decoration"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.shadowEnabled
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.shadowEnabled = val;
                    hyprTab.applySetting("shadowEnabled", val, "hl.config({ decoration = { shadow = { enabled = " + (val ? "true" : "false") + " } } })");
                }
            }
        }
    }

    // ── Gaps, Rounding & Borders ──
    SectionHeader { icon: "󰕰"; title: "Gaps, Rounding & Borders" }
    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_gaps_in"
            icon: "󰕰"
            title: "Inner Gaps"
            description: "Space between tiled windows"
            searchKeywords: "hyprland niri gaps_in inner spacing"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 0; to: 24; stepSize: 1; decimals: 0; suffix: "px"
                value: hyprTab.gapsIn
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value);
                    hyprTab.gapsIn = v;
                    hyprTab.applySetting("gapsIn", v, "hl.config({ general = { gaps_in = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_gaps_out"
            icon: "󰩭"
            title: "Outer Gaps"
            description: "Space between windows and screen edges"
            searchKeywords: "hyprland niri gaps_out outer margin struts"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 0; to: 36; stepSize: 1; decimals: 0; suffix: "px"
                value: hyprTab.gapsOut
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value);
                    hyprTab.gapsOut = v;
                    hyprTab.applySetting("gapsOut", v, "hl.config({ general = { gaps_out = " + v + ", float_gaps = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_rounding"
            icon: "󰞁"
            title: "Window Corner Rounding"
            description: "Roundness of " + hyprTab.compositorName + " window corners"
            searchKeywords: "hyprland niri rounding corner radius"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 0; to: 28; stepSize: 1; decimals: 0; suffix: "px"
                value: hyprTab.rounding
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value);
                    hyprTab.rounding = v;
                    hyprTab.applySetting("rounding", v, "hl.config({ decoration = { rounding = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_border_size"
            icon: "󰘖"
            title: "Window Border Width"
            description: "Thickness of window borders"
            searchKeywords: "hyprland niri border_size width"

            NumberSelector {
                implicitWidth: rootObj.s(130)
                implicitHeight: rootObj.s(32)
                from: 0; to: 6; stepSize: 1; decimals: 0; suffix: "px"
                value: hyprTab.borderSize
                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.6); cornerRadius: ThemeBackend.borderRadius
                fontFamily: ThemeBackend.fontFamily; fontPixelSize: rootObj.s(11)
                onTriggered: {
                    let v = Math.round(value);
                    hyprTab.borderSize = v;
                    hyprTab.applySetting("borderSize", v, "hl.config({ general = { border_size = " + v + " } })");
                }
            }
        }
    }

    // ── Input & Touchpad ──
    SectionHeader { icon: "󰍽"; title: "Input & Touchpad" }
    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_natural_scroll"
            icon: "󰟸"
            title: "Touchpad Natural Scroll"
            description: "Reverse scroll direction on laptop touchpad"
            searchKeywords: "hyprland niri touchpad natural scroll"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.naturalScroll
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.naturalScroll = val;
                    hyprTab.applySetting("naturalScroll", val, "hl.config({ input = { touchpad = { natural_scroll = " + (val ? "true" : "false") + " } } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_follow_mouse"
            icon: "󰇀"
            title: "Focus Follows Mouse"
            description: "Automatically focus window under cursor"
            searchKeywords: "hyprland niri focus follow_mouse cursor"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.followMouse
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.followMouse = val;
                    hyprTab.applySetting("followMouse", val, "hl.config({ input = { follow_mouse = " + (val ? "1" : "0") + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_accel"
            icon: "󰍽"
            title: "Pointer Acceleration"
            description: "Flat (raw) or adaptive mouse curve"
            searchKeywords: "hyprland niri mouse accel_profile flat adaptive"

            Switch {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitWidth: rootObj.s(180)
                implicitHeight: rootObj.s(32)
                cornerRadius: ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                options: ["Flat", "Adaptive"]
                currentIndex: hyprTab.accelProfile === "adaptive" ? 1 : 0
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                activeTextColor: ThemeBackend.crust
                onValueChanged: function(index, value) {
                    let prof = index === 1 ? "adaptive" : "flat";
                    hyprTab.accelProfile = prof;
                    hyprTab.applySetting("accelProfile", prof, "hl.config({ input = { accel_profile = '" + prof + "' } })");
                }
            }
        }
    }
        }
    }
}
