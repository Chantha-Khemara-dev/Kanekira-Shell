import QtQuick
import "."

Item {
    id: root
    property bool loading: true
    property real implicitSize: 36

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    Rectangle {
        anchors.centerIn: parent
        width: root.implicitSize
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 3
        border.color: Appearance.colors.colPrimary
        opacity: 0.25
    }

    Rectangle {
        anchors.centerIn: parent
        width: root.implicitSize
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 3
        border.color: Appearance.colors.colPrimary
    }

    RotationAnimation on rotation {
        running: root.loading && root.visible
        loops: Animation.Infinite
        from: 0
        to: 360
        duration: 900
    }
}
