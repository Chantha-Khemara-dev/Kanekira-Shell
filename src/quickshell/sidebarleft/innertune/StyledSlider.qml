import QtQuick
import QtQuick.Controls
import "."

Slider {
    id: root
    property var stopIndicatorValues: []

    implicitHeight: 28

    background: Rectangle {
        x: 0
        y: (root.height - height) / 2
        width: root.width
        height: 4
        radius: 2
        color: Appearance.colors.colSurfaceContainerHigh

        Rectangle {
            width: root.visualPosition * parent.width
            height: parent.height
            radius: 2
            color: Appearance.colors.colPrimary
        }
    }

    handle: Rectangle {
        x: root.visualPosition * (root.width - width)
        y: (root.height - height) / 2
        width: 14
        height: 14
        radius: 7
        color: Appearance.colors.colPrimary
    }
}
