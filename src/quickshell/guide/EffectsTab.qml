import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"
import "../reusables/inputs"

GuideTab {
    id: effectsTab

    property int cfgRev: 0
    Connections {
        target: Config
        ignoreUnknownSignals: true
        function onSettingsChanged() { effectsTab.cfgRev++; }
    }

    function getTheme(key, fallback) {
        void effectsTab.cfgRev;
        const t = Config.getSetting("theme", {});
        return (t && t[key] !== undefined && t[key] !== null) ? t[key] : fallback;
    }

    function setTheme(key, val) {
        let t = Object.assign({}, Config.getSetting("theme", {}));
        t[key] = val;
        Config.setSetting("theme", t);
        effectsTab.cfgRev++;
    }

    function setThemeBatch(updates) {
        let t = Object.assign({}, Config.getSetting("theme", {}));
        for (const k in updates) t[k] = updates[k];
        Config.setSetting("theme", t);
        effectsTab.cfgRev++;
    }

    function getSub(topKey, subKey, fallback) {
        void effectsTab.cfgRev;
        const o = Config.getSetting(topKey, {});
        return (o && o[subKey] !== undefined && o[subKey] !== null) ? o[subKey] : fallback;
    }

    function setSub(topKey, subKey, val) {
        let o = Object.assign({}, Config.getSetting(topKey, {}));
        o[subKey] = val;
        Config.setSetting(topKey, o);
        effectsTab.cfgRev++;
    }

    readonly property bool blurBackground: Boolean(getTheme("blurBackground", false))
    readonly property string blurStyle: String(getTheme("blurStyle", "blur"))
    readonly property int elementOpacity: Number(getTheme("elementOpacity", 100))
    readonly property int borderRadius: Number(getTheme("borderRadius", 8))
    readonly property bool christmasDecor: Boolean(getTheme("christmasDecorations", false))
    readonly property bool oceanDecor: Boolean(getTheme("oceanDecorations", true))
    readonly property string wallTrans: String(getSub("wallpaperTransition", "mode", "random"))
    readonly property string wallPause: String(getSub("wallpaper", "pauseMode", "never"))

    readonly property color bCardBg: isBrutal ? brutalCreamAlt : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55))
    readonly property color bCardBorder: isBrutal ? brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))
    readonly property color bChipBg: isBrutal ? brutalCream : ThemeBackend.surface1
    readonly property color bChipBorder: isBrutal ? brutalInk : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)
    readonly property color bFg: isBrutal ? brutalInk : ThemeBackend.text
    readonly property color bFgSub: isBrutal ? brutalInkSub : ThemeBackend.subtext0

    function applyPreset(presetId) {
        if (presetId === "glass") {
            setThemeBatch({ "blurBackground": true, "blurStyle": "blur", "elementOpacity": 82, "borderRadius": 12 });
        } else if (presetId === "frosted") {
            setThemeBatch({ "blurBackground": true, "blurStyle": "liquidGlass", "elementOpacity": 75, "borderRadius": 16 });
        } else if (presetId === "solid") {
            setThemeBatch({ "blurBackground": false, "blurStyle": "blur", "elementOpacity": 100, "borderRadius": 10 });
        } else if (presetId === "minimal") {
            setThemeBatch({ "blurBackground": false, "blurStyle": "blur", "elementOpacity": 96, "borderRadius": 6 });
        }
    }

    component FxRow: RowLayout {
        property string icon: "󰂵"
        property color iconColor: "#94e2d5"
        property string label: ""
        property string desc: ""
        default property alias control: ctrlSlot.data

        Layout.fillWidth: true
        spacing: s(10)

        Rectangle {
            width: s(30); height: s(30); radius: effectsTab.isBrutal ? s(7) : s(15)
            color: effectsTab.isBrutal ? iconColor : Qt.alpha(iconColor, 0.16)
            Text { anchors.centerIn: parent; text: icon; color: effectsTab.isBrutal ? Qt.darker(iconColor, 1.7) : iconColor; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(1)
            Text { text: label; color: effectsTab.bFg; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
            Text { visible: desc.length > 0; text: desc; color: effectsTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); elide: Text.ElideRight; Layout.fillWidth: true }
        }

        Row {
            id: ctrlSlot
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.leftMargin: s(8)
        anchors.rightMargin: s(8)
        anchors.topMargin: s(4)
        anchors.bottomMargin: s(16)
        clip: true
        contentWidth: width
        contentHeight: mainCol.implicitHeight + s(12)
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainCol
            width: parent.width
            spacing: s(12)

            // 1. Presets Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: preCol.implicitHeight + s(24)
                radius: effectsTab.isBrutal ? s(9) : s(14)
                color: effectsTab.bCardBg
                border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 1
                border.color: effectsTab.bCardBorder

                ColumnLayout {
                    id: preCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(10)

                    Text {
                        text: "Material & Glass Presets"
                        color: effectsTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: mainCol.width >= s(600) ? 4 : (mainCol.width >= s(340) ? 2 : 1)
                        columnSpacing: s(8)
                        rowSpacing: s(8)

                        Repeater {
                            model: [
                                { id: "glass",   label: "Blur Glass",     desc: "82% · 12px", icon: "󰂵", accent: "#94e2d5" },
                                { id: "frosted", label: "Liquid Glass",   desc: "75% · 16px", icon: "󰖘", accent: "#74c7ec" },
                                { id: "solid",   label: "Material Solid", desc: "100% · 10px",icon: "󰏘", accent: "#cba6f7" },
                                { id: "minimal", label: "Minimal",        desc: "96% · 6px",  icon: "󰄬", accent: "#a6e3a1" }
                            ]
                            Rectangle {
                                id: pBtn
                                required property var modelData
                                Layout.fillWidth: true
                                height: s(60)
                                radius: effectsTab.isBrutal ? s(9) : s(12)
                                color: effectsTab.isBrutal ? (pHov.containsMouse ? Qt.lighter(effectsTab.bChipBg, 1.04) : effectsTab.bChipBg) : (pHov.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface1)
                                border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 1
                                border.color: effectsTab.isBrutal ? effectsTab.brutalInk : (pHov.containsMouse ? pBtn.modelData.accent : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1))

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: s(8)
                                    Rectangle {
                                        width: s(28); height: s(28); radius: effectsTab.isBrutal ? s(7) : s(14)
                                        color: effectsTab.isBrutal ? pBtn.modelData.accent : Qt.alpha(pBtn.modelData.accent, 0.2)
                                        Text { anchors.centerIn: parent; text: pBtn.modelData.icon; color: effectsTab.isBrutal ? Qt.darker(pBtn.modelData.accent, 1.7) : pBtn.modelData.accent; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
                                    }
                                    ColumnLayout {
                                        spacing: s(1)
                                        Text { text: pBtn.modelData.label; color: effectsTab.bFg; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                                        Text { text: pBtn.modelData.desc; color: effectsTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(9.5) }
                                    }
                                }
                                MouseArea {
                                    id: pHov
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: effectsTab.applyPreset(pBtn.modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // 2. Surface, Blur & Transparency
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: surfCol.implicitHeight + s(24)
                radius: effectsTab.isBrutal ? s(9) : s(14)
                color: effectsTab.bCardBg
                border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 1
                border.color: effectsTab.bCardBorder

                ColumnLayout {
                    id: surfCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Surface, Blur & Transparency"
                        color: effectsTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    FxRow {
                        icon: "󰂵"; iconColor: "#94e2d5"
                        label: "Blurred Wallpaper Background"
                        desc: "Blur the wallpaper behind every transparent shell surface"
                        Toggle {
                            checked: effectsTab.blurBackground
                            accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1
                            handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
                            onToggled: function(val) { effectsTab.setTheme("blurBackground", val); }
                        }
                    }

                    FxRow {
                        icon: "󰖘"; iconColor: "#74c7ec"
                        label: "Blur Shader Style"
                        desc: "Choose standard blur or refractive liquid glass"
                        Row {
                            spacing: s(4)
                            Repeater {
                                model: [
                                    { id: "blur", label: "Blur" },
                                    { id: "liquid", label: "Liquid Glass" },
                                    { id: "macos", label: "macOS Blur" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    readonly property bool active: effectsTab.blurStyle === modelData.id || (modelData.id === "macos" && effectsTab.blurStyle === "liquid-native")
                                    height: s(28); width: bsTxt.implicitWidth + s(16); radius: s(8)
                                    color: active ? ThemeBackend.mauve : effectsTab.bChipBg
                                    border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 0
                                    border.color: effectsTab.brutalInk
                                    Text { id: bsTxt; anchors.centerIn: parent; text: modelData.label; color: active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(10.5); font.bold: active }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: effectsTab.setThemeBatch({ "blurBackground": true, "blurStyle": modelData.id })
                                    }
                                }
                            }
                        }
                    }

                    FxRow {
                        icon: "󰌁"; iconColor: "#89b4fa"
                        label: "Element Opacity (%)"
                        desc: "Transparency level across bar, dock, widgets and popups"
                        NumberSelector {
                            id: opSel
                            implicitWidth: s(116); implicitHeight: s(30)
                            from: 40; to: 100; stepSize: 2; decimals: 0
                            value: effectsTab.elementOpacity
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                            buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius
                            fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: {
                                const v = Math.round(opSel.value);
                                if (!isNaN(v) && v !== effectsTab.elementOpacity) {
                                    effectsTab.setTheme("elementOpacity", v);
                                }
                            }
                        }
                    }

                    FxRow {
                        icon: "󰘖"; iconColor: "#cba6f7"
                        label: "Corner Radius (px)"
                        desc: "Global corner rounding for UI cards and popups"
                        NumberSelector {
                            id: radSel
                            implicitWidth: s(116); implicitHeight: s(30)
                            from: 0; to: 28; stepSize: 1; decimals: 0
                            value: effectsTab.borderRadius
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve
                            buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0
                            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius
                            fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: {
                                const v = Math.round(radSel.value);
                                if (!isNaN(v) && v !== effectsTab.borderRadius) {
                                    effectsTab.setTheme("borderRadius", v);
                                }
                            }
                        }
                    }

                    FxRow {
                        icon: "󰘷"; iconColor: "#fab387"
                        label: "Ocean Decorations"
                        desc: "Animated ocean accents on shell surfaces"
                        Toggle {
                            checked: effectsTab.oceanDecor
                            accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1
                            handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
                            onToggled: function(val) { effectsTab.setTheme("oceanDecorations", val); }
                        }
                    }

                    FxRow {
                        icon: "󰋑"; iconColor: "#f38ba8"
                        label: "Christmas Decorations"
                        desc: "Festive holiday accents on shell panels"
                        Toggle {
                            checked: effectsTab.christmasDecor
                            accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1
                            handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
                            onToggled: function(val) { effectsTab.setTheme("christmasDecorations", val); }
                        }
                    }
                }
            }

            // 3. Wallpaper Transitions
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: motCol.implicitHeight + s(24)
                radius: effectsTab.isBrutal ? s(9) : s(14)
                color: effectsTab.bCardBg
                border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 1
                border.color: effectsTab.bCardBorder

                ColumnLayout {
                    id: motCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Wallpaper & Motion"
                        color: effectsTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    FxRow {
                        icon: "󰸉"; iconColor: "#f5c2e7"
                        label: "Wallpaper Transition"
                        desc: "Effect used when switching wallpapers"
                        Row {
                            spacing: s(4)
                            Repeater {
                                model: ["random", "fade", "wipe", "circle", "hex"]
                                Rectangle {
                                    required property string modelData
                                    readonly property bool active: effectsTab.wallTrans === modelData
                                    height: s(26); width: wtTxt.implicitWidth + s(14); radius: s(8)
                                    color: active ? ThemeBackend.mauve : effectsTab.bChipBg
                                    border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 0
                                    border.color: effectsTab.brutalInk
                                    Text { id: wtTxt; anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: active }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: effectsTab.setSub("wallpaperTransition", "mode", modelData) }
                                }
                            }
                        }
                    }

                    FxRow {
                        icon: "󰏤"; iconColor: "#f9e2af"
                        label: "Live Wallpaper Pause"
                        desc: "Pause video wallpaper to save battery or GPU"
                        Row {
                            spacing: s(4)
                            Repeater {
                                model: ["never", "fullscreen", "covering"]
                                Rectangle {
                                    required property string modelData
                                    readonly property bool active: effectsTab.wallPause === modelData
                                    height: s(26); width: wpTxt.implicitWidth + s(14); radius: s(8)
                                    color: active ? ThemeBackend.mauve : effectsTab.bChipBg
                                    border.width: effectsTab.isBrutal ? effectsTab.brutalBorder : 0
                                    border.color: effectsTab.brutalInk
                                    Text { id: wpTxt; anchors.centerIn: parent; text: modelData.charAt(0).toUpperCase() + modelData.slice(1); color: active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: active }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: effectsTab.setSub("wallpaper", "pauseMode", modelData) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
