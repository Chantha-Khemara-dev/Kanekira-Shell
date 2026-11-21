import QtQuick

ImageFaceMasked {
    minAspect: 1.0
    maxAspect: 1.0
    isRound: true

    maskPainter: function(ctx, w, h) {
        let s = Math.min(w, h);
        let cx = w / 2;
        let cy = h * 0.54;
        let scale = s / 34;
        let steps = 160;
        ctx.beginPath();
        for (let i = 0; i <= steps; i++) {
            let t = (i / steps) * Math.PI * 2;
            let hx = 16 * Math.pow(Math.sin(t), 3);
            let hy = -(13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t));
            let x = cx + hx * scale;
            let y = cy + (hy - 1.5) * scale;
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        ctx.closePath();
        ctx.fill();
    }
}
