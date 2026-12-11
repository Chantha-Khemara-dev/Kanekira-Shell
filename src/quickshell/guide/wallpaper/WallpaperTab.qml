import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io
import "../../"
import "../../reusables"

WallpaperTabState {
    id: wallpaperTabRoot
    deferredStages: 2

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { wallpaperTabRoot.brutalCfgRev++; }
        function onSettingsLoaded() { wallpaperTabRoot.brutalCfgRev++; }
        function onRawSettingsChanged() { wallpaperTabRoot.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void wallpaperTabRoot.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    function brutalIconGlyphColor(col) {
        if (!col) return wallpaperTabRoot.brutalInk;
        return Qt.darker(col, 1.55);
    }

    property alias wpDirDropdown: wallpaperDirRow.wpDirDropdown

    property int _gridAnimIdx: 0
    readonly property var _gridAnimIds: ["snake", "normal_v", "normal_h", "zflow", "spiral", "vertical", "diagonal", "cascade", "wave", "zoom"]
    readonly property var _gridAnimLabels: ["Snake", "Normal V", "Normal H", "Z-Flow", "Spiral", "Columns", "Diagonal", "Cascade", "Bounce", "Zoom Pop"]

    onVisibleChanged: {
        if (!visible && wpDirDropdown.isOpen) wpDirDropdown.closePopup();
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(6)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(14)
        contentHeight: wallpaperCol.implicitHeight + rootObj.s(20)
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            active: parent.moving || parent.movingVertically
            width: rootObj.s(4)
            policy: ScrollBar.AsNeeded
            contentItem: Rectangle {
                implicitWidth: rootObj.s(4)
                radius: rootObj.s(2)
                color: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.surface2
            }
        }

        ColumnLayout {
            id: wallpaperCol
            width: parent.width - (parent.contentHeight > parent.height ? rootObj.s(6) : 0)
            spacing: wallpaperTabRoot.isBrutal ? rootObj.s(8) : rootObj.s(10)

            WallpaperPreview { tab: wallpaperTabRoot }

            WallpaperDirRow { id: wallpaperDirRow; tab: wallpaperTabRoot }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_picker_ui_position"
                icon: "󰕰"
                iconAccentColor: wallpaperTabRoot.isBrutal ? Qt.alpha(wallpaperTabRoot.brutalPurple, 0.28) : Qt.alpha(ThemeBackend.mauve, 0.16)
                iconTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalIconGlyphColor(wallpaperTabRoot.brutalPurple) : ThemeBackend.mauve
                baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
                hoverColor: wallpaperTabRoot.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
                borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.subtleBorder(0.06)
                borderWidth: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalBorder : 1
                cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(9) : rootObj.s(12)
                onLightBackground: wallpaperTabRoot.isBrutal
                title: "Picker UI position"
                description: "Vertical position of the wallpaper picker cards, in percent of screen height (lower = higher)"
                searchKeywords: "wallpaper picker ui cards vertical position height center top"

                NumberSelector {
                    id: uiPositionSelector
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: rootObj.s(130)
                    implicitHeight: rootObj.s(32)
                    from: 15
                    to: 85
                    stepSize: 1
                    decimals: 0
                    suffix: "%"
                    value: Number(Config.getSetting("wallpaperPicker.uiCenterY", 34)) || 34
                    baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCream : ThemeBackend.surface0
                    accentColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalYellow : ThemeBackend.mauve
                    buttonColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : ThemeBackend.surface1
                    buttonTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.text
                    textColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.text
                    subTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0
                    borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                    fontFamily: ThemeBackend.fontFamily
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: {
                        let v = Math.round(uiPositionSelector.value);
                        if (v >= 15 && v <= 85 && v !== Number(Config.getSetting("wallpaperPicker.uiCenterY", 34))) {
                            Config.setSetting("wallpaperPicker.uiCenterY", v);
                        }
                    }
                }
            }

            // Synced state for Picker View, Bar Position, and Grid Animation Style
            FileView {
                id: tabPickerViewStore
                path: Caching.getCacheDir("wallpaper") + "/picker_view.txt"
                watchChanges: true
                onFileChanged: reload()
                onLoaded: {
                    let v = ((typeof text === "function" ? text() : text) || "").trim();
                    let idx = ["ribbon", "skew", "gallery", "grid"].indexOf(v);
                    if (idx >= 0) pickerViewSwitch.currentIndex = idx;
                }
            }

            FileView {
                id: tabBarPosStore
                path: Caching.getCacheDir("wallpaper") + "/bar_position.txt"
                watchChanges: true
                onFileChanged: reload()
                onLoaded: {
                    let v = ((typeof text === "function" ? text() : text) || "").trim();
                    if (v === "top" || v === "bottom") {
                        barPosSwitch.currentIndex = (v === "bottom" ? 1 : 0);
                    }
                }
            }

            FileView {
                id: tabGridAnimStore
                path: Caching.getCacheDir("wallpaper") + "/grid_anim.txt"
                watchChanges: true
                onFileChanged: reload()
                onLoaded: {
                    let v = ((typeof text === "function" ? text() : text) || "").trim();
                    let ids = ["snake", "normal_v", "normal_h", "zflow", "spiral", "vertical", "diagonal", "cascade", "wave", "zoom"];
                    let idx = ids.indexOf(v);
                    if (idx >= 0) wallpaperTabRoot._gridAnimIdx = idx;
                }
            }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_picker_view_mode"
                icon: "󰚗"
                iconAccentColor: wallpaperTabRoot.isBrutal ? Qt.alpha(wallpaperTabRoot.brutalTeal, 0.28) : Qt.alpha(ThemeBackend.teal, 0.16)
                iconTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalIconGlyphColor(wallpaperTabRoot.brutalTeal) : ThemeBackend.teal
                baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
                hoverColor: wallpaperTabRoot.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
                borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.subtleBorder(0.06)
                borderWidth: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalBorder : 1
                cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(9) : rootObj.s(12)
                onLightBackground: wallpaperTabRoot.isBrutal
                title: "Picker view mode"
                description: "Choose between Ribbon, Skew, Gallery, or Grid wallpaper picker layout"
                searchKeywords: "wallpaper picker view mode ribbon skew gallery grid"

                Switch {
                    id: pickerViewSwitch
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    height: rootObj.s(30)
                    horizontalPadding: rootObj.s(10)
                    options: ["Ribbon", "Skew", "Gallery", "Grid"]
                    currentIndex: 0
                    cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCream : ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalTeal : ThemeBackend.mauve
                    textColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0
                    activeTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.crust
                    onValueChanged: function(index) {
                        let ids = ["ribbon", "skew", "gallery", "grid"];
                        if (index >= 0 && index < ids.length) {
                            tabPickerViewStore.setText(ids[index] + "\n");
                        }
                    }
                }
            }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_picker_bar_position"
                icon: "󰁅"
                iconAccentColor: wallpaperTabRoot.isBrutal ? Qt.alpha("#89b4fa", 0.28) : Qt.alpha("#89b4fa", 0.16)
                iconTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalIconGlyphColor("#89b4fa") : "#89b4fa"
                baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
                hoverColor: wallpaperTabRoot.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
                borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.subtleBorder(0.06)
                borderWidth: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalBorder : 1
                cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(9) : rootObj.s(12)
                onLightBackground: wallpaperTabRoot.isBrutal
                title: "Picker bar position"
                description: "Place the wallpaper picker filter & view bar at the top or bottom of the screen"
                searchKeywords: "wallpaper picker bar position top bottom"

                Switch {
                    id: barPosSwitch
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    height: rootObj.s(30)
                    horizontalPadding: rootObj.s(12)
                    options: ["Top", "Bottom"]
                    currentIndex: 0
                    cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCream : ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalYellow : ThemeBackend.mauve
                    textColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0
                    activeTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.crust
                    onValueChanged: function(index) {
                        tabBarPosStore.setText((index === 1 ? "bottom" : "top") + "\n");
                    }
                }
            }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_grid_anim_style"
                icon: "󰓡"
                iconAccentColor: wallpaperTabRoot.isBrutal ? Qt.alpha(wallpaperTabRoot.brutalYellow, 0.30) : Qt.alpha(ThemeBackend.yellow, 0.16)
                iconTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalIconGlyphColor(wallpaperTabRoot.brutalYellow) : ThemeBackend.yellow
                baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
                hoverColor: wallpaperTabRoot.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
                borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.subtleBorder(0.06)
                borderWidth: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalBorder : 1
                cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(9) : rootObj.s(12)
                onLightBackground: wallpaperTabRoot.isBrutal
                title: "Grid scroll animation"
                description: "Animation pattern when scrolling the 5x4 Grid wallpaper view (10 styles)"
                searchKeywords: "wallpaper grid animation snake zflow spiral normal bounce zoom"

                ClickButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitHeight: rootObj.s(30)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                    buttonIcon: "󰑮"
                    iconFontSize: rootObj.s(13)
                    buttonText: (wallpaperTabRoot._gridAnimLabels && wallpaperTabRoot._gridAnimIdx >= 0 && wallpaperTabRoot._gridAnimIdx < wallpaperTabRoot._gridAnimLabels.length)
                        ? (wallpaperTabRoot._gridAnimLabels[wallpaperTabRoot._gridAnimIdx] + " (" + (wallpaperTabRoot._gridAnimIdx + 1) + "/10)")
                        : "Snake (1/10)"
                    textFontSize: rootObj.s(11)
                    accentColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalYellow : ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.text
                    onClicked: {
                        let next = (wallpaperTabRoot._gridAnimIdx + 1) % wallpaperTabRoot._gridAnimIds.length;
                        wallpaperTabRoot._gridAnimIdx = next;
                        tabGridAnimStore.setText(wallpaperTabRoot._gridAnimIds[next] + "\n");
                    }
                }
            }

            SettingsRow {
                id: pauseRow
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_hide_fullscreen"
                icon: "󰏤"
                iconAccentColor: wallpaperTabRoot.isBrutal ? Qt.alpha(wallpaperTabRoot.brutalCoral, 0.28) : Qt.alpha(ThemeBackend.red, 0.16)
                iconTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalIconGlyphColor(wallpaperTabRoot.brutalCoral) : ThemeBackend.red
                baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
                hoverColor: wallpaperTabRoot.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
                borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.subtleBorder(0.06)
                borderWidth: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalBorder : 1
                cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(9) : rootObj.s(12)
                onLightBackground: wallpaperTabRoot.isBrutal
                title: "Pause live wallpaper when app is open"
                description: "Tap several buttons — wallpaper pauses when any selected condition matches"
                searchKeywords: "wallpaper hide pause freeze live video fullscreen game performance app count"

                component RuleButton: Button {
                    id: rb
                    property string rule: ""
                    property string textLabel: ""
                    property bool active: false
                    property real fontPx: 10
                    background: Rectangle {
                        radius: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.rootObj.s(7) : ThemeBackend.borderRadius
                        color: rb.active
                            ? (wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalYellow : ThemeBackend.mauve)
                            : (wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCream : ThemeBackend.surface0)
                        border.color: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.surface1
                        border.width: wallpaperTabRoot.isBrutal ? Math.max(1.5, Math.round(wallpaperTabRoot.rootObj.s(1.6))) : 1
                    }
                    contentItem: Text {
                        text: rb.textLabel
                        color: rb.active
                            ? (wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.crust)
                            : (wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: rb.fontPx
                        font.weight: (rb.active || wallpaperTabRoot.isBrutal) ? Font.Bold : Font.Normal
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                property var rules: {
                    const saved = Config.getSetting("wallpaper.pauseRules", []);
                    if (Array.isArray(saved) && saved.length > 0) return saved.slice();
                    const mode = String(Config.getSetting("wallpaper.pauseMode", ""));
                    if (mode === "fullscreen") return ["fullscreen"];
                    if (mode === "covering") return ["covering"];
                    if (mode === "appCount") return ["app:" + Number(Config.getSetting("wallpaper.pauseAppCount", 2))];
                    if (mode === "fullscreenCount") return ["full:" + Number(Config.getSetting("wallpaper.pauseAppCount", 2))];
                    return Config.getSetting("wallpaper.hideInFullscreen", false) ? ["fullscreen"] : [];
                }

                function hasRule(r) { return pauseRow.rules.indexOf(r) >= 0; }
                function toggleRule(r) {
                    const arr = pauseRow.rules.slice();
                    const i = arr.indexOf(r);
                    if (i >= 0) arr.splice(i, 1); else arr.push(r);
                    pauseRow.rules = arr;
                    Config.setSetting("wallpaper.pauseRules", arr);
                    Config.setSetting("wallpaper.hideInFullscreen", arr.length > 0);
                    if (arr.length === 0) Config.setSetting("wallpaper.pauseMode", "never");
                }
                function clearRules() {
                    pauseRow.rules = [];
                    Config.setSetting("wallpaper.pauseRules", []);
                    Config.setSetting("wallpaper.hideInFullscreen", false);
                    Config.setSetting("wallpaper.pauseMode", "never");
                }

                bottomContent: ColumnLayout {
                    Layout.fillWidth: true
                    spacing: pauseRow.s(8)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: pauseRow.s(6)
                        RuleButton {
                            textLabel: "Never"
                            active: pauseRow.rules.length === 0
                            fontPx: pauseRow.s(11)
                            Layout.fillWidth: true
                            Layout.preferredHeight: pauseRow.s(30)
                            onClicked: pauseRow.clearRules()
                        }
                        RuleButton {
                            rule: "fullscreen"
                            textLabel: "Fullscreen"
                            active: pauseRow.hasRule("fullscreen")
                            fontPx: pauseRow.s(11)
                            Layout.fillWidth: true
                            Layout.preferredHeight: pauseRow.s(30)
                            onClicked: pauseRow.toggleRule("fullscreen")
                        }
                        RuleButton {
                            rule: "covering"
                            textLabel: "Covering window"
                            active: pauseRow.hasRule("covering")
                            fontPx: pauseRow.s(11)
                            Layout.fillWidth: true
                            Layout.preferredHeight: pauseRow.s(30)
                            onClicked: pauseRow.toggleRule("covering")
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: pauseRow.s(6)

                        Text {
                            text: "Apps open:"
                            color: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: pauseRow.s(10.5)
                            font.weight: wallpaperTabRoot.isBrutal ? Font.Bold : Font.Normal
                            height: pauseRow.s(28)
                            verticalAlignment: Text.AlignVCenter
                        }
                        Repeater {
                            model: [1, 2, 3, 4, 5]
                            delegate: RuleButton {
                                rule: "app:" + modelData
                                textLabel: String(modelData)
                                active: pauseRow.hasRule(rule)
                                fontPx: pauseRow.s(10.5)
                                implicitWidth: pauseRow.s(34)
                                implicitHeight: pauseRow.s(28)
                                onClicked: pauseRow.toggleRule(rule)
                            }
                        }

                        Item { width: pauseRow.s(12); height: pauseRow.s(28) }

                        Text {
                            text: "Fullscreen apps:"
                            color: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: pauseRow.s(10.5)
                            font.weight: wallpaperTabRoot.isBrutal ? Font.Bold : Font.Normal
                            height: pauseRow.s(28)
                            verticalAlignment: Text.AlignVCenter
                        }
                        Repeater {
                            model: [1, 2, 3, 4, 5]
                            delegate: RuleButton {
                                rule: "full:" + modelData
                                textLabel: modelData + "F"
                                active: pauseRow.hasRule(rule)
                                fontPx: pauseRow.s(10.5)
                                implicitWidth: pauseRow.s(38)
                                implicitHeight: pauseRow.s(28)
                                onClicked: pauseRow.toggleRule(rule)
                            }
                        }
                    }
                }
            }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_glyphs_shader"
                icon: "󰝘"
                iconAccentColor: wallpaperTabRoot.isBrutal ? Qt.alpha(wallpaperTabRoot.brutalPurple, 0.28) : Qt.alpha(ThemeBackend.mauve, 0.16)
                iconTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalIconGlyphColor(wallpaperTabRoot.brutalPurple) : ThemeBackend.mauve
                baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
                hoverColor: wallpaperTabRoot.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
                borderColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.subtleBorder(0.06)
                borderWidth: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalBorder : 1
                cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(9) : rootObj.s(12)
                onLightBackground: wallpaperTabRoot.isBrutal
                title: "Draw the wallpaper as glyphs"
                description: "Pictures, GIFs and videos are redrawn as glowing characters"
                searchKeywords: "wallpaper glyphs matrix hacker shader dots ascii"

                Switch {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    height: rootObj.s(30)
                    horizontalPadding: rootObj.s(12)
                    options: ["Off", "On"]
                    currentIndex: Wallpaper.glyphsMode ? 1 : 0
                    cornerRadius: wallpaperTabRoot.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    baseColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalCream : ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalTeal : ThemeBackend.mauve
                    textColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInkSub : ThemeBackend.subtext0
                    activeTextColor: wallpaperTabRoot.isBrutal ? wallpaperTabRoot.brutalInk : ThemeBackend.crust
                    onValueChanged: function(index) {
                        let want = index === 1;
                        if (want !== Wallpaper.glyphsMode) Wallpaper.toggleGlyphsMode();
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                clip: true
                readonly property bool isOpen: Wallpaper.glyphsMode
                readonly property real targetH: (isOpen && glyphsLoader.item) ? glyphsLoader.item.implicitHeight : 0
                Layout.preferredHeight: targetH
                visible: Layout.preferredHeight > 0.5 || isOpen
                opacity: isOpen ? 1.0 : 0.0

                Behavior on Layout.preferredHeight {
                    NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                Loader {
                    id: glyphsLoader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    active: Wallpaper.glyphsMode || parent.Layout.preferredHeight > 0.5
                    sourceComponent: GlyphArtSettings {
                        rootObj: wallpaperTabRoot
                    }
                }
            }

            Loader {
                Layout.fillWidth: true
                active: wallpaperTabRoot.deferredStage >= 1
                sourceComponent: TransitionModeRow { tab: wallpaperTabRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: wallpaperTabRoot.deferredStage >= 2
                sourceComponent: TransitionEffectsSection { tab: wallpaperTabRoot }
            }
        }
    }
}