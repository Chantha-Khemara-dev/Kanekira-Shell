import QtQuick
import QtQuick.Layouts
import "../../../"

PrismCardBase {
    id: root
    minWidth: 200
    minHeight: 130
    maxWidth: 440
    maxHeight: 300

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Scaler.s(16)
        spacing: Scaler.s(6)

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: (typeof Weather !== "undefined" && Weather.locationName) ? Weather.locationName : "Weather"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(12)
                font.weight: Font.Bold
                color: ThemeBackend.blue
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                font.family: ThemeBackend.iconFont
                font.pixelSize: Scaler.s(20)
                color: ThemeBackend.peach
                text: (typeof Weather !== "undefined" && Weather.icon) ? Weather.icon : "󰖕"
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            text: (typeof Weather !== "undefined" && Weather.temp !== undefined) ? (Math.round(Weather.temp) + "°") : "--°"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(36)
            font.weight: Font.Bold
            color: ThemeBackend.text
        }

        Text {
            text: (typeof Weather !== "undefined" && Weather.condition) ? Weather.condition : "Clear"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(12)
            color: ThemeBackend.subtext0
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
