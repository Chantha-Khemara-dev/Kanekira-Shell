import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import "../"
import "../reusables"

Item {
    id: card
    required property var controller
    required property var panel
    property var itemsModel: []
    property int gridColumns: 4
    property int tileHeight: 36

    readonly property int itemCount: itemsModel ? itemsModel.length : 0
    readonly property int colsCount: Math.max(1, card.gridColumns)
    readonly property int rowsCount: itemCount > 0 ? Math.ceil(itemCount / colsCount) : 0
    readonly property real computedHeight: rowsCount > 0
        ? (rowsCount * panel.s(tileHeight) + Math.max(0, rowsCount - 1) * panel.s(6) + panel.s(14))
        : 0

    implicitWidth: colsCount * panel.s(36) + Math.max(0, colsCount - 1) * panel.s(6) + panel.s(14)
    implicitHeight: computedHeight
    Layout.fillWidth: true
    Layout.preferredHeight: computedHeight
    Layout.minimumHeight: computedHeight
    Layout.maximumHeight: computedHeight
    visible: itemCount > 0

    Component.onCompleted: {
        if (card.controller && card.controller.registerGridCard) card.controller.registerGridCard(card);
    }
    Component.onDestruction: {
        if (card.controller && card.controller.unregisterGridCard) card.controller.unregisterGridCard(card);
    }

    // Returns the layout index of the tile under (or nearest to) a point in
    // this card's local coordinates. Gaps/padding snap to the closest tile so
    // dropping never fails just because the pointer is between buttons.
    function dropIndexAt(lx, ly) {
        let bestIdx = -1;
        let bestDist = Infinity;
        for (let i = 0; i < innerGrid.children.length; i++) {
            let child = innerGrid.children[i];
            if (!child || child.modelData === undefined || child.modelData === null) continue;
            if (lx >= child.x && lx <= child.x + child.width
                    && ly >= child.y && ly <= child.y + child.height) {
                return child.modelData.layoutIdx;
            }
            let cx = child.x + child.width / 2;
            let cy = child.y + child.height / 2;
            let d = (lx - cx) * (lx - cx) + (ly - cy) * (ly - cy);
            if (d < bestDist) {
                bestDist = d;
                bestIdx = child.modelData.layoutIdx;
            }
        }
        return bestIdx;
    }

    Rectangle {
        anchors.fill: parent
        radius: card.panel.boxRadius
        color: card.panel.isBrutal ? ThemeBackend.brutalCreamAlt : (cardGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06)))
        border.width: card.panel.isBrutal ? ThemeBackend.brutalBorderWidth : (card.panel.editMode ? 1 : 0)
        border.color: card.panel.isBrutal ? ThemeBackend.brutalInk : (card.panel.editMode ? ThemeBackend.blue : "transparent")
        layer.enabled: card.panel.isBrutal
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: card.panel.s(3)
            shadowHorizontalOffset: card.panel.s(3)
        }

        GlassFill {
            id: cardGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.surface0
            tintAmount: 0.3
        }
    }

    GridLayout {
        id: innerGrid
        anchors.fill: parent
        anchors.margins: card.panel.s(7)
        columns: Math.max(1, card.gridColumns)
        columnSpacing: card.panel.s(6)
        rowSpacing: card.panel.s(6)

        Repeater {
            model: card.itemsModel

            delegate: Rectangle {
                id: qaBtn
                required property var modelData
                readonly property var meta: card.controller.toggleMeta(modelData.id)
                readonly property bool isActive: meta.active
                readonly property bool isSelectedForSwap: card.panel.editMode && card.controller.selectedEditIndex === modelData.layoutIdx
                readonly property bool isDragSource: card.panel.editMode && card.controller.dragSourceIndex === modelData.layoutIdx
                readonly property bool isDragTarget: card.panel.editMode && card.controller.dragTargetIndex === modelData.layoutIdx && !isDragSource
                readonly property bool isHiddenItem: Boolean(modelData.hidden)

                Layout.fillWidth: true
                Layout.preferredHeight: card.panel.s(card.tileHeight)
                Layout.maximumHeight: card.panel.s(card.tileHeight)
                radius: height / 2
                z: isDragSource ? 100 : (qaMa.containsMouse ? 50 : 1)
                opacity: isHiddenItem ? 0.35 : (isDragSource ? 0.85 : 1.0)
                border.width: card.panel.isBrutal ? ThemeBackend.brutalBorderWidth : ((isSelectedForSwap || isDragTarget) ? 2 : (card.panel.editMode ? 1 : 0))
                border.color: card.panel.isBrutal ? ThemeBackend.brutalInk : (isDragTarget ? ThemeBackend.blue : (isSelectedForSwap ? ThemeBackend.text : (card.panel.editMode ? Qt.alpha(ThemeBackend.blue, 0.45) : "transparent")))

                property real dragX: 0
                property real dragY: 0
                transform: Translate {
                    x: qaBtn.dragX
                    y: qaBtn.dragY
                }

                property real togglePulse: 0.0
                onIsActiveChanged: {
                    if (qaGlass.active) togglePulseAnim.restart();
                }

                SequentialAnimation {
                    id: togglePulseAnim
                    NumberAnimation { target: qaBtn; property: "togglePulse"; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
                    NumberAnimation { target: qaBtn; property: "togglePulse"; to: 0.0; duration: 480; easing.type: Easing.OutCubic }
                }

                color: card.panel.isBrutal
                    ? (isActive ? meta.accent : (qaMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                    : (qaGlass.active ? "transparent"
                        : (isDragTarget ? Qt.alpha(ThemeBackend.blue, 0.28)
                        : (isActive ? meta.accent
                        : ThemeBackend.faded(qaMa.containsMouse ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.12) : (ThemeBackend.isLight ? ThemeBackend.base : Qt.darker(ThemeBackend.surface0, 1.04))))))

                GlassFill {
                    id: qaGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: qaBtn.isActive ? qaBtn.meta.accent : (qaMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
                    tintAmount: qaBtn.isActive ? 0.65 : 0.35
                    shadow: 1
                    press: (qaMa.pressed || qaBtn.isDragSource) ? 1 : (qaMa.containsMouse ? 0.25 : 0)
                    pulse: qaBtn.togglePulse
                    Behavior on press { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                    Behavior on tintAmount { NumberAnimation { duration: 150 } }
                }

                Behavior on color {
                    enabled: card.panel.visible
                    ColorAnimation { duration: 150 }
                }

                scale: qaBtn.isDragSource ? 1.12 : (qaBtn.isDragTarget ? 1.06 : (qaMa.pressed ? 0.92 : (qaMa.containsMouse ? 1.03 : 1.0)))
                Behavior on scale {
                    enabled: card.panel.visible
                    NumberAnimation { duration: 200; easing.type: Easing.OutQuart }
                }

                Loader {
                    z: 3
                    anchors.fill: parent
                    active: Festive.onFor("syspanel")
                    sourceComponent: Component {
                        SystemPanelQuickActionChristmasDecor {
                            panel: card.panel
                            actionId: qaBtn.meta && qaBtn.meta.id ? String(qaBtn.meta.id) : ""
                            isActive: qaBtn.isActive
                            isHovered: qaMa.containsMouse
                            cornerRadius: qaBtn.radius
                            bulbColor: qaBtn.meta && qaBtn.meta.accent ? qaBtn.meta.accent : Festive.gold
                            seed: modelData.layoutIdx + 1
                            showHat: modelData.layoutIdx === 0
                            showHolly: modelData.layoutIdx === 3
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: card.panel.s(16)
                    color: card.panel.isBrutal
                        ? (qaBtn.isActive ? ThemeBackend.onColor(qaBtn.meta.accent) : (qaMa.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub))
                        : ((qaBtn.isActive && !qaGlass.active) ? ThemeBackend.onColor(qaBtn.meta.accent)
                            : ((qaBtn.isActive || qaMa.containsMouse) ? ThemeBackend.text : ThemeBackend.subtext1))
                    text: qaBtn.meta.icon
                    Behavior on color {
                        enabled: card.panel.visible
                        ColorAnimation { duration: 150 }
                    }
                }

                Rectangle {
                    visible: qaMa.containsMouse && qaBtn.meta.tip !== "" && card.controller.dragSourceIndex < 0
                    anchors.bottom: parent.top
                    anchors.bottomMargin: card.panel.s(4)
                    x: Math.max(-qaBtn.x, Math.min(innerGrid.width - qaBtn.x - width, (qaBtn.width - width) / 2))
                    width: Math.min(innerGrid.width, tipText.implicitWidth + card.panel.s(12))
                    height: tipText.implicitHeight + card.panel.s(6)
                    radius: card.panel.s(6)
                    color: card.panel.isBrutal ? ThemeBackend.brutalYellow : ThemeBackend.crust
                    border.width: card.panel.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                    border.color: card.panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.surface2
                    z: 50

                    Text {
                        id: tipText
                        anchors.centerIn: parent
                        text: card.panel.editMode
                            ? (qaBtn.isHiddenItem ? "Hidden (R-Click to show)" : "Drag · Tap to swap · R-Click: Hide")
                            : qaBtn.meta.tip
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: card.panel.s(9)
                        color: card.panel.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                    }
                }

                MouseArea {
                    id: qaMa
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                    property real pressCardX: 0
                    property real pressCardY: 0
                    property bool isDraggingThis: false
                    cursorShape: card.panel.editMode
                        ? (isDraggingThis ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                        : Qt.PointingHandCursor

                    // Map pointer coordinates to the static card (the delegate
                    // itself translates while dragging, so mouse.x/y in local
                    // coords would feed back and jitter — mapping fixes that).
                    function pointerInCard(mx, my) {
                        return qaMa.mapToItem(card, mx, my);
                    }

                    onPressed: (mouse) => {
                        if (card.panel.editMode && mouse.button === Qt.LeftButton) {
                            let p = pointerInCard(mouse.x, mouse.y);
                            pressCardX = p.x;
                            pressCardY = p.y;
                            isDraggingThis = false;
                        }
                    }

                    onPositionChanged: (mouse) => {
                        if (!card.panel.editMode || !(mouse.buttons & Qt.LeftButton)) return;
                        let p = pointerInCard(mouse.x, mouse.y);
                        let dx = p.x - pressCardX;
                        let dy = p.y - pressCardY;
                        let dist = Math.sqrt(dx * dx + dy * dy);
                        if (!isDraggingThis && dist > 4) {
                            isDraggingThis = true;
                            card.controller.dragSourceIndex = qaBtn.modelData.layoutIdx;
                            card.controller.selectedEditIndex = -1;
                        }
                        if (isDraggingThis) {
                            qaBtn.dragX = dx;
                            qaBtn.dragY = dy;
                            let controllerPt = card.mapToItem(card.controller, p.x, p.y);
                            card.controller.dragTargetIndex = card.controller.findDropTarget(controllerPt);
                        }
                    }

                    onReleased: (mouse) => {
                        if (isDraggingThis) {
                            qaBtn.dragX = 0;
                            qaBtn.dragY = 0;
                            isDraggingThis = false;
                            let src = card.controller.dragSourceIndex;
                            let tgt = card.controller.dragTargetIndex;
                            card.controller.dragSourceIndex = -1;
                            card.controller.dragTargetIndex = -1;
                            if (src >= 0 && tgt >= 0 && src !== tgt) {
                                Sounds.playSfx("system/quick_click.wav");
                                card.controller.moveToggle(src, tgt);
                            }
                            return;
                        }
                        if (card.panel.editMode) {
                            if (mouse.button === Qt.RightButton) {
                                card.controller.toggleHiddenAt(qaBtn.modelData.layoutIdx);
                            } else if (mouse.button === Qt.LeftButton) {
                                if (card.controller.selectedEditIndex < 0) {
                                    card.controller.selectedEditIndex = qaBtn.modelData.layoutIdx;
                                } else {
                                    Sounds.playSfx("system/quick_click.wav");
                                    card.controller.swapToggles(card.controller.selectedEditIndex, qaBtn.modelData.layoutIdx);
                                    card.controller.selectedEditIndex = -1;
                                }
                            }
                            return;
                        }
                        if (mouse.button === Qt.LeftButton || mouse.button === Qt.RightButton) {
                            card.controller.triggerToggle(qaBtn.modelData.id, mouse.button === Qt.RightButton);
                        }
                    }

                    onCanceled: {
                        if (isDraggingThis) {
                            qaBtn.dragX = 0;
                            qaBtn.dragY = 0;
                            isDraggingThis = false;
                            card.controller.dragSourceIndex = -1;
                            card.controller.dragTargetIndex = -1;
                        }
                    }
                }
            }
        }
    }
}
