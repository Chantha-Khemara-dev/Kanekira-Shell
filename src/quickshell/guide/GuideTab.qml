import QtQuick
import "../"

Item {
    id: guideTabRoot
    required property var rootObj
    required property int tabIndex
    property int subTabIndex: -1

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { guideTabRoot.brutalCfgRev++; }
        function onSettingsLoaded() { guideTabRoot.brutalCfgRev++; }
        function onRawSettingsChanged() { guideTabRoot.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void guideTabRoot.brutalCfgRev;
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
        if (!col) return guideTabRoot.brutalInk;
        return Qt.darker(col, 1.55);
    }

    readonly property bool isCurrent: rootObj.currentTab === tabIndex && (subTabIndex < 0 || rootObj.currentSubTab === subTabIndex)

    property bool revealed: visible

    anchors.fill: parent
    visible: isCurrent
    opacity: revealed ? 1.0 : 0.0

    Behavior on opacity { NumberAnimation { duration: 150 } }

    property int deferredStages: 0
    property int deferredStage: 0
    property int deferredInterval: 16
    readonly property bool deferredBuilding: deferredStage < deferredStages
    readonly property bool buildUrgent: rootObj.pendingHighlightItem !== null || rootObj.highlightedSettingId !== ""
    property bool deferredCounted: false

    onBuildUrgentChanged: {
        if (buildUrgent) deferredStage = deferredStages;
    }

    onDeferredBuildingChanged: {
        if (!deferredBuilding && deferredCounted) {
            deferredCounted = false;
            rootObj.deferredBuilds--;
        }
    }

    Component.onCompleted: {
        if (buildUrgent) deferredStage = deferredStages;
        if (deferredBuilding) {
            deferredCounted = true;
            rootObj.deferredBuilds++;
        }
    }

    Component.onDestruction: {
        if (deferredCounted) rootObj.deferredBuilds--;
    }

    Timer {
        interval: guideTabRoot.deferredInterval
        repeat: true
        running: guideTabRoot.deferredBuilding
        onTriggered: guideTabRoot.deferredStage++
    }
}