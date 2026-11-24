import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell.Io
import "../../"
import "../../reusables"

WallpaperTabState {
    id: wallpaperTabRoot
    deferredStages: 2

    property alias wpDirDropdown: wallpaperDirRow.wpDirDropdown

    onVisibleChanged: {
        if (!visible && wpDirDropdown.isOpen) wpDirDropdown.closePopup();
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(4)
        contentHeight: wallpaperCol.implicitHeight + rootObj.s(16)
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
                color: ThemeBackend.surface2
            }
        }

        ColumnLayout {
            id: wallpaperCol
            width: parent.width - (parent.contentHeight > parent.height ? rootObj.s(6) : 0)
            spacing: rootObj.s(6)

            WallpaperPreview { tab: wallpaperTabRoot }

            WallpaperDirRow { id: wallpaperDirRow; tab: wallpaperTabRoot }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_picker_ui_position"
                icon: "󰕰"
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
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    buttonColor: ThemeBackend.surface1
                    buttonTextColor: ThemeBackend.text
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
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

            property int _gridAnimIdx: 0
            readonly property var _gridAnimIds: ["snake", "normal_v", "normal_h", "zflow", "spiral", "vertical", "diagonal", "cascade", "wave", "zoom"]
            readonly property var _gridAnimLabels: ["Snake", "Normal V", "Normal H", "Z-Flow", "Spiral", "Columns", "Diagonal", "Cascade", "Bounce", "Zoom Pop"]

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_picker_view_mode"
                icon: "󰚗"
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
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.subtext0
                    activeTextColor: ThemeBackend.crust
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
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.subtext0
                    activeTextColor: ThemeBackend.crust
                    onValueChanged: function(index) {
                        tabBarPosStore.setText((index === 1 ? "bottom" : "top") + "\n");
                    }
                }
            }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_grid_anim_style"
                icon: "󰓡"
                title: "Grid scroll animation"
                description: "Animation pattern when scrolling the 5x4 Grid wallpaper view (10 styles)"
                searchKeywords: "wallpaper grid animation snake zflow spiral normal bounce zoom"

                ClickButton {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    height: rootObj.s(30)
                    horizontalPadding: rootObj.s(14)
                    cornerRadius: ThemeBackend.borderRadius
                    buttonText: wallpaperTabRoot._gridAnimLabels[wallpaperTabRoot._gridAnimIdx] + " (" + (wallpaperTabRoot._gridAnimIdx + 1) + "/10)"
                    textFontSize: rootObj.s(11)
                    accentColor: ThemeBackend.surface1
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: ThemeBackend.text
                    onClicked: {
                        let next = (wallpaperTabRoot._gridAnimIdx + 1) % wallpaperTabRoot._gridAnimIds.length;
                        wallpaperTabRoot._gridAnimIdx = next;
                        tabGridAnimStore.setText(wallpaperTabRoot._gridAnimIds[next] + "\n");
                    }
                }
            }

            SettingsRow {
                rootObj: wallpaperTabRoot
                settingId: "wallpaper_glyphs_shader"
                icon: "󰝘"
                title: "Draw the wallpaper as glyphs"
                description: "Pictures, GIFs and videos are redrawn as glowing characters"
                searchKeywords: "wallpaper glyphs matrix hacker shader dots ascii"

                Switch {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    height: rootObj.s(30)
                    horizontalPadding: rootObj.s(12)
                    options: ["Off", "On"]
                    currentIndex: Wallpaper.glyphsMode ? 1 : 0
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.elementOpacity
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.subtext0
                    activeTextColor: ThemeBackend.crust
                    onValueChanged: function(index) {
                        let want = index === 1;
                        if (want !== Wallpaper.glyphsMode) Wallpaper.toggleGlyphsMode();
                    }
                }
            }

            Loader {
                Layout.fillWidth: true
                active: Wallpaper.glyphsMode
                visible: active
                sourceComponent: GlyphArtSettings {
                    rootObj: wallpaperTabRoot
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
