pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

Item {
    id: tile

    property string glyph: ""
    property string label: ""
    property string detail: ""
    signal clicked()

    Layout.fillWidth: true
    Layout.fillHeight: true

    Rectangle {
        anchors.fill: parent
        radius: OverlayLook.roundingNormal
        color: area.containsMouse ? OverlayLook.colLayer2Hover : OverlayLook.colLayer2
        scale: area.pressed ? 0.97 : 1.0
        Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }
        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: Math.round(12 * OverlayLook.d)
            spacing: Math.round(2 * OverlayLook.d)

            MaterialIcon {
                text: tile.glyph
                iconSize: Math.round(24 * OverlayLook.d)
                fill: 1
                color: OverlayLook.colError
            }
            Item { width: 1; height: Math.round(4 * OverlayLook.d) }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: tile.label
                color: OverlayLook.colOnLayer1
                font.family: OverlayLook.fontMain
                font.pixelSize: OverlayLook.typeBody
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                visible: text.length > 0
                text: tile.detail
                color: OverlayLook.colSubtext
                font.family: OverlayLook.fontMain
                font.pixelSize: OverlayLook.typeMeta
            }
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.clicked()
    }
}
