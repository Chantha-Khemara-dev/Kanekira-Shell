import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import "../../../"

PrismCardBase {
    id: root
    minWidth: 200
    minHeight: 140
    maxWidth: 420
    maxHeight: 320

    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool btOn: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false
    readonly property int volPct: Audio.defaultSink && Audio.defaultSink.audio ? Math.round(Audio.defaultSink.audio.volume * 100) : 0
    readonly property bool muted: Audio.defaultSink && Audio.defaultSink.audio ? Audio.defaultSink.audio.muted : false

    GridLayout {
        anchors.fill: parent
        anchors.margins: Scaler.s(14)
        columns: 2
        rowSpacing: Scaler.s(8)
        columnSpacing: Scaler.s(8)

        Repeater {
            model: [
                { icon: root.wifiOn ? "󰤨" : "󰤭", label: "Wi-Fi", active: root.wifiOn, act: "wifi" },
                { icon: root.btOn ? "󰂯" : "󰂲", label: "Bluetooth", active: root.btOn, act: "bt" },
                { icon: root.muted ? "󰖁" : "󰕾", label: root.muted ? "Muted" : (root.volPct + "%"), active: !root.muted, act: "mute" },
                { icon: "󰄀", label: "Capture", active: false, act: "snip" }
            ]
            delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Scaler.s(14)
                color: modelData.active
                    ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.28)
                    : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)
                border.width: 1
                border.color: modelData.active ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.5) : "transparent"

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Scaler.s(4)
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: Scaler.s(18)
                        color: modelData.active ? ThemeBackend.blue : ThemeBackend.text
                        text: modelData.icon
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Scaler.s(11)
                        font.weight: Font.Medium
                        color: ThemeBackend.text
                        text: modelData.label
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: !root.previewMode
                    onClicked: {
                        if (modelData.act === "wifi") Networking.wifiEnabled = !Networking.wifiEnabled;
                        else if (modelData.act === "bt" && Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                        else if (modelData.act === "mute" && Audio.defaultSink && Audio.defaultSink.audio) Audio.defaultSink.audio.muted = !Audio.defaultSink.audio.muted;
                        else if (modelData.act === "snip") Quickshell.execDetached(["serpantinum", "screenshot"]);
                    }
                }
            }
        }
    }
}
