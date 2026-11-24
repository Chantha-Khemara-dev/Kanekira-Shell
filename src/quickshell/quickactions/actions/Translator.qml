import QtQuick
import "../../reusables"
import "../../"

// QuickActions tab: same translator UI as the sidebar Translate tab.
// Like every QuickActions module it must counter-rotate the panel content
// depending on the screen edge the floating sidebar is attached to.
Item {
    id: root

    property int requestedLayoutTemplate: 1
    property bool isActiveTab: typeof isCurrentTarget !== "undefined" ? isCurrentTarget : true
    property string nerdFont: ThemeBackend.iconFont
    property string safeActiveEdge: typeof activeEdge !== "undefined" ? activeEdge : "left"
    property var interceptedShortcuts: []
    property bool hasInputFocus: false

    function s(val) {
        return typeof scaleFunc === "function" ? scaleFunc(val) : val;
    }

    property real baseW: s(490)
    property real baseL: s(450)

    property real preferredWidth: (root.safeActiveEdge === "bottom" || root.safeActiveEdge === "top") ? baseL : baseW
    property real preferredExtraLength: (root.safeActiveEdge === "bottom" || root.safeActiveEdge === "top") ? baseW : baseL

    property real counterRotation: {
        if (root.safeActiveEdge === "right") return 180;
        if (root.safeActiveEdge === "bottom") return 90;
        if (root.safeActiveEdge === "top") return -90;
        return 0;
    }

    function unfocusInputs() {
        let item = translatorLoader.item;
        if (item && typeof item.unfocusInputs === "function") item.unfocusInputs();
    }

    Item {
        anchors.centerIn: parent
        width: (root.counterRotation % 180 !== 0) ? parent.height : parent.width
        height: (root.counterRotation % 180 !== 0) ? parent.width : parent.height
        rotation: root.counterRotation
        clip: true

        Loader {
            id: translatorLoader
            anchors.fill: parent
            source: "../../sidebarleft/SidebarTranslatorTab.qml"
        }
    }
}
