import QtQuick

ImageFaceMasked {
    minAspect: 1.0
    maxAspect: 1.0
    isRound: true

    maskPainter: function(ctx, w, h) {
        let cx = w / 2;
        let cy = h / 2;
        let r = Math.min(w, h) * 0.48;
        let sides = 6;
        let cornerR = r * 0.16;
        let pts = [];
        for (let i = 0; i < sides; i++) {
            let a = (i / sides) * Math.PI * 2 - Math.PI / 2;
            pts.push({ x: cx + r * Math.cos(a), y: cy + r * Math.sin(a) });
        }
        ctx.beginPath();
        for (let i = 0; i < sides; i++) {
            let prev = pts[(i - 1 + sides) % sides];
            let curr = pts[i];
            let next = pts[(i + 1) % sides];
            let dx1 = prev.x - curr.x, dy1 = prev.y - curr.y;
            let dx2 = next.x - curr.x, dy2 = next.y - curr.y;
            let len1 = Math.hypot(dx1, dy1) || 1;
            let len2 = Math.hypot(dx2, dy2) || 1;
            let p1x = curr.x + (dx1 / len1) * cornerR;
            let p1y = curr.y + (dy1 / len1) * cornerR;
            let p2x = curr.x + (dx2 / len2) * cornerR;
            let p2y = curr.y + (dy2 / len2) * cornerR;
            if (i === 0) ctx.moveTo(p1x, p1y);
            else ctx.lineTo(p1x, p1y);
            ctx.quadraticCurveTo(curr.x, curr.y, p2x, p2y);
        }
        ctx.closePath();
        ctx.fill();
    }
}
