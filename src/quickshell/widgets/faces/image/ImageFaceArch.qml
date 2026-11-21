import QtQuick

ImageFaceMasked {
    minAspect: 0.5
    maxAspect: 1.2

    maskPainter: function(ctx, w, h) {
        let rTop = Math.min(w / 2, h * 0.55);
        let rBot = Math.min(w, h) * 0.08;
        ctx.beginPath();
        ctx.moveTo(0, rTop);
        ctx.arc(w / 2, rTop, w / 2, Math.PI, 0, false);
        ctx.lineTo(w, h - rBot);
        ctx.quadraticCurveTo(w, h, w - rBot, h);
        ctx.lineTo(rBot, h);
        ctx.quadraticCurveTo(0, h, 0, h - rBot);
        ctx.closePath();
        ctx.fill();
    }
}
