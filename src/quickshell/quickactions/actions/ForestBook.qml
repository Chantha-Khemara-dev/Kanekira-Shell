import QtQuick
import QtQuick.Controls
import Quickshell

Item {
    id: root

    property int requestedLayoutTemplate: 1
    property var interceptedShortcuts: []
    readonly property bool hasInputFocus: false

    function unfocusInputs() {}

    Rectangle {
        anchors.centerIn: parent
        width: 104; height: 104; radius: 52
        color: Qt.rgba(0.95, 0.89, 0.78, 0.14)
        border.color: "#ECD86F"
        border.width: 2

        Text {
            anchors.centerIn: parent
            text: "󰂺"
            font.pixelSize: 42
            color: "#F2E2D2"
        }

        Text {
            anchors.top: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.topMargin: 10
            text: "Forest Book"
            font.family: "Patrick Hand"
            font.bold: true
            font.pixelSize: 16
            color: "#F2E2D2"
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached([
                "bash", "-c",
                "quickshell ipc --path \"$1\" call forestNotebook toggleAt \"$2\"",
                "_",
                Qt.resolvedUrl("../../Shell.qml").toString().replace("file://", ""),
                (typeof activeEdge !== "undefined" && activeEdge ? activeEdge : "left")
            ])
        }
    }
}
