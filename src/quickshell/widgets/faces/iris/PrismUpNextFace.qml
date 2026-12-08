import QtQuick
import QtQuick.Layouts
import "../../../"

PrismCardBase {
    id: root
    minWidth: 220
    minHeight: 210
    maxWidth: 480
    maxHeight: 420

    readonly property var now: DateTime.now
    readonly property string weekdayName: Qt.formatDate(now, "dddd")
    readonly property string dayNumber: Qt.formatDate(now, "d")
    readonly property int todayDow: now.getDay() // 0=Sun..6=Sat

    readonly property var weekDays: {
        let out = [];
        let labels = ["S", "M", "T", "W", "T", "F", "S"];
        for (let i = 0; i < 7; i++) {
            let d = new Date(now.getFullYear(), now.getMonth(), now.getDate() - todayDow + i);
            out.push({ label: labels[i], num: d.getDate(), isToday: i === todayDow });
        }
        return out;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Scaler.s(18)
        spacing: Scaler.s(10)

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Scaler.s(2)
            Text {
                text: root.weekdayName
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(13)
                font.weight: Font.DemiBold
                color: ThemeBackend.blue
            }
            Text {
                text: root.dayNumber
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(30)
                font.weight: Font.Bold
                color: ThemeBackend.text
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            Repeater {
                model: root.weekDays
                delegate: ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Scaler.s(4)

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: modelData.label
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Scaler.s(11)
                        font.weight: Font.Medium
                        color: modelData.isToday ? ThemeBackend.blue : ThemeBackend.subtext0
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: Scaler.s(24)
                        height: Scaler.s(24)
                        radius: width / 2
                        color: modelData.isToday ? ThemeBackend.blue : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.num
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Scaler.s(12)
                            font.weight: Font.Bold
                            color: modelData.isToday ? ThemeBackend.crust : ThemeBackend.text
                        }
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Scaler.s(6)

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                width: Scaler.s(34)
                height: Scaler.s(34)
                radius: width / 2
                color: Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.16)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: Scaler.s(17)
                    color: ThemeBackend.blue
                    text: "󰃭"
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "Nothing scheduled"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(13)
                font.weight: Font.Bold
                color: ThemeBackend.text
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "The next seven days are free"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(11)
                color: ThemeBackend.subtext0
            }
        }

        Item { Layout.fillHeight: true }
    }
}
