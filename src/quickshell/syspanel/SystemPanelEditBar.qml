import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"
import "../reusables/display"

Item {
    id: editBar
    required property var panel
    required property var quickController

    readonly property real popupWidth: Math.min(panel.s(470), parent ? parent.width - panel.s(24) : panel.s(440))
    readonly property real scaleFactor: {
        let ref = panel.s(100) / 100.0;
        return ref > 0.01 ? ref : 1.0;
    }
    visible: panel.editMode || opacity > 0.001
    enabled: panel.editMode
    opacity: panel.editMode ? 1.0 : 0.0
    scale: panel.editMode ? 1.0 : 0.94
    width: popupWidth
    height: popupCard.height
    z: 90

    // Float just outside the panel, on the side away from the screen edge:
    // to the left when the panel is docked on the right, to the right when docked on the left.
    x: parent ? (panel.isLeftAnchored ? (parent.width + panel.s(12)) : -(width + panel.s(12))) : 0
    // Vertically centered by default; can still be dragged up/down.
    readonly property real baseY: parent ? Math.max(panel.s(12), (parent.height - height) / 2) : panel.s(12)
    property bool draggingPopup: false
    property real dragOffsetY: 0
    readonly property real configOffsetY: Number(panel.editPopupOffsetY) || 0
    readonly property real offsetY: draggingPopup ? dragOffsetY : panel.s(configOffsetY)
    y: {
        if (!parent) return 0;
        let raw = baseY + offsetY;
        return Math.max(panel.s(12), Math.min(parent.height - height - panel.s(12), raw));
    }
    transformOrigin: panel.isLeftAnchored ? Item.Left : Item.Right

    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

    // Soft drop shadow behind the floating card
    Rectangle {
        x: popupCard.x + panel.s(1)
        y: popupCard.y + panel.s(4)
        width: popupCard.width
        height: popupCard.height
        radius: popupCard.radius
        color: Qt.rgba(0, 0, 0, 0.28)
    }

    Rectangle {
        id: popupCard
        width: parent.width
        height: editCol.implicitHeight + panel.s(18)
        radius: panel.boxRadius
        color: panel.isBrutal
            ? ThemeBackend.brutalCreamAlt
            : (editGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04)))
        border.width: panel.isBrutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: panel.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.blue, 0.6)
        clip: true

        GlassFill {
            id: editGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.surface0
            tintAmount: 0.4
            backdropOverride: panel.backdropBlur || null
        }

        component EditChip: Rectangle {
            id: chip
            property string label: ""
            property string icon: ""
            property bool active: false
            property color activeCol: ThemeBackend.blue
            signal clicked()
            signal rightClicked()

            implicitWidth: chipRow.implicitWidth + editBar.panel.s(16)
            implicitHeight: editBar.panel.s(25)
            radius: editBar.panel.s(8)
            color: chip.active
                ? chip.activeCol
                : (chipMa.containsMouse || chipMa.pressed
                    ? ThemeBackend.surface2
                    : ThemeBackend.surface1)
            border.width: 1
            border.color: chip.active ? Qt.lighter(chip.activeCol, 1.15) : Qt.alpha(ThemeBackend.surface2, 0.6)
            scale: chipMa.pressed ? 0.96 : 1.0

            Behavior on color { ColorAnimation { duration: 110 } }
            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

            Row {
                id: chipRow
                anchors.centerIn: parent
                spacing: editBar.panel.s(4)

                Text {
                    visible: chip.icon !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.icon
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: editBar.panel.s(12)
                    color: chip.active ? ThemeBackend.crust : ThemeBackend.text
                }

                Text {
                    id: chipTxt
                    anchors.verticalCenter: parent.verticalCenter
                    text: chip.label
                    font.family: ThemeBackend.fontFamily
                    font.weight: chip.active ? Font.Bold : Font.Medium
                    font.pixelSize: editBar.panel.s(10)
                    color: chip.active ? ThemeBackend.crust : ThemeBackend.text
                }
            }

            MouseArea {
                id: chipMa
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) chip.rightClicked();
                    else chip.clicked();
                }
            }
        }

        ColumnLayout {
            id: editCol
            anchors.fill: parent
            anchors.margins: editBar.panel.s(9)
            spacing: editBar.panel.s(7)

            // Header: drag vertically to move the popup, double-click to move it back to the top
            Item {
                id: headerDragArea
                Layout.fillWidth: true
                Layout.preferredHeight: editBar.panel.s(18)

                RowLayout {
                    anchors.fill: parent
                    spacing: editBar.panel.s(6)

                    Text {
                        text: "󰏫"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: editBar.panel.s(13)
                        color: panel.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.blue
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "Edit Layout"
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: editBar.panel.s(11)
                        color: panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        elide: Text.ElideRight
                    }

                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: editBar.panel.s(3)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰕵"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: editBar.panel.s(11)
                            color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay1
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Drag"
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: editBar.panel.s(9)
                            color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay1
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: editBar.panel.s(1)
                        Layout.preferredHeight: editBar.panel.s(12)
                        color: Qt.alpha(ThemeBackend.surface2, 0.7)
                    }

                    IconButton {
                        size: editBar.panel.s(22)
                        cornerRadius: editBar.panel.s(7)
                        buttonIcon: "󰅖"
                        iconFontSize: editBar.panel.s(11)
                        accentColor: ThemeBackend.surface1
                        bgOpacity: 0.0
                        textColor: isHoveredOrHighlighted ? ThemeBackend.red : ThemeBackend.subtext0
                        onClicked: editBar.panel.editMode = false
                    }
                }

                MouseArea {
                    id: headerDragMa
                    anchors.fill: parent
                    anchors.rightMargin: editBar.panel.s(26)
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.SizeVerCursor : Qt.OpenHandCursor

                    property real startY: 0
                    property real startOffset: 0

                    onPressed: (mouse) => {
                        let p = mapToItem(editBar.parent, mouse.x, mouse.y);
                        startY = p.y;
                        startOffset = editBar.panel.s(editBar.configOffsetY);
                        editBar.dragOffsetY = startOffset;
                        editBar.draggingPopup = true;
                    }
                    onPositionChanged: (mouse) => {
                        if (!pressed || !editBar.parent) return;
                        let p = mapToItem(editBar.parent, mouse.x, mouse.y);
                        let dy = p.y - startY;
                        let raw = startOffset + dy;
                        // Clamp while dragging so the card never leaves the panel
                        let minOff = (editBar.panel.s(12) - editBar.baseY);
                        let maxOff = (editBar.parent.height - editBar.height - editBar.panel.s(12)) - editBar.baseY;
                        editBar.dragOffsetY = Math.max(minOff, Math.min(maxOff, raw));
                    }
                    onReleased: {
                        if (!editBar.draggingPopup) return;
                        editBar.draggingPopup = false;
                        editBar.panel.updateSyspanelSetting("editPopupOffsetY", Math.round(editBar.dragOffsetY / editBar.scaleFactor));
                    }
                    onCanceled: editBar.draggingPopup = false
                    onDoubleClicked: {
                        editBar.draggingPopup = false;
                        editBar.panel.updateSyspanelSetting("editPopupOffsetY", 0);
                    }
                }
            }

            // Row 1: Layout mode + actions
            Flow {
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
                    label: "Flip"
                    icon: "󰓡"
                    active: editBar.panel.bentoFlipped
                    onClicked: editBar.panel.updateSyspanelSetting("bentoFlipped", !editBar.panel.bentoFlipped)
                }

                EditChip {
                    label: "Wall"
                    icon: "󰸉"
                    onClicked: {
                        editBar.panel.editMode = false;
                        editBar.panel.switchAppWidget("wallpaper", "");
                    }
                }

                EditChip {
                    label: "Reset"
                    icon: "󰑓"
                    onClicked: {
                        editBar.quickController.resetToggleLayout();
                        editBar.panel.resetSyspanelLayout();
                    }
                }

                EditChip {
                    label: "Done"
                    icon: "󰄬"
                    active: true
                    activeCol: ThemeBackend.blue
                    onClicked: editBar.panel.editMode = false
                }
            }

            // Row 2: Section visibility toggles + split count
            Flow {
                Layout.fillWidth: true
                spacing: editBar.panel.s(5)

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
                    icon: "󰝖"
                    onClicked: {
                        let steps = [4, 6, 8, 10, 12, 16];
                        let cur = editBar.panel.leftButtonCount;
                        let idx = 0;
                        for (let i = 0; i < steps.length; i++) {
                            if (steps[i] <= cur) idx = i;
                        }
                        let next = steps[(idx + 1) % steps.length];
                        editBar.panel.updateSyspanelSetting("leftButtonCount", next);
                    }
                    onRightClicked: {
                        let steps = [4, 6, 8, 10, 12, 16];
                        let cur = editBar.panel.leftButtonCount;
                        let idx = 0;
                        for (let i = 0; i < steps.length; i++) {
                            if (steps[i] <= cur) idx = i;
                        }
                        let next = steps[(idx - 1 + steps.length) % steps.length];
                        editBar.panel.updateSyspanelSetting("leftButtonCount", next);
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: editBar.quickController.dragSourceIndex >= 0
                    ? "Drop on any button in either box to move it there"
                    : (editBar.quickController.selectedEditIndex >= 0
                        ? "Tap another button (even in the other box) to swap"
                        : "Drag to reorder across both boxes · Tap 2 to swap · Right-click to hide/show · Drag cover to pan · Drag bottom bar to resize")
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Medium
                font.pixelSize: editBar.panel.s(9)
                color: panel.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.blue
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }
    }
}
