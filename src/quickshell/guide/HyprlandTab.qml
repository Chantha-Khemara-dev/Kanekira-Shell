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
    property bool naturalScroll: true
    property bool followMouse: true
    property string accelProfile: "flat"

    function runEval(luaCode) {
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
        readOption("input:touchpad:natural_scroll", o => { hyprTab.naturalScroll = (o.bool !== undefined) ? o.bool : (o.int !== 0); });
        readOption("input:follow_mouse", o => { if (o.int !== undefined) hyprTab.followMouse = o.int > 0; });
        readOption("input:accel_profile", o => { if (o.str) hyprTab.accelProfile = o.str === "adaptive" ? "adaptive" : "flat"; });
    }

    Component.onCompleted: syncFromHyprland()

    // ── Quick Reload Defaults ──
    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: settingsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: rootObj.s(6)

    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_reload"
            icon: "󰑐"
            title: "Reload Hyprland Config"
            description: "Restore all settings from ~/.config/hypr/"
            searchKeywords: "hyprland reload reset defaults"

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
                    Quickshell.execDetached(["hyprctl", "reload"]);
                    reloadDelay.restart();
                }
            }

            Timer {
                id: reloadDelay
                interval: 400
                onTriggered: hyprTab.syncFromHyprland()
            }
        }
    }

    // ── Animations & Effects ──
    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_animations"
            icon: "󰚗"
            title: "Window & Layer Animations"
            description: "Smooth open, close, and workspace transitions"
            searchKeywords: "hyprland animations enable disable smooth"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.animEnabled
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.animEnabled = val;
                    hyprTab.runEval("hl.config({ animations = { enabled = " + (val ? "true" : "false") + " } })");
                }
            }
        }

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
                    hyprTab.runEval("hl.config({ decoration = { blur = { enabled = " + (val ? "true" : "false") + " } } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_shadow"
            icon: "󰗘"
            title: "Window Shadows"
            description: "Drop shadow around floating and tiled windows"
            searchKeywords: "hyprland shadow decoration"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.shadowEnabled
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.shadowEnabled = val;
                    hyprTab.runEval("hl.config({ decoration = { shadow = { enabled = " + (val ? "true" : "false") + " } } })");
                }
            }
        }
    }

    // ── Gaps, Rounding & Borders ──
    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_gaps_in"
            icon: "󰕰"
            title: "Inner Gaps"
            description: "Space between tiled windows"
            searchKeywords: "hyprland gaps_in inner spacing"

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
                    hyprTab.runEval("hl.config({ general = { gaps_in = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_gaps_out"
            icon: "󰩭"
            title: "Outer Gaps"
            description: "Space between windows and screen edges"
            searchKeywords: "hyprland gaps_out outer margin"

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
                    hyprTab.runEval("hl.config({ general = { gaps_out = " + v + ", float_gaps = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_rounding"
            icon: "󰞁"
            title: "Window Corner Rounding"
            description: "Roundness of Hyprland window corners"
            searchKeywords: "hyprland rounding corner radius"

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
                    hyprTab.runEval("hl.config({ decoration = { rounding = " + v + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_border_size"
            icon: "󰘖"
            title: "Window Border Width"
            description: "Thickness of window borders"
            searchKeywords: "hyprland border_size width"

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
                    hyprTab.runEval("hl.config({ general = { border_size = " + v + " } })");
                }
            }
        }
    }

    // ── Input & Touchpad ──
    SettingsBlob {
        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_natural_scroll"
            icon: "󰟸"
            title: "Touchpad Natural Scroll"
            description: "Reverse scroll direction on laptop touchpad"
            searchKeywords: "hyprland touchpad natural scroll"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.naturalScroll
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.naturalScroll = val;
                    hyprTab.runEval("hl.config({ input = { touchpad = { natural_scroll = " + (val ? "true" : "false") + " } } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_follow_mouse"
            icon: "󰇀"
            title: "Focus Follows Mouse"
            description: "Automatically focus window under cursor"
            searchKeywords: "hyprland focus follow_mouse cursor"

            Toggle {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: hyprTab.followMouse
                accentColor: ThemeBackend.mauve
                baseColor: ThemeBackend.surface1
                handleColor: ThemeBackend.crust
                handleOffColor: ThemeBackend.text
                onToggled: function(val) {
                    hyprTab.followMouse = val;
                    hyprTab.runEval("hl.config({ input = { follow_mouse = " + (val ? "1" : "0") + " } })");
                }
            }
        }

        SettingsRow {
            rootObj: hyprTab.rootObj
            settingId: "hypr_accel"
            icon: "󰍽"
            title: "Pointer Acceleration"
            description: "Flat (raw) or adaptive mouse curve"
            searchKeywords: "hyprland mouse accel_profile flat adaptive"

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
                    hyprTab.runEval("hl.config({ input = { accel_profile = '" + prof + "' } })");
                }
            }
        }
    }
        }
    }
}
