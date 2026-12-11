import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsRow {
    id: row
    required property var tab
    property alias wpDirDropdown: wpDirDropdown

    readonly property bool isBrutal: {
        if (row.tab && row.tab.isBrutal !== undefined) return Boolean(row.tab.isBrutal);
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
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    rootObj: row.tab.rootObj
    settingId: "wallpaper_dir"
    icon: "󰸉"
    iconAccentColor: row.isBrutal ? Qt.alpha(row.brutalTeal, 0.28) : Qt.alpha(ThemeBackend.teal, 0.16)
    iconTextColor: row.isBrutal ? Qt.darker(row.brutalTeal, 1.55) : ThemeBackend.teal
    baseColor: row.isBrutal ? row.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
    hoverColor: row.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
    borderColor: row.isBrutal ? row.brutalInk : ThemeBackend.subtleBorder(0.06)
    borderWidth: row.isBrutal ? row.brutalBorder : 1
    cornerRadius: row.isBrutal ? rootObj.s(9) : rootObj.s(12)
    onLightBackground: row.isBrutal
    title: I18n.t("guide.theme.wallpaper.title") || "Wallpaper Directory"
    description: I18n.t("guide.theme.wallpaper.desc") || "Directory to search for wallpapers"
    searchKeywords: "wallpaper directory folder path pictures wallpapers"

    IconButton {
        Layout.preferredWidth: rootObj.s(32)
        Layout.preferredHeight: rootObj.s(32)
        Layout.alignment: Qt.AlignVCenter
        cornerRadius: row.isBrutal ? rootObj.s(7) : rootObj.s(6)
        buttonIcon: "󰉋"
        iconFontSize: rootObj.s(14)
        accentColor: row.isBrutal ? row.brutalYellow : ThemeBackend.surface0
        textColor: row.isBrutal
            ? row.brutalInk
            : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2)
        onClicked: {
            if (row.tab.currentWallpaperDir && row.tab.currentWallpaperDir !== "") {
                let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };
                Quickshell.execDetached(["bash", "-c", "mkdir -p \"" + escapeBash(row.tab.currentWallpaperDir) + "\" && xdg-open \"" + escapeBash(row.tab.currentWallpaperDir) + "\""]);
            }
        }
    }

    Dropdown {
        id: wpDirDropdown
        Layout.preferredWidth: rootObj.s(260)
        Layout.preferredHeight: rootObj.s(32)
        Layout.alignment: Qt.AlignVCenter
        options: row.tab.availableWallpaperDirs
        isPathSelector: true
        fuzzySearch: true
        currentIndex: options.indexOf(row.tab.currentWallpaperDir) >= 0 ? options.indexOf(row.tab.currentWallpaperDir) : 0
        placeholderText: I18n.t("guide.theme.wallpaper.select_dir") || "Select directory..."
        fontFamily: ThemeBackend.fontFamily
        accentColor: row.isBrutal ? row.brutalPurple : ThemeBackend.mauve
        baseColor: row.isBrutal ? row.brutalCream : ThemeBackend.surface0
        hoverColor: row.isBrutal ? row.brutalCreamAlt : ThemeBackend.surface1
        dropdownColor: row.isBrutal ? row.brutalCream : ThemeBackend.surface0
        borderColor: row.isBrutal ? row.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
        textColor: row.isBrutal ? row.brutalInk : ThemeBackend.text
        activeTextColor: row.isBrutal ? row.brutalInk : ThemeBackend.crust
        cornerRadius: row.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
        fontPixelSize: rootObj.s(11)
        onValueChanged: function(index, value) {
            row.tab.currentWallpaperDir = value;
            row.tab.updateWallpaperDirSetting();
        }
        onSelected: function(index, value) {
            row.tab.currentWallpaperDir = value;
            row.tab.updateWallpaperDirSetting();
        }
        onClicked: {
            row.tab.wallpaperDirScanner.running = false;
            row.tab.wallpaperDirScanner.running = true;
        }
    }
}