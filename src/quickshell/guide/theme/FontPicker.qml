import QtQuick
import Quickshell
import "../../"
import "../../reusables"

FilePicker {
    id: fontPickerRoot

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { fontPickerRoot.brutalCfgRev++; }
        function onSettingsLoaded() { fontPickerRoot.brutalCfgRev++; }
        function onRawSettingsChanged() { fontPickerRoot.brutalCfgRev++; }
    }

    readonly property bool brutalUi: {
        void fontPickerRoot.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    titleText: typeof I18n !== "undefined" ? I18n.t("guide.font_picker.title") : "Select a font"
    nameFilters: ["*.ttf", "*.otf", "*.ttc", "*.woff", "*.woff2"]
    showPreview: false
    preferredWidth: s(840)
    preferredHeight: s(540)

    places: [
        { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.home") : "Home", icon: "󰋜", path: "file://" + (Quickshell.env("HOME") || "") },
        { name: typeof I18n !== "undefined" ? I18n.t("guide.file_picker.places.downloads") : "Downloads", icon: "󰇚", path: "file://" + (Quickshell.env("HOME") || "") + "/Downloads" },
        { name: typeof I18n !== "undefined" ? I18n.t("guide.font_picker.places.user_fonts") : "User Fonts", icon: "󰆉", path: "file://" + (Quickshell.env("HOME") || "") + "/.local/share/fonts" },
    ]

    signal fontSelected(string filePath, string fileName)

    onFileSelected: function(filePath, fileName) {
        fontPickerRoot.fontSelected(filePath, fileName);
    }

    function openPicker() {
        openWithOptionalPath("");
    }
}