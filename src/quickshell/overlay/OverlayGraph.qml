pragma ComponentBehavior: Bound
import QtQuick

Canvas {
    id: root

    property var values: []
    property int points: 60
    property color color: OverlayLook.colPrimary
    property real fillOpacity: 0.22
    property real lineWidth: 2

    onValuesChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        const vals = root.values || [];
        if (vals.length === 0 || width <= 0 || height <= 0) return;

        const n = Math.max(2, root.points);
        const count = Math.min(vals.length, n);
        const startIdx = vals.length - count;
        const step = width / (n - 1);
        const padTop = root.lineWidth;
        const usableH = Math.max(1, height - padTop);

        ctx.beginPath();
        for (let i = 0; i < count; i++) {
            const v = Math.max(0, Math.min(1, Number(vals[startIdx + i]) || 0));
            const x = (n - count + i) * step;
            const y = height - v * usableH;
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }

        ctx.strokeStyle = root.color;
        ctx.lineWidth = root.lineWidth;
        ctx.lineJoin = "round";
        ctx.lineCap = "round";
        ctx.stroke();

        // Fill under line
        const firstX = (n - count) * step;
        const lastX = (n - 1) * step;
        ctx.lineTo(lastX, height);
        ctx.lineTo(firstX, height);
        ctx.closePath();

        const grad = ctx.createLinearGradient(0, 0, 0, height);
        grad.addColorStop(0, Qt.rgba(root.color.r, root.color.g, root.color.b, root.fillOpacity));
        grad.addColorStop(1, Qt.rgba(root.color.r, root.color.g, root.color.b, 0.02));
        ctx.fillStyle = grad;
        ctx.fill();
    }
}
