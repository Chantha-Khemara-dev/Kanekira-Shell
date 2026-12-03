import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

SystemAllBase {
    id: root

    minWidth: 260
    minHeight: 190

    readonly property real cardRadius: s(ThemeBackend.clampedBorderRadius)

    Rectangle {
        id: cardBg
        anchors.fill: parent
        radius: root.cardRadius
        color: glassFill.active ? "transparent" : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, ThemeBackend.elementOpacity)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)

        GlassFill {
            id: glassFill
            anchors.fill: parent
            radius: cardBg.radius
            tintColor: ThemeBackend.surface0
            tintAmount: ThemeBackend.elementOpacity
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.s(14)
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
                            }

                            Text {
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: ThemeBackend.text
                            }

                            Text {
                                visible: modelData.subText !== ""
                                text: modelData.subText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                color: ThemeBackend.subtext0
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: modelData.valueText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: ThemeBackend.text
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(6)
                            radius: root.s(3)
                            color: Qt.rgba(1, 1, 1, 0.10)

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
