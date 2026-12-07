import QtQuick
import "../../"

Canvas {
    id: root

    property int seed: 0
    property real cornerRadius: 0
    property real strength: 0.52
    property bool active: false

    visible: active && width >= 44 && height >= 18
    opacity: strength
    renderTarget: Canvas.FramebufferObject
    renderStrategy: Canvas.Threaded

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onSeedChanged: requestPaint()
    onVisibleChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const w = width;
        const h = height;
        if (w < 44 || h < 18) return;

        const inset = Math.min(Math.max(7, cornerRadius), w * 0.2);
        const unit = Math.max(0.7, Math.min(1.4, h / 30));
        let n = Math.abs(seed | 0) + 173;
        const rand = function() {
            n = (n * 1664525 + 1013904223) >>> 0;
            return n / 4294967296;
        };

        ctx.save();
        const narrow = h < 54;
        const pearlColors = [Ocean.cyan, Ocean.teal, Ocean.green, Ocean.blue];

        // Layered current lines form an ocean garland along the surface edge.
        ctx.lineWidth = Math.max(0.8, unit * 0.85);
        ctx.strokeStyle = Qt.rgba(Ocean.cyan.r, Ocean.cyan.g, Ocean.cyan.b, 0.68);
        ctx.beginPath();
        ctx.moveTo(inset, Math.max(3, h * 0.13));
        ctx.bezierCurveTo(w * 0.2, h * 0.02, w * 0.31, h * 0.3, w * 0.48, h * 0.14);
        ctx.bezierCurveTo(w * 0.66, h * 0.01, w * 0.75, h * 0.3, w - inset, h * 0.1);
        ctx.stroke();

        ctx.lineWidth = Math.max(0.55, unit * 0.5);
        ctx.strokeStyle = Qt.rgba(Ocean.sapphire.r, Ocean.sapphire.g, Ocean.sapphire.b, 0.4);
        ctx.beginPath();
        ctx.moveTo(inset * 1.5, Math.max(5, h * 0.24));
        ctx.bezierCurveTo(w * 0.3, h * 0.11, w * 0.52, h * 0.35, w * 0.7, h * 0.22);
        ctx.bezierCurveTo(w * 0.83, h * 0.13, w - inset * 2, h * 0.29, w - inset * 1.5, h * 0.2);
        ctx.stroke();

        const pearls = Math.max(4, Math.min(11, Math.floor(w / (narrow ? 62 : 118)) + 3));
        for (let i = 0; i < pearls; i++) {
            const step = (w - inset * 2) / Math.max(1, pearls - 1);
            const x = inset + step * i + (rand() - 0.5) * Math.min(7 * unit, step * 0.25);
            const wave = h * (0.13 + 0.045 * Math.sin(i * 1.7 + seed));
            const drop = narrow ? (h * (0.13 + rand() * 0.12)) : (h * (0.025 + rand() * 0.045));
            const y = Math.min(h * 0.48, wave + drop);
            const r = (narrow ? 1.35 : 1.05) * unit + rand() * 0.55 * unit;
            const color = pearlColors[i % pearlColors.length];

            if (narrow) {
                ctx.lineWidth = Math.max(0.5, unit * 0.42);
                ctx.strokeStyle = Qt.rgba(color.r, color.g, color.b, 0.46);
                ctx.beginPath();
                ctx.moveTo(x, wave + 1);
                ctx.quadraticCurveTo(x + (rand() - 0.5) * 3, y - r * 1.5, x, y - r * 0.5);
                ctx.stroke();
            }

            const halo = ctx.createRadialGradient(x, y, 0, x, y, r * (narrow ? 3.8 : 3.0));
            halo.addColorStop(0, Qt.rgba(color.r, color.g, color.b, 0.62));
            halo.addColorStop(0.28, Qt.rgba(color.r, color.g, color.b, 0.28));
            halo.addColorStop(1, Qt.rgba(color.r, color.g, color.b, 0));
            ctx.beginPath();
            ctx.fillStyle = halo;
            ctx.arc(x, y, r * (narrow ? 3.8 : 3.0), 0, Math.PI * 2);
            ctx.fill();

            ctx.beginPath();
            ctx.fillStyle = Qt.rgba(color.r, color.g, color.b, 0.92);
            ctx.arc(x, y, r, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.fillStyle = Qt.rgba(0.9, 1.0, 1.0, 0.82);
            ctx.arc(x - r * 0.25, y - r * 0.3, Math.max(0.45, r * 0.28), 0, Math.PI * 2);
            ctx.fill();
        }

        if (!narrow) {
            // Small bubble trails and four-point glints stay near the panel edges.
            for (let side = 0; side < 2; side++) {
                const x = side === 0 ? inset * 1.25 : w - inset * 1.25;
                for (let i = 0; i < 5; i++) {
                    const y = h * (0.38 + i * 0.115 + rand() * 0.035);
                    const r = (0.7 + rand() * 1.0) * unit;
                    ctx.beginPath();
                    ctx.strokeStyle = Qt.rgba(Ocean.cyan.r, Ocean.cyan.g, Ocean.cyan.b, 0.32 + rand() * 0.22);
                    ctx.lineWidth = Math.max(0.5, unit * 0.4);
                    ctx.arc(x + (rand() - 0.5) * 5 * unit, y, r, 0, Math.PI * 2);
                    ctx.stroke();
                }
            }
            for (let i = 0; i < 4; i++) {
                const x = inset + rand() * Math.max(1, w - inset * 2);
                const y = h * (0.28 + rand() * 0.48);
                const r = (1.1 + rand() * 0.8) * unit;
                ctx.strokeStyle = Qt.rgba(0.78, 0.98, 1.0, 0.58);
                ctx.lineWidth = Math.max(0.5, unit * 0.45);
                ctx.beginPath();
                ctx.moveTo(x - r, y); ctx.lineTo(x + r, y);
                ctx.moveTo(x, y - r); ctx.lineTo(x, y + r);
                ctx.stroke();
            }
        }
        ctx.restore();
    }
}
