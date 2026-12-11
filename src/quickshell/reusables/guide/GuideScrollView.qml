import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Flickable {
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
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    property var rootObj: null
    property var _owningTab: null

    readonly property var effectiveRootObj: {
        if (rootObj) return rootObj;
        let p = root.parent;
        while (p) {
            if (p.rootObj) return p.rootObj;
            if (p.isGuidePopup) return p;
            p = p.parent;
        }
        return null;
    }

    function s(val) {
        let dummy = effectiveRootObj;
        return (dummy && typeof dummy.s === "function") ? dummy.s(val) : Scaler.s(val);
    }

    function _registerPrimaryFlickable() {
        let p = root.parent;
        while (p) {
            if (p.isGuideTab) {
                if (p.primaryFlickable !== undefined) {
                    p.primaryFlickable = root;
                    root._owningTab = p;
                }
                break;
            }
            p = p.parent;
        }
    }

    Component.onCompleted: _registerPrimaryFlickable()
    Component.onDestruction: {
        if (root._owningTab && root._owningTab.primaryFlickable === root) {
            root._owningTab.primaryFlickable = null;
        }
        root._owningTab = null;
    }

    property real edgeMargin: root.s(8)
    property real bottomEdgeMargin: root.s(4)
    property real spacing: root.isBrutal ? root.s(8) : root.s(6)
    property real topPadding: 0
    property real bottomPadding: root.s(16)
    property real leftPadding: 0
    property real rightPadding: 0
    property bool backgroundClickable: false

    readonly property alias contentColumn: contentCol
    default property alias content: contentCol.data

    signal backgroundClicked()

    anchors.fill: parent
    anchors.topMargin: root.edgeMargin
    anchors.leftMargin: 0
    anchors.rightMargin: 0
    anchors.bottomMargin: root.bottomEdgeMargin

    contentWidth: width
    contentHeight: contentCol.implicitHeight + root.topPadding + root.bottomPadding
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    HoverHandler {
        id: scrollHover
    }

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AlwaysOff
    }

    MouseArea {
        width: Math.max(root.width, root.contentWidth)
        height: Math.max(root.height, root.contentHeight)
        z: -1
        visible: root.backgroundClickable
        enabled: root.backgroundClickable
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.backgroundClicked()
    }

    ColumnLayout {
        id: contentCol
        x: root.edgeMargin + root.leftPadding
        y: root.topPadding
        width: Math.max(0, root.width - root.edgeMargin * 2 - root.leftPadding - root.rightPadding)
        spacing: root.spacing
    }
}