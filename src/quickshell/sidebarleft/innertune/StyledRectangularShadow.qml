import QtQuick

Item {
    id: root
    property Item target: null
    property real radius: 0
    property real blur: 12
    property real shadowOpacity: 0.35

    x: target ? target.x : 0
    y: target ? target.y : 0
    width: target ? target.width : 0
    height: target ? target.height : 0
    visible: target !== null

    Rectangle {
        anchors.fill: parent
        anchors.margins: -Math.max(2, root.blur * 0.25)
        radius: root.radius + 6
        color: "#000000"
        opacity: root.shadowOpacity * 0.5
    }
}
