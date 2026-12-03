import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

SystemAllBase {
    id: root

    minWidth: 340
    minHeight: 56

    readonly property real cardRadius: Math.min(height / 2, s(ThemeBackend.clampedBorderRadius))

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

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(14)
            anchors.rightMargin: root.s(14)
            anchors.topMargin: root.s(8)
            anchors.bottomMargin: root.s(8)
            spacing: root.s(10)

            Repeater {
                model: root.metrics
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    ColumnLayout {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: root.s(4)

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: root.s(5)

                            Text {
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(14)
                                color: modelData.color
                            }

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
                            Layout.preferredHeight: root.s(4)
                            radius: root.s(2)
                            color: Qt.rgba(1, 1, 1, 0.12)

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
