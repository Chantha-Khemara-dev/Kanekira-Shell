import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Item {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight

    SettingsRow {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        rootObj: section.rootObj
        settingId: "desktop_menu_style"
        searchKeywords: "desktop right click context popup menu glass soft solid appearance style"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰍜"
        title: "Desktop menu style"
        description: "Choose the look of the right-click desktop menu"

        bottomContent: GridLayout {
            Layout.fillWidth: true
            columns: Math.max(1, Math.min(3, Math.floor(width / rootObj.s(150))))
            columnSpacing: rootObj.s(8)
            rowSpacing: rootObj.s(8)

            Repeater {
                model: [
                    { id: "glass", name: "Aurora Glass", desc: "Wallpaper shows through" },
                    { id: "soft", name: "Soft Glass", desc: "More tint, gentle blur" },
                    { id: "solid", name: "Deep Surface", desc: "Solid, clear contrast" }
                ]

                delegate: Rectangle {
                    id: option
                    required property var modelData
                    readonly property bool selected: section.tab.desktopMenuStyle === modelData.id
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: rootObj.s(96)
                    radius: ThemeBackend.borderRadius
                    color: Qt.alpha(ThemeBackend.surface0, selected ? 0.72 : 0.46)
                    border.width: selected ? rootObj.s(2) : rootObj.s(1)
                    border.color: selected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.10)
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: rootObj.s(8)
                        spacing: rootObj.s(5)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(34)
                            radius: rootObj.s(7)
                            color: option.modelData.id === "solid"
                                ? Qt.alpha(ThemeBackend.base, 0.96)
                                : option.modelData.id === "soft"
                                    ? Qt.alpha(ThemeBackend.base, 0.72)
                                    : Qt.alpha(ThemeBackend.base, 0.38)
                            border.width: 1
                            border.color: Qt.alpha(ThemeBackend.text, 0.14)

                            Row {
                                anchors.centerIn: parent
                                spacing: rootObj.s(5)
                                Repeater {
                                    model: ["󰒝", "󰖔", "󰄀", "󰑓"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        width: rootObj.s(22)
                                        height: rootObj.s(22)
                                        radius: rootObj.s(5)
                                        color: Qt.alpha(ThemeBackend.surface2, 0.78)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: rootObj.s(11)
                                            color: ThemeBackend.text
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: option.modelData.name
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            font.bold: true
                            color: ThemeBackend.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: option.modelData.desc
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(10)
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: section.tab.setDesktopMenuStyle(option.modelData.id)
                    }
                }
            }
        }
    }
}
