import QtQuick
import QtQuick.Layouts
import "../../../"

PrismCardBase {
    id: root
    minWidth: 240
    minHeight: 120
    maxWidth: 500
    maxHeight: 280

    RowLayout {
        anchors.fill: parent
        anchors.margins: Scaler.s(16)
        spacing: Scaler.s(12)

        Repeater {
            model: [
                { icon: "󰍛", label: "CPU", val: (typeof SystemInfo !== "undefined" ? Math.round(SystemInfo.cpuUsage || 0) : 0) + "%", col: ThemeBackend.blue },
                { icon: "󰘚", label: "RAM", val: (typeof SystemInfo !== "undefined" ? Math.round(SystemInfo.memPercent || 0) : 0) + "%", col: ThemeBackend.mauve },
                { icon: "󰔏", label: "Temp", val: (typeof SystemInfo !== "undefined" ? Math.round(SystemInfo.cpuTemp || 0) : 0) + "°C", col: ThemeBackend.peach }
            ]
            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: Scaler.s(4)

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: Scaler.s(20)
                    color: modelData.col
                    text: modelData.icon
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(16)
                    font.weight: Font.Bold
                    color: ThemeBackend.text
                    text: modelData.val
                }
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11)
                    color: ThemeBackend.subtext0
                    text: modelData.label
                }
            }
        }
    }
}
