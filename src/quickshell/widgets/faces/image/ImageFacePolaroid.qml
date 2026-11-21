import QtQuick
import QtQuick.Effects
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property real minWidth: 60
    property real minHeight: 75
    property real maxWidth: 3000
    property real maxHeight: 3000
    property real minAspect: 0.6
    property real maxAspect: 1.2
    property bool isRound: false

    property string imagePath: (typeof model !== "undefined" && model && model.wImagePath) ? model.wImagePath : (parent && parent.wImagePath ? parent.wImagePath : "")

    readonly property real padSide: Math.max(6, Math.min(width, height) * 0.065)
    readonly property real padBottom: Math.max(18, height * 0.18)

    Rectangle {
        id: frameRect
        anchors.fill: parent
        radius: Math.min(width, height) * 0.05
        color: "#f4f1ea"
        border.width: 1
        border.color: Qt.rgba(0, 0, 0, 0.14)

        Rectangle {
            id: photoArea
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.topMargin: root.padSide
            anchors.leftMargin: root.padSide
            anchors.rightMargin: root.padSide
            anchors.bottomMargin: root.padBottom
            radius: Math.max(2, frameRect.radius * 0.4)
            color: (root.imagePath === "" || srcImage.status !== Image.Ready) ? ThemeBackend.surface0 : "#1a1a1a"
            clip: true

            BoundedImage {
                id: srcImage
                anchors.fill: parent
                visible: root.imagePath !== "" && status === Image.Ready
                source: root.imagePath !== "" ? (root.imagePath.startsWith("file://") ? root.imagePath : "file://" + root.imagePath) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                smooth: true
                antialiasing: true
                allowAnimation: true
                playing: true
            }

            Text {
                anchors.centerIn: parent
                visible: root.imagePath === "" || srcImage.status !== Image.Ready
                text: "󰋩"
                font.family: ThemeBackend.iconFont
                font.pixelSize: Math.max(16, Math.min(photoArea.width, photoArea.height) * 0.35)
                color: ThemeBackend.subtext0
            }
        }
    }
}
