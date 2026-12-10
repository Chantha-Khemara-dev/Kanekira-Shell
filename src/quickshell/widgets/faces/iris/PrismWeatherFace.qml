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
                text: (typeof Location !== "undefined" && Location.city) ? Location.city
                    : ((typeof Weather !== "undefined" && Weather.data && Weather.data.city) ? Weather.data.city : "Weather")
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
                text: (typeof Weather !== "undefined" && Weather.currentIcon) ? Weather.currentIcon : "󰖕"
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            text: (typeof Weather !== "undefined" && Weather.currentTemp) ? (Math.round(parseFloat(Weather.currentTemp)) + "°") : "--°"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(36)
            font.weight: Font.Bold
            color: ThemeBackend.text
        }

        Text {
            text: (typeof Weather !== "undefined" && Weather.data && Weather.data.desc) ? Weather.data.desc : "Clear"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: Scaler.s(12)
            color: ThemeBackend.subtext0
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
