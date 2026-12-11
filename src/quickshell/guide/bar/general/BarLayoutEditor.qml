import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"

Rectangle {
    id: editor
    required property var tab
    readonly property var rootObj: tab.rootObj

    Layout.fillWidth: true
    implicitHeight: barConfigCol.implicitHeight + rootObj.s(24)
    radius: editor.tab.isBrutal ? rootObj.s(9) : ThemeBackend.borderRadius
    border.width: editor.tab.isBrutal ? editor.tab.brutalBorder : 0
    border.color: editor.tab.brutalInk
    color: editor.tab.isBrutal ? editor.tab.brutalCreamAlt : (gf1.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4))

    GlassFill {
        id: gf1
        allowed: !editor.tab.isBrutal
        anchors.fill: parent
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }

    ColumnLayout {
        id: barConfigCol
        anchors.fill: parent
        anchors.margins: rootObj.s(12)
        spacing: rootObj.s(14)

        RowLayout {
            Layout.fillWidth: true
            spacing: rootObj.s(12)

            IconButton {
                enabled: false
                decorative: true
                size: rootObj.s(32)
                Layout.preferredWidth: rootObj.s(32)
                Layout.preferredHeight: rootObj.s(32)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰒓"
                iconFontSize: rootObj.s(16)
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: rootObj.s(2)
                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.bar.config.title")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(13)
                    color: editor.tab.isBrutal ? editor.tab.brutalInk : ThemeBackend.text
                }
                Text {
                    text: I18n.t("guide.bar.config.desc")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(11)
                    color: editor.tab.isBrutal ? editor.tab.brutalInkSub : ThemeBackend.subtext0
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
            }

            ClickButton {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                implicitHeight: rootObj.s(32)
                buttonText: I18n.t("guide.bar.config.reset")
                buttonIcon: "↺"
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: rootObj.s(12)
                textFontSize: rootObj.s(11)
                onClicked: function() {
                    editor.tab.resetBarSettings();
                }
            }
        }

        BarDragBox {
            tab: editor.tab
            listModel: editor.tab.availableModel
            lName: "available"
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: rootObj.s(130)
            spacing: rootObj.s(16)

            BarDragBox {
                tab: editor.tab
                listModel: editor.tab.leftModel
                lName: "left"
            }

            BarDragBox {
                tab: editor.tab
                listModel: editor.tab.centerModel
                lName: "center"
            }

            BarDragBox {
                tab: editor.tab
                listModel: editor.tab.rightModel
                lName: "right"
            }
        }
    }
}
