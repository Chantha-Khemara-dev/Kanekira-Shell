pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root

    property real value: 0
    property real stepSize: 0.05
    signal moved(real value)
    signal committed(real value)

    implicitHeight: Math.round(22 * OverlayLook.d)
    implicitWidth: Math.round(120 * OverlayLook.d)

    property bool dragging: false
    property real _dragVal: root.value
    readonly property real shownValue: root.dragging ? root._dragVal : Math.max(0, Math.min(1, root.value))

    function snap(v: real): real {
        const clamped = Math.max(0, Math.min(1, v));
        if (root.stepSize <= 0) return clamped;
        return Math.max(0, Math.min(1, Math.round(clamped / root.stepSize) * root.stepSize));
    }

    function updateFromX(px: real): real {
        const pad = thumb.width / 2;
        const usable = Math.max(1, width - pad * 2);
        return root.snap((px - pad) / usable);
    }

    Rectangle {
        id: track
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: Math.round(5 * OverlayLook.d)
        radius: height / 2
        color: OverlayLook.colRecessed

        Rectangle {
            width: Math.max(0, Math.min(parent.width, thumb.x + thumb.width / 2))
            height: parent.height
            radius: height / 2
            color: OverlayLook.colPrimary
        }
    }

    Rectangle {
        id: thumb
        readonly property real thumbSize: root.dragging || mouseArea.containsMouse ? Math.round(15 * OverlayLook.d) : Math.round(13 * OverlayLook.d)
        width: thumbSize
        height: thumbSize
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max(0, Math.min(root.width - width, root.shownValue * (root.width - width)))
        color: OverlayLook.colOnLayer1
        border.width: 2
        border.color: OverlayLook.colPrimary
        Behavior on width { NumberAnimation { duration: 100 } }
        Behavior on height { NumberAnimation { duration: 100 } }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        preventStealing: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: mouse => {
            root.dragging = true;
            root._dragVal = root.updateFromX(mouse.x);
            root.moved(root._dragVal);
        }
        onPositionChanged: mouse => {
            if (!mouseArea.pressed) return;
            root._dragVal = root.updateFromX(mouse.x);
            root.moved(root._dragVal);
        }
        onReleased: {
            if (!root.dragging) return;
            root.dragging = false;
            root.committed(root._dragVal);
        }
        onCanceled: {
            root.dragging = false;
        }
    }
}
