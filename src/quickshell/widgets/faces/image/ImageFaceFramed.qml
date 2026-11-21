import QtQuick
import QtQuick.Effects
import "../../../reusables"
import "../../../"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property real minWidth: 40
    property real minHeight: 40
    property real maxWidth: 3000
    property real maxHeight: 3000
    property real minAspect: 0.2
    property real maxAspect: 5.0
    property bool isRound: false

    property string imagePath: (typeof model !== "undefined" && model && model.wImagePath) ? model.wImagePath : (parent && parent.wImagePath ? parent.wImagePath : "")

    readonly property real borderPad: Math.max(4, Math.min(width, height) * 0.04)

    Rectangle {
        anchors.fill: parent
        radius: Math.min(width, height) * 0.12
        color: ThemeBackend.crust
        border.width: Math.max(2, root.borderPad * 0.65)
        border.color: ThemeBackend.mauve

        Item {
            id: innerArea
            anchors.fill: parent
            anchors.margins: root.borderPad

            Item {
                id: maskContainer
                anchors.fill: parent
                visible: false
                layer.enabled: true
                layer.smooth: true
                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(4, Math.min(width, height) * 0.10)
                    color: "white"
                }
            }

            Item {
                anchors.fill: parent
                visible: root.imagePath !== "" && srcImage.status === Image.Ready
                layer.enabled: true
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: maskContainer
                    autoPaddingEnabled: false
                }

                BoundedImage {
                    id: srcImage
                    anchors.fill: parent
                    source: root.imagePath !== "" ? (root.imagePath.startsWith("file://") ? root.imagePath : "file://" + root.imagePath) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: true
                    smooth: true
                    antialiasing: true
                    allowAnimation: true
                    playing: true
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.imagePath === "" || srcImage.status !== Image.Ready
                text: "󰋩"
                font.family: ThemeBackend.iconFont
                font.pixelSize: Math.max(16, Math.min(innerArea.width, innerArea.height) * 0.35)
                color: ThemeBackend.subtext0
            }
        }
    }
}
