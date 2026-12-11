import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

PrismCardBase {
    id: root
    minWidth: 240
    minHeight: 120
    maxWidth: 500
    maxHeight: 280

    // Look tab "Flip": swap label/icon top <-> bottom (custom prop).
    property bool flipVertical: false

    SubscriptionGate {
        target: SysData
        wanted: root.visible && !root.previewMode
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Scaler.s(16)
        spacing: Scaler.s(12)

        Repeater {
            model: [
                { icon: "󰍛", label: "CPU", val: root.previewMode ? "32%" : (typeof SysData !== "undefined" ? Math.round(SysData.cpu || 0) + "%" : "0%"), col: ThemeBackend.blue },
                { icon: "󰘚", label: "RAM", val: root.previewMode ? "54%" : (typeof SysData !== "undefined" ? Math.round(SysData.ramPercent || 0) + "%" : "0%"), col: ThemeBackend.mauve },
                { icon: "󰔏", label: "Temp", val: root.previewMode ? "48°C" : (typeof SysData !== "undefined" ? Math.round(SysData.temp || 0) + "°C" : "0°C"), col: ThemeBackend.peach }
            ]
            delegate: ColumnLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: Scaler.s(4)

                Text {
                    visible: root.flipVertical
                    Layout.alignment: Qt.AlignHCenter
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(11)
                    color: ThemeBackend.subtext0
                    text: modelData.label
                }
                Text {
                    visible: !root.flipVertical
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
                    visible: root.flipVertical
                    Layout.alignment: Qt.AlignHCenter
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: Scaler.s(20)
                    color: modelData.col
                    text: modelData.icon
                }
                Text {
                    visible: !root.flipVertical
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
