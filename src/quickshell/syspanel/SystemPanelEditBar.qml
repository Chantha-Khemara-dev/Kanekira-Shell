import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"

Rectangle {
    id: editBar
    required property var panel
    required property var quickController

    Layout.fillWidth: true
    Layout.preferredHeight: editCol.implicitHeight + panel.s(14)
    Layout.maximumHeight: editCol.implicitHeight + panel.s(14)
    visible: panel.editMode
    radius: panel.boxRadius
    color: editGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))
    border.width: 1
    border.color: Qt.alpha(ThemeBackend.blue, 0.55)

    GlassFill {
        id: editGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.3
    }

    component EditChip: Rectangle {
        id: chip
        property string label: ""
        property bool active: false
        property color activeCol: ThemeBackend.blue
        signal clicked()

        implicitWidth: chipTxt.implicitWidth + editBar.panel.s(14)
        implicitHeight: editBar.panel.s(24)
        radius: editBar.panel.s(8)
        color: chip.active
            ? chip.activeCol
            : (chipMa.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface1)
        border.width: 1
        border.color: chip.active ? Qt.lighter(chip.activeCol, 1.15) : Qt.alpha(ThemeBackend.surface2, 0.6)

        Text {
            id: chipTxt
            anchors.centerIn: parent
            text: chip.label
            font.family: ThemeBackend.fontFamily
            font.weight: chip.active ? Font.Bold : Font.Medium
            font.pixelSize: editBar.panel.s(10)
            color: chip.active ? ThemeBackend.crust : ThemeBackend.text
        }

        MouseArea {
            id: chipMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    ColumnLayout {
        id: editCol
        anchors.fill: parent
        anchors.margins: editBar.panel.s(7)
        spacing: editBar.panel.s(6)

        // Row 1: Layout mode, Flip sides, Wallpaper, Reset, Done
        RowLayout {
            Layout.fillWidth: true
            spacing: editBar.panel.s(5)

            EditChip {
                label: "2-Col"
                active: editBar.panel.layoutMode === "bento"
                onClicked: editBar.panel.updateSyspanelSetting("layoutMode", "bento")
            }

            EditChip {
                label: "Stacked"
                active: editBar.panel.layoutMode === "stacked"
                onClicked: editBar.panel.updateSyspanelSetting("layoutMode", "stacked")
            }

            EditChip {
                visible: editBar.panel.layoutMode === "bento"
                label: "⇄ Flip"
                active: editBar.panel.bentoFlipped
                onClicked: editBar.panel.updateSyspanelSetting("bentoFlipped", !editBar.panel.bentoFlipped)
            }

            Item { Layout.fillWidth: true }

            ClickButton {
                Layout.preferredHeight: editBar.panel.s(24)
                horizontalPadding: editBar.panel.s(8)
                cornerRadius: editBar.panel.s(8)
                buttonIcon: "󰸉"
                buttonText: "Wall"
                textFontSize: editBar.panel.s(10)
                iconFontSize: editBar.panel.s(12)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onTriggered: {
                    editBar.panel.editMode = false;
                    editBar.panel.switchAppWidget("wallpaper", "");
                }
            }

            ClickButton {
                Layout.preferredHeight: editBar.panel.s(24)
                horizontalPadding: editBar.panel.s(8)
                cornerRadius: editBar.panel.s(8)
                buttonIcon: "󰑓"
                buttonText: "Reset"
                textFontSize: editBar.panel.s(10)
                iconFontSize: editBar.panel.s(12)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onTriggered: {
                    editBar.quickController.resetToggleLayout();
                    editBar.panel.resetSyspanelLayout();
                }
            }

            ClickButton {
                Layout.preferredHeight: editBar.panel.s(24)
                horizontalPadding: editBar.panel.s(8)
                cornerRadius: editBar.panel.s(8)
                buttonIcon: "󰄬"
                buttonText: "Done"
                textFontSize: editBar.panel.s(10)
                iconFontSize: editBar.panel.s(12)
                accentColor: ThemeBackend.blue
                textColor: ThemeBackend.crust
                onTriggered: editBar.panel.editMode = false
            }
        }

        // Row 2: Section visibility toggles + Left button split count
        Flow {
            Layout.fillWidth: true
            spacing: editBar.panel.s(4)

            EditChip {
                label: "Sliders"
                active: editBar.panel.showSliders
                onClicked: editBar.panel.updateSyspanelSetting("showSliders", !editBar.panel.showSliders)
            }

            EditChip {
                label: "Song"
                active: editBar.panel.showMedia
                onClicked: editBar.panel.updateSyspanelSetting("showMedia", !editBar.panel.showMedia)
            }

            EditChip {
                label: "Buttons"
                active: editBar.panel.showQuickActions
                onClicked: editBar.panel.updateSyspanelSetting("showQuickActions", !editBar.panel.showQuickActions)
            }

            EditChip {
                visible: editBar.panel.layoutMode === "bento"
                label: "Extra"
                active: editBar.panel.showExtraButtons
                onClicked: editBar.panel.updateSyspanelSetting("showExtraButtons", !editBar.panel.showExtraButtons)
            }

            EditChip {
                label: "Notifs"
                active: editBar.panel.showNotifs
                onClicked: editBar.panel.updateSyspanelSetting("showNotifs", !editBar.panel.showNotifs)
            }

            EditChip {
                label: "Footer"
                active: editBar.panel.showBottomWidgets
                onClicked: editBar.panel.updateSyspanelSetting("showBottomWidgets", !editBar.panel.showBottomWidgets)
            }

            EditChip {
                visible: editBar.panel.layoutMode === "bento" && editBar.panel.showExtraButtons
                label: "Split " + editBar.panel.leftButtonCount
                active: false
                onClicked: {
                    let cur = editBar.panel.leftButtonCount;
                    let next = cur === 4 ? 6 : (cur === 6 ? 8 : (cur === 8 ? 12 : 4));
                    editBar.panel.updateSyspanelSetting("leftButtonCount", next);
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: editBar.quickController.dragSourceIndex >= 0
                ? "Dragging button... drop inside grid"
                : (editBar.quickController.selectedEditIndex >= 0
                    ? "Tap another button (even in the other box) to swap!"
                    : "Tip: Drag or Tap 2 buttons to swap · Right-click a button to hide/show")
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Medium
            font.pixelSize: editBar.panel.s(9)
            color: ThemeBackend.blue
            elide: Text.ElideRight
        }
    }
}
