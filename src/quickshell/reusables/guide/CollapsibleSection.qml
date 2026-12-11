import QtQuick
import QtQuick.Layouts
import "../../"

Item {
    id: root
    Layout.fillWidth: true
    clip: true

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void root.brutalCfgRev;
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
    readonly property int brutalBorder: Math.max(2, Math.round(root.width > 0 ? (root.width * 0.002 + 1.5) : 2))

    property bool open: true
    property var row: null

    onRowChanged: _syncBrutalRow()
    onIsBrutalChanged: _syncBrutalRow()

    function _syncBrutalRow() {
        if (!row) return;
        if (row.onLightBackground !== undefined) {
            row.onLightBackground = root.isBrutal;
        }
        if (root.isBrutal) {
            if (row.borderColor !== undefined) row.borderColor = root.brutalInk;
            if (row.borderWidth !== undefined) row.borderWidth = Math.max(1.5, Math.round(root.brutalBorder * 0.8));
        }
    }

    property real openProgress: open ? 1 : 0
    visible: openProgress > 0.001
    implicitHeight: (row ? row.implicitHeight : 0) * openProgress

    Behavior on openProgress {
        NumberAnimation { duration: 250; easing.type: Easing.InOutCubic }
    }
}