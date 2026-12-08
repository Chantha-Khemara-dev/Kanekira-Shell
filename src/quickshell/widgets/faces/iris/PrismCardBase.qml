import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: cardBase
    anchors.fill: parent

    property bool previewMode: false
    property real surfaceOpacity: 1.0
    property real minWidth: 160
    property real minHeight: 120
    property real maxWidth: 600
    property real maxHeight: 500
    property real minAspect: 0.4
    property real maxAspect: 3.0

    property real cardRadius: Scaler.s(22)
    default property alias content: innerContainer.data

    Rectangle {
        anchors.fill: parent
        radius: cardBase.cardRadius
        color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.56 * cardBase.surfaceOpacity)
        border.width: 1
        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.14)
        clip: true

        WallpaperBlur {
            anchors.fill: parent
            radius: parent.radius
            visible: !cardBase.previewMode
            z: -1
        }

        Item {
            id: innerContainer
            anchors.fill: parent
        }
    }
}
