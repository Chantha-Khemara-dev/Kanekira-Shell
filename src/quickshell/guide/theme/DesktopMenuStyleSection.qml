import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Item {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    readonly property bool isBrutal: Boolean(section.tab && section.tab.brutalUi)
    readonly property color brutalInk: (section.tab && section.tab.brutalInk) ? section.tab.brutalInk : "#141417"
    readonly property color brutalCream: (section.tab && section.tab.brutalCream) ? section.tab.brutalCream : ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: (section.tab && section.tab.brutalCreamAlt) ? section.tab.brutalCreamAlt : ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: (section.tab && section.tab.brutalYellow) ? section.tab.brutalYellow : "#fee440"
    readonly property color brutalPurple: (section.tab && section.tab.brutalPurple) ? section.tab.brutalPurple : "#a370f7"
    readonly property color brutalTeal: (section.tab && section.tab.brutalTeal) ? section.tab.brutalTeal : "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj.s(2)))

    function brutalChipColor(idx) {
        if (idx === 0) return brutalTeal;
        if (idx === 1) return brutalYellow;
        if (idx === 2) return brutalPurple;
        return brutalCoral;
    }

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight

    SettingsRow {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        rootObj: section.rootObj
        settingId: "desktop_menu_style"
        searchKeywords: "desktop right click context popup menu glass soft solid appearance style"
        baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : Qt.alpha(ThemeBackend.surface1, 0.35))
        borderWidth: section.isBrutal ? section.brutalBorder : 1
        borderColor: section.isBrutal ? section.brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosChipBorderColor : ThemeBackend.subtleBorder(0.06))
        icon: "󰍜"
        onLightBackground: section.isBrutal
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
                    radius: section.isBrutal ? rootObj.s(8) : ThemeBackend.borderRadius
                    color: section.isBrutal
                        ? (option.selected
                            ? section.brutalYellow
                            : (optMa.containsMouse ? "#ffffff" : section.brutalCreamAlt))
                        : (ThemeBackend.macosBlur
                            ? (selected ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.14) : ThemeBackend.macosChipColor)
                            : Qt.alpha(ThemeBackend.surface0, selected ? 0.72 : 0.46))
                    border.width: section.isBrutal
                        ? section.brutalBorder
                        : (selected ? rootObj.s(2) : rootObj.s(1))
                    border.color: section.isBrutal
                        ? section.brutalInk
                        : (selected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.10))
                    Behavior on color { ColorAnimation { duration: 120 } }
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: rootObj.s(8)
                        spacing: rootObj.s(5)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: rootObj.s(34)
                            radius: section.isBrutal ? rootObj.s(6) : rootObj.s(7)
                            color: section.isBrutal
                                ? section.brutalCream
                                : (option.modelData.id === "solid"
                                    ? Qt.alpha(ThemeBackend.base, 0.96)
                                    : option.modelData.id === "soft"
                                        ? Qt.alpha(ThemeBackend.base, 0.72)
                                        : Qt.alpha(ThemeBackend.base, 0.38))
                            border.width: section.isBrutal ? 1.6 : 1
                            border.color: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.text, 0.14)

                            Row {
                                anchors.centerIn: parent
                                spacing: rootObj.s(5)
                                Repeater {
                                    model: ["󰒝", "󰖔", "󰄀", "󰑓"]
                                    delegate: Rectangle {
                                        required property string modelData
                                        required property int index
                                        width: rootObj.s(22)
                                        height: rootObj.s(22)
                                        radius: section.isBrutal ? rootObj.s(5) : rootObj.s(5)
                                        color: section.isBrutal
                                            ? section.brutalChipColor(index)
                                            : Qt.alpha(ThemeBackend.surface2, 0.78)
                                        border.width: section.isBrutal ? 1.4 : 0
                                        border.color: section.brutalInk
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: rootObj.s(11)
                                            color: section.isBrutal ? section.brutalInk : ThemeBackend.text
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
                            font.weight: section.isBrutal ? Font.Black : Font.Bold
                            color: section.isBrutal ? section.brutalInk : ThemeBackend.text
                        }

                        Text {
                            Layout.fillWidth: true
                            text: option.modelData.desc
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(10)
                            font.weight: section.isBrutal ? Font.DemiBold : Font.Normal
                            color: section.isBrutal ? "#3d352e" : ThemeBackend.subtext0
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: optMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: section.tab.setDesktopMenuStyle(option.modelData.id)
                    }
                }
            }
        }
    }
}