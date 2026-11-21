import QtQuick

ImageFaceMasked {
    minAspect: 0.5
    maxAspect: 2.0

    maskPainter: function(ctx, w, h) {
        let rx = w / 2;
        let ry = h / 2;
        let n = 4.2;
        let steps = 96;
        ctx.beginPath();
        for (let i = 0; i <= steps; i++) {
            let t = (i / steps) * Math.PI * 2;
            let cosT = Math.cos(t);
            let sinT = Math.sin(t);
            let x = rx + rx * Math.sign(cosT) * Math.pow(Math.abs(cosT), 2 / n);
            let y = ry + ry * Math.sign(sinT) * Math.pow(Math.abs(sinT), 2 / n);
            if (i === 0) ctx.moveTo(x, y);
            else ctx.lineTo(x, y);
        }
        ctx.closePath();
        ctx.fill();
    }
}
