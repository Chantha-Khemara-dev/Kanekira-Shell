import QtQuick
import QtQuick.Layouts
import "../../"

Loader {
    id: delegateLoader
    required property var tab
    required property var modelData
    required property int index
    readonly property var rootObj: tab ? tab.rootObj : null
    property var themeData: modelData
    property int itemIndex: index
    readonly property bool isDiv: Boolean(modelData && modelData.isDivider === true)

    readonly property bool isBrutal: Boolean(delegateLoader.tab && delegateLoader.tab.brutalUi)
    readonly property color brutalInk: (delegateLoader.tab && delegateLoader.tab.brutalInk) ? delegateLoader.tab.brutalInk : "#141417"
    readonly property int brutalBorder: (delegateLoader.tab && delegateLoader.tab.brutalBorder)
        ? delegateLoader.tab.brutalBorder
        : Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    active: isDiv || (delegateLoader.tab ? itemIndex < delegateLoader.tab.revealedCount : true)
    asynchronous: false
    sourceComponent: isDiv ? dividerComp : tileComp

    Layout.columnSpan: isDiv ? 3 : 1
    Layout.fillWidth: true
    Layout.preferredWidth: isDiv ? (delegateLoader.tab ? delegateLoader.tab.gridAvailableWidth : 0) : (delegateLoader.tab ? delegateLoader.tab.tileWidth : 120)
    Layout.minimumWidth: isDiv ? 0 : (delegateLoader.tab ? delegateLoader.tab.tileWidth : 120)
    Layout.preferredHeight: isDiv ? (rootObj ? rootObj.s(17) : 17) : (rootObj ? rootObj.s(44) : 44)
    Layout.alignment: Qt.AlignLeft | Qt.AlignTop

    Component {
        id: dividerComp
        Item {
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: delegateLoader.isBrutal ? delegateLoader.brutalBorder : 1
                radius: delegateLoader.isBrutal ? Math.round(height / 2) : 0
                color: delegateLoader.isBrutal ? delegateLoader.brutalInk : Qt.alpha(ThemeBackend.surface1, 0.4)
            }
        }
    }

    Component {
        id: tileComp
        ThemePresetTile {
            tab: delegateLoader.tab
            modelData: delegateLoader.themeData
            itemIndex: delegateLoader.itemIndex
        }
    }
}