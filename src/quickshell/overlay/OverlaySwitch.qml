pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root

    property bool checked: false
    property string name: ""
    signal toggled()

    implicitWidth: Math.round(42 * OverlayLook.d)
    implicitHeight: Math.round(24 * OverlayLook.d)

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? OverlayLook.colPrimary : OverlayLook.colLayer2
        border.width: root.checked ? 0 : 1
        border.color: OverlayLook.colHairline
        Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }

        Rectangle {
            readonly property real pad: 3
            width: parent.height - pad * 2
            height: width
            radius: width / 2
            y: pad
            x: root.checked ? parent.width - width - pad : pad
            color: root.checked ? OverlayLook.colOnPrimary : OverlayLook.colSubtext
            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: answer.restart()
    }

    Timer {
        id: answer
        interval: 0
        onTriggered: root.toggled()
    }
}
