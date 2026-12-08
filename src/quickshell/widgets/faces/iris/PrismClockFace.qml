import QtQuick
import QtQuick.Layouts
import "../../../"

PrismCardBase {
    id: root
    minWidth: 190
    minHeight: 120
    maxWidth: 460
    maxHeight: 300

    readonly property var now: DateTime.now

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Scaler.s(18)
        spacing: Scaler.s(4)

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: Qt.formatDate(root.now, "dddd")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(12)
                font.weight: Font.Bold
                color: ThemeBackend.blue
            }
            Item { Layout.fillWidth: true }
            Text {
                text: Qt.formatDate(root.now, "dd MMM")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(12)
                color: ThemeBackend.subtext0
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(root.now, "hh:mm")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Math.max(Scaler.s(28), Math.min(Scaler.s(54), root.height * 0.36))
            font.weight: Font.Bold
            color: ThemeBackend.text
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(root.now, "AP")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(12)
            font.weight: Font.Medium
            color: ThemeBackend.subtext0
        }

        Item { Layout.fillHeight: true }
    }
}
