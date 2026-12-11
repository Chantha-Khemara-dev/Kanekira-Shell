import QtQuick
import "../"
import "../../"

SettingsRow {
    id: root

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
    readonly property int brutalBorder: Math.max(2, Math.round(root.s(2)))

    onLightBackground: root.isBrutal
    borderColor: root.isBrutal ? root.brutalInk : ThemeBackend.subtleBorder(0.06)
    borderWidth: root.isBrutal ? root.brutalBorder : 1

    property bool tempVisible: false
    property bool revealWhenClosed: false
    property bool pinToParent: true

    anchors.top: pinToParent ? parent.top : undefined
    anchors.left: pinToParent ? parent.left : undefined
    anchors.right: pinToParent ? parent.right : undefined

    function checkHighlight() {
        let r = effectiveRootObj;
        if (!r) return;
        if (r.highlightToken === handledHighlightToken) return;
        if (r.highlightedSettingId && (r.highlightedSettingId === effectiveSettingId || r.highlightedSettingId === settingId)) {
            handledHighlightToken = r.highlightToken;
            r.highlightedSettingId = "";
            if (revealWhenClosed) {
                tempVisible = true;
                collapseTimer.restart();
            }
            highlightDelayTimer.restart();
        }
    }

    Timer {
        id: collapseTimer
        interval: 2800
        repeat: false
        onTriggered: root.tempVisible = false
    }
}