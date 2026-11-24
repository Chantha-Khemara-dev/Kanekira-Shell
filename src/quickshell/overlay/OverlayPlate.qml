pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables/display"

Item {
    id: root

    property real radius: OverlayLook.plateRadius
    property real fillOpacity: 1
    property bool shadow: true
    property real screenX: 0
    property real screenY: 0

    visible: root.fillOpacity > 0.005

    Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        visible: root.shadow && root.fillOpacity > 0.05
        radius: root.radius + 1
        color: "transparent"
        border.width: 2
        border.color: OverlayLook.alpha("#000000", 0.25 * root.fillOpacity)
    }

    Rectangle {
        id: surface
        anchors.fill: parent
        radius: root.radius
        clip: true
        color: OverlayLook.alpha(OverlayLook.colMantle, 0.92 * root.fillOpacity)
        border.width: 1
        border.color: OverlayLook.alpha(OverlayLook.colOnLayer1, 0.11 * Math.min(1, root.fillOpacity * 1.3))

        WallpaperBlur {
            anchors.fill: parent
            z: -1
            radius: root.radius
            surfaceEnabled: root.fillOpacity > 0.05 && ThemeBackend.glassActive
            fillAlpha: root.fillOpacity
        }
    }
}
