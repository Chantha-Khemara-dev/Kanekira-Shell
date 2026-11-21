import QtQuick

ImageFaceMasked {
    minAspect: 1.0
    maxAspect: 1.0
    isRound: true

    maskPainter: function(ctx, w, h) {
        let cx = w / 2;
        let cy = h / 2;
        let baseR = Math.min(w, h) * 0.40;
        let amp = Math.min(w, h) * 0.095;
        let petals = 4;
        let steps = 160;
        ctx.beginPath();
        for (let i = 0; i <= steps; i++) {
            let t = (i / steps) * Math.PI * 2;
            let r = baseR + amp * Math.cos(petals * (t - Math.PI / 4));
            let x = cx + r * Math.cos(t);
            let y = cy + r * Math.sin(t);
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        ctx.closePath();
        ctx.fill();
    }
}
