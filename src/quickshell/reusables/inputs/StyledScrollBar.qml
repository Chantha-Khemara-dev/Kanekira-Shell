import QtQuick
import QtQuick.Controls
import "../../"

ScrollBar {
    id: root

    property var rootObj: null
    function s(val) {
        return (rootObj && typeof rootObj.s === "function") ? rootObj.s(val) : Scaler.s(val);
    }

    property real barWidth: s(4)
    property color barColor: ThemeBackend.surface2
    property bool hoveredActive: false

    readonly property bool brutalUi: ThemeBackend.brutalUi

    active: hoveredActive || (parent !== null && (parent.moving === true || parent.movingVertically === true || parent.movingHorizontally === true))
    width: orientation === Qt.Vertical ? (barWidth + leftPadding + rightPadding) : undefined
    height: orientation === Qt.Horizontal ? (barWidth + topPadding + bottomPadding) : undefined
    policy: ScrollBar.AsNeeded

    background: Rectangle {
        visible: root.brutalUi
        implicitWidth: root.barWidth + 4
        implicitHeight: root.barWidth + 4
        radius: width / 2
        color: ThemeBackend.brutalCreamAlt
        border.width: 1
        border.color: ThemeBackend.brutalInk
    }

    contentItem: Rectangle {
        implicitWidth: root.barWidth
        implicitHeight: root.barWidth
        radius: root.barWidth / 2
        color: root.brutalUi ? ((root.pressed || root.hovered) ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : root.barColor
    }
}
