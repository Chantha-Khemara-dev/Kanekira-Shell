import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

Item {
    id: pillsFaceRoot
    property var widget: null

    readonly property bool isVertical: widget ? widget.orientation === "vertical" : false
    readonly property int activeIdx: widget ? Number(widget.activeIndex) : -1

    implicitWidth: wsLayout.implicitWidth
    implicitHeight: wsLayout.implicitHeight

    Rectangle {
        id: activeHighlight
        z: 3
        radius: widget ? widget.s(widget.isCompact ? 7 : 8) : 8
        color: pillsGlass.active ? "transparent" : ((widget && widget.isCompact) ? Qt.lighter(widget.moduleAccent, 1.05) : widget.moduleAccent)

        GlassFill {
            id: pillsGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: widget.moduleAccent
            tintAmount: 0.5
            press: 0.3 + 0.7 * activeHighlight.lift
        }

        property int prevIdx: 0
        property int curIdx: widget ? widget.activeIndex : -1

        property real dragOffset: 0
        property bool isDragging: false
        property real dragPressPos: 0
        property int draggedWorkspaceIdx: -1

        function axisPos(mouse) {
            let pt = dragMouse.mapToItem(pillsFaceRoot, mouse.x, mouse.y);
            return pillsFaceRoot.isVertical ? pt.y : pt.x;
        }

        function nearestIndex(center) {
            if (!widget) return -1;
            let activeLen = widget.s(widget.isCompact ? 34 : 36);
            let inactiveLen = widget.s(widget.isCompact ? 16 : 18);
            let best = -1, bestDist = 1e9;
            for (let i = 0; i < widget.workspaceCount; i++) {
                if (typeof widget.isShown === "function" && !widget.isShown(i)) continue;
                let len = (i === curIdx) ? activeLen : inactiveLen;
                let c = getPos(i, curIdx) + len / 2;
                let d = Math.abs(c - center);
                if (d < bestDist) { bestDist = d; best = i; }
            }
            return best;
        }

        MouseArea {
            id: dragMouse
            anchors.fill: parent
            z: 10
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            preventStealing: true
            cursorShape: activeHighlight.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

            onPressed: (mouse) => {
                activeHighlight.dragPressPos = activeHighlight.axisPos(mouse);
                activeHighlight.dragOffset = 0;
                activeHighlight.isDragging = true;
            }

            onPositionChanged: (mouse) => {
                if (!activeHighlight.isDragging || !pressed || !widget) return;
                let off = activeHighlight.axisPos(mouse) - activeHighlight.dragPressPos;
                let len = activeHighlight.actualEnd - activeHighlight.actualStart;
                let total = pillsFaceRoot.isVertical ? wsLayout.height : wsLayout.width;
                let minOff = -activeHighlight.actualStart;
                let maxOff = total - len - activeHighlight.actualStart;
                activeHighlight.dragOffset = Math.max(minOff, Math.min(maxOff, off));

                // Update the visual position to follow the dragged workspace
                if (activeHighlight.draggedWorkspaceIdx >= 0) {
                    let spacing = widget.s(widget.isCompact ? 7 : 8);
                    let activeLen = widget.s(widget.isCompact ? 34 : 36);
                    let activeStart = activeHighlight.getPos(activeHighlight.draggedWorkspaceIdx, activeHighlight.draggedWorkspaceIdx);
                    activeHighlight.actualStart = activeStart + activeHighlight.dragOffset;
                    activeHighlight.actualEnd = activeHighlight.actualStart + activeLen;
                }
            }

            onReleased: (mouse) => {
                if (!activeHighlight.isDragging) return;
                let moved = Math.abs(activeHighlight.dragOffset) > 3;
                let len = activeHighlight.actualEnd - activeHighlight.actualStart;
                let center = activeHighlight.actualStart + activeHighlight.dragOffset + len / 2;
                let target = activeHighlight.nearestIndex(center);
                activeHighlight.isDragging = false;
                activeHighlight.dragOffset = 0;
                activeHighlight.draggedWorkspaceIdx = -1;

                // Reset actualStart/actualEnd to match curIdx
                activeHighlight.actualStart = activeHighlight.getPos(activeHighlight.curIdx, activeHighlight.curIdx);
                activeHighlight.actualEnd = activeHighlight.actualStart + widget.s(activeHighlight.isCompact ? 34 : 36);

                if (moved && widget && target >= 0 && target !== activeHighlight.curIdx)
                    widget.focusWorkspace(target);
            }

            onCanceled: {
                activeHighlight.isDragging = false;
                activeHighlight.dragOffset = 0;
                activeHighlight.draggedWorkspaceIdx = -1;

                // Reset to current workspace
                activeHighlight.actualStart = activeHighlight.getPos(activeHighlight.curIdx, activeHighlight.curIdx);
                activeHighlight.actualEnd = activeHighlight.actualStart + widget.s(activeHighlight.isCompact ? 34 : 36);
            }
        }

        Behavior on dragOffset {
            enabled: !activeHighlight.isDragging
            NumberAnimation { duration: 250; easing.type: Easing.OutQuint }
        }

        onCurIdxChanged: {
            if (curIdx >= 0 && prevIdx >= 0) {
                if (curIdx > prevIdx) {
                    startAnim.duration = 400;
                    endAnim.duration = 300;
                } else if (curIdx < prevIdx) {
                    startAnim.duration = 300;
                    endAnim.duration = 400;
                }
            }
            if (curIdx >= 0) {
                prevIdx = curIdx;
            }
        }

        function getPos(index, activeIndex) {
            if (index < 0 || !widget) return 0;
            let pos = 0;
            let spacing = widget.s(widget.isCompact ? 7 : 8);
            let activeLen = widget.s(widget.isCompact ? 34 : 36);
            let inactiveLen = widget.s(widget.isCompact ? 16 : 18);
            for (let i = 0; i < index; i++) {
                if (typeof widget.isShown === "function" && !widget.isShown(i))
                    continue;
                pos += (i === activeIndex ? activeLen : inactiveLen) + spacing;
            }
            return pos;
        }

        property real targetStart: {
            if (widget) {
                widget.hideEmptyWorkspaces;
                widget.activeIndex;
                widget.niriOccupiedMap;
                widget.swayOccupiedMap;
                widget.mangoOccupiedMap;
            }
            return (curIdx >= 0 && widget) ? getPos(curIdx, curIdx) : 0;
        }
        property real targetEnd: (curIdx >= 0 && widget) ? targetStart + widget.s(widget.isCompact ? 34 : 36) : 0
        property real actualStart: targetStart
        property real actualEnd: targetEnd

        Behavior on actualStart { NumberAnimation { id: startAnim; duration: 380; easing.type: Easing.OutQuint } }
        Behavior on actualEnd { NumberAnimation { id: endAnim; duration: 380; easing.type: Easing.OutQuint } }

        readonly property bool isMoving: Math.abs(actualStart - targetStart) > 0.5 || Math.abs(actualEnd - targetEnd) > 0.5
        property real lift: (pillsGlass.active && isMoving) ? 1.0 : 0.0
        Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        scale: 1.0 + 0.14 * lift
        transformOrigin: Item.Center

        readonly property real thickness: widget ? widget.s(widget.isCompact ? 16 : 18) : 18

        x: pillsFaceRoot.isVertical ? wsLayout.x + (wsLayout.width - width) / 2 : wsLayout.x + actualStart + dragOffset
        y: pillsFaceRoot.isVertical ? wsLayout.y + actualStart + dragOffset : wsLayout.y + (wsLayout.height - height) / 2
        width: pillsFaceRoot.isVertical ? thickness : actualEnd - actualStart
        height: pillsFaceRoot.isVertical ? actualEnd - actualStart : thickness
        opacity: (widget && widget.workspaceCount > 0 && widget.activeIndex >= 0) ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    AxisFlow {
        id: wsLayout
        vertical: pillsFaceRoot.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        z: 2
        anchors.centerIn: parent
        spacing: widget ? widget.s(widget.isCompact ? 7 : 8) : 8

        Repeater {
            model: widget ? widget.workspaceCount : 0

            delegate: Item {
                id: wsPill
                required property int index

                property bool isOccupied: widget ? widget.isOccupied(index) : false
                property bool isActive: pillsFaceRoot ? index === pillsFaceRoot.activeIdx : false
                property bool initAnimTrigger: false
                property bool shown: widget && typeof widget.isShown === "function" ? widget.isShown(index) : true

                visible: shown
                readonly property real length: shown
                    ? (isActive ? (widget ? widget.s(widget.isCompact ? 34 : 36) : 36) : (widget ? widget.s(widget.isCompact ? 16 : 18) : 18))
                    : 0
                readonly property real thickness: widget ? widget.s(widget.isCompact ? 16 : 18) : 18
                width: pillsFaceRoot.isVertical ? thickness : length
                height: pillsFaceRoot.isVertical ? length : thickness

                Behavior on width {
                    enabled: !pillsFaceRoot.isVertical
                    NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
                }
                Behavior on height {
                    enabled: pillsFaceRoot.isVertical
                    NumberAnimation { duration: 400; easing.type: Easing.OutQuint }
                }

                Rectangle {
                    id: wsVisualShape
                    anchors.fill: parent
                    radius: widget ? widget.s(widget.isCompact ? 8 : 10) : 10
                    color: (wsPill.isActive || pillsShapeGlass.active) ? "transparent" : Qt.alpha(wsPill.isOccupied ? ThemeBackend.surface2 : ((widget && widget.isCompact) ? ThemeBackend.surface1 : ThemeBackend.surface0), ThemeBackend.elementOpacity)

                    GlassFill {
                        id: pillsShapeGlass
                        anchors.fill: parent
                        radius: parent.radius
                        allowed: !wsPill.isActive
                        tintColor: wsPill.isOccupied ? ThemeBackend.surface2 : ThemeBackend.surface0
                        tintAmount: 0.3
                        press: wsPillMouse.pressed ? 0.8 : (wsPillMouse.containsMouse ? 0.25 : 0)
                    }

                    Behavior on color { ColorAnimation { duration: 250 } }

                    scale: wsPillMouse.pressed ? 0.88 : (wsPillMouse.containsMouse ? 1.08 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                }

                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    x: (!pillsFaceRoot.isVertical || wsPill.initAnimTrigger) ? 0 : (widget ? widget.s(15) : 15)
                    y: (pillsFaceRoot.isVertical || wsPill.initAnimTrigger) ? 0 : (widget ? widget.s(15) : 15)
                    Behavior on x { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                    Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.OutQuint } }
                }

                Component.onCompleted: {
                    if (widget && widget.barWindow && !widget.barWindow.startupCascadeFinished) {
                        animTimer.interval = index * 50 + 100;
                        if (widget.moduleActive) animTimer.start();
                    } else {
                        initAnimTrigger = true;
                    }
                }

                Timer {
                    id: animTimer
                    running: false
                    repeat: false
                    onTriggered: wsPill.initAnimTrigger = true
                }

                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                MouseArea {
                    id: wsPillMouse
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    anchors.fill: parent
                    onClicked: {
                        if (widget) widget.focusWorkspace(wsPill.index);
                    }
                }
            }
        }
    }
}
