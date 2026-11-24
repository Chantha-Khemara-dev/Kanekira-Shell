pragma ComponentBehavior: Bound
import QtQuick

Text {
    id: root

    property real iconSize: 18
    property int fill: 0
    property bool animateFill: false
    property real currentFill: root.fill

    Behavior on currentFill {
        enabled: root.animateFill
        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
    }

    font.family: "Material Symbols Rounded"
    font.pixelSize: Math.round(root.iconSize)
    font.variableAxes: ({
        "FILL": root.currentFill,
        "wght": 400,
        "GRAD": 0,
        "opsz": 24
    })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
