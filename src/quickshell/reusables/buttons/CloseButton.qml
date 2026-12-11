import QtQuick
import "../../"
import "../"

IconButton {
    id: root

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    readonly property bool brutalUi: {
        void root.brutalCfgRev;
        if (typeof Config === "undefined" || !Config) return false;
        var opts = Config.options;
        var raw;
        if (opts) {
            var gVal = (opts.general && opts.general.brutalUi !== undefined) ? opts.general.brutalUi : undefined;
            var tVal = (opts.theme && opts.theme.brutalUi !== undefined) ? opts.theme.brutalUi : undefined;
            raw = (gVal !== undefined) ? gVal : tVal;
        }
        if (raw === undefined && typeof Config.getSetting === "function") {
            var gen = Config.getSetting("general", {}) || {};
            var thm = Config.getSetting("theme", {}) || {};
            raw = (gen.brutalUi !== undefined) ? gen.brutalUi : thm.brutalUi;
        }
        if (typeof raw === "function") {
            try { raw = raw(); } catch (e) { raw = false; }
        }
        return Boolean(raw);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalCoral: "#ff6b6b"

    size: 28
    cornerRadius: 8
    iconFontSize: 9
    buttonIcon: "󰅖"
    accentColor: root.brutalUi ? root.brutalCoral : ThemeBackend.surface0
    textColor: root.brutalUi ? root.brutalInk : ThemeBackend.text
}