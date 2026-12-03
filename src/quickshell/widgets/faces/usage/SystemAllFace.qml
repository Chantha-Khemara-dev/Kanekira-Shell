import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

SystemAllBase {
    id: root

    minWidth: 260
    minHeight: 240

    Item {
        id: cardBg
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(10)
            spacing: root.s(8)

            Repeater {
                model: root.metrics
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: root.s(4)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: root.s(8)

                            Text {
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(14)
                                color: modelData.color
                                style: Text.Outline
                                styleColor: Qt.rgba(0, 0, 0, 0.45)
                            }

                            Text {
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: ThemeBackend.text
                                style: Text.Outline
                                styleColor: Qt.rgba(0, 0, 0, 0.45)
                            }

                            Text {
                                visible: modelData.subText !== ""
                                text: modelData.subText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                color: ThemeBackend.subtext0
                                style: Text.Outline
                                styleColor: Qt.rgba(0, 0, 0, 0.45)
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: modelData.valueText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: ThemeBackend.text
                                style: Text.Outline
                                styleColor: Qt.rgba(0, 0, 0, 0.45)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(6)
                            radius: root.s(3)
                            color: Qt.rgba(0, 0, 0, 0.35)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)

                            Rectangle {
                                width: Math.max(height, parent.width * Math.max(0, Math.min(1, modelData.ratio)))
                                height: parent.height
                                radius: parent.radius
                                color: modelData.color
                            }
                        }
                    }
                }
            }
        }
    }
}
