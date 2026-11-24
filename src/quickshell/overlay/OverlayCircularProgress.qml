pragma ComponentBehavior: Bound
import QtQuick

Canvas {
    id: root

    property real value: 0
    property real lineWidth: 8
    property color colPrimary: OverlayLook.colPrimary
    property color colSecondary: OverlayLook.colRecessed

    property real animValue: root.value
    Behavior on animValue {
        NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
    }

    onAnimValueChanged: requestPaint()
    onColPrimaryChanged: requestPaint()
    onColSecondaryChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        const cx = width / 2;
        const cy = height / 2;
        const r = Math.max(4, Math.min(width, height) / 2 - root.lineWidth / 2 - 1);

        ctx.lineWidth = root.lineWidth;
        ctx.lineCap = "round";

        // Background track
        ctx.beginPath();
        ctx.arc(cx, cy, r, 0, Math.PI * 2, false);
        ctx.strokeStyle = root.colSecondary;
        ctx.stroke();

        // Progress arc
        const v = Math.max(0, Math.min(1, root.animValue));
        if (v > 0.002) {
            const start = -Math.PI / 2;
            const end = start + Math.PI * 2 * v;
            ctx.beginPath();
            ctx.arc(cx, cy, r, start, end, false);
            ctx.strokeStyle = root.colPrimary;
            ctx.stroke();
        }
    }
}
