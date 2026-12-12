pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var dockWindow
    property real dockRadius: ThemeBackend.borderRadius
    // Per-corner radii (-1 = use dockRadius) and the screen edge the dock is attached to ("" = none).
    property real radiusTL: -1
    property real radiusTR: -1
    property real radiusBR: -1
    property real radiusBL: -1
    property string openEdge: ""
    // Concave fillet radius where the dock meets the screen edge (0 = none).
    property real flare: 0
    property bool hasBackground: true
    property bool running: Festive.onFor("dock") && dockWindow.visible
    anchors.fill: parent
    enabled: false

    readonly property real u: dockWindow.s(1)
    readonly property bool isHorizontal: !dockWindow.isVertical
    readonly property real paintWidth: garlandCanvas.width > 0 ? garlandCanvas.width : decor.width
    readonly property real corner: Math.min(dockRadius, paintWidth / 2, height / 2)
    readonly property real garlandInset: hasBackground ? Math.max(corner * 0.75, 20 * u) : 14 * u
    readonly property real garlandSpan: Math.max(0, paintWidth - garlandInset * 2)
    readonly property real garlandHookY: hasBackground ? 1.8 * u : 1.6 * u
    readonly property real garlandSag: hasBackground ? 2.8 * u : 2.4 * u
    readonly property real garlandYOffset: hasBackground ? 0 : Math.max(0, decor.height - 11.5 * u)
    readonly property int garlandSwags: Math.max(2, Math.round(garlandSpan / (125 * u)))

    function garlandPoint(i, t) {
        let span = garlandSpan / garlandSwags;
        return {
            x: garlandInset + span * (i + t),
            y: garlandHookY + garlandSag * 4 * t * (1 - t),
            a: Math.atan2(garlandSag * 4 * (1 - 2 * t), span)
        };
    }

    readonly property var garlandBulbs: {
        let out = [];
        if (!isHorizontal || garlandSpan <= 0) return out;
        let palette = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(7311);
        let k = 0;
        for (let i = 0; i < garlandSwags; i++) {
            let ts = [0.25, 0.5, 0.75];
            for (let j = 0; j < ts.length; j++) {
                let p = garlandPoint(i, ts[j]);
                out.push({
                    x: p.x,
                    y: p.y,
                    c: palette[k % palette.length],
                    period: 850 + Math.floor(r() * 1400),
                    tilt: (r() - 0.5) * 16
                });
                k++;
            }
        }
        return out;
    }

    // Subtle twinkling golden star sparkles when dock has no background
    Repeater {
        model: [
            { fx: 0.08, fy: 0.16, size: 5.5, period: 1350 },
            { fx: 0.34, fy: 0.12, size: 4.8, period: 1750 },
            { fx: 0.66, fy: 0.14, size: 5.2, period: 1550 },
            { fx: 0.92, fy: 0.18, size: 5.0, period: 1900 }
        ]
        delegate: Item {
            id: sparkle
            required property var modelData
            visible: !decor.hasBackground
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.fx - width / 2
            y: decor.height * modelData.fy - height / 2
            property real tw: 0.25
            opacity: 0.65 * tw
            scale: 0.55 + 0.45 * tw
            rotation: 45 * tw

            SequentialAnimation on tw {
                running: decor.running && decor.visible && !decor.hasBackground
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: sparkle.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.2; duration: sparkle.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: sparkle.modelData.period }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.16)
                radius: height / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.16)
                height: parent.width
                radius: width / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.35
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }

    SettledCanvas {
        id: ringCanvas
        visible: decor.hasBackground
        readonly property bool flareH: decor.flare > 0.5 && (decor.openEdge === "bottom" || decor.openEdge === "top")
        readonly property real flareX: flareH ? decor.flare : 0
        x: -flareX
        targetWidth: decor.width + flareX * 2
        targetHeight: decor.height
        opacity: 0.45
        property real flr: flareX
        onFlrChanged: requestPaint()
        property real rad: decor.dockRadius
        property real rTL: decor.radiusTL
        property real rTR: decor.radiusTR
        property real rBR: decor.radiusBR
        property real rBL: decor.radiusBL
        property string openEdge: decor.openEdge
        property real unit: decor.u
        property color cream: Festive.cream
        property color red: Festive.red
        onVisibleChanged: if (visible) requestPaint()
        onRadChanged: requestPaint()
        onRTLChanged: requestPaint()
        onRTRChanged: requestPaint()
        onRBRChanged: requestPaint()
        onRBLChanged: requestPaint()
        onOpenEdgeChanged: requestPaint()
        onUnitChanged: requestPaint()
        onCreamChanged: requestPaint()
        onRedChanged: requestPaint()

        // Traces the outline with per-corner radii. When the dock is attached to a
        // screen edge, that edge is left open so no border is drawn against the screen.
        function tracePath(ctx, x, y, w, h, lw) {
            let maxR = Math.min(w / 2, h / 2);
            let clampR = function(v) { return Math.max(0, Math.min((v >= 0 ? v : rad) - lw / 2, maxR)); };
            let P = [[x, y], [x + w, y], [x + w, y + h], [x, y + h]];
            let R = [clampR(rTL), clampR(rTR), clampR(rBR), clampR(rBL)];
            let edgeIdx = ({ top: 0, right: 1, bottom: 2, left: 3 })[openEdge];
            ctx.beginPath();
            if (edgeIdx === undefined) {
                ctx.moveTo((P[0][0] + P[1][0]) / 2, P[0][1]);
                for (let i = 1; i <= 4; i++) {
                    let c = i % 4, n = (i + 1) % 4;
                    ctx.arcTo(P[c][0], P[c][1], P[n][0], P[n][1], R[c]);
                }
                ctx.closePath();
                return;
            }
            let k = edgeIdx;
            let s = P[(k + 1) % 4];
            let c1 = (k + 2) % 4, c2 = (k + 3) % 4;
            ctx.moveTo(s[0], s[1]);
            ctx.arcTo(P[c1][0], P[c1][1], P[c2][0], P[c2][1], R[c1]);
            ctx.arcTo(P[c2][0], P[c2][1], P[k][0], P[k][1], R[c2]);
            ctx.lineTo(P[k][0], P[k][1]);
        }

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0 || !visible) return;
            let lw = Math.max(1, unit * 1.1);
            ctx.lineWidth = lw;
            let d = Math.max(2, unit * 2.8);

            if (flr > 0.5) {
                // Attached horizontal dock: outline flares into the screen edge with concave fillets.
                let W = width, H = height, f = flr;
                ctx.save();
                let rTop1 = rTL, rTop2 = rTR;
                if (openEdge === "top") {
                    ctx.translate(0, H);
                    ctx.scale(1, -1);
                    rTop1 = rBL; rTop2 = rBR;
                }
                let x0 = f + lw / 2, x1 = W - f - lw / 2, y0 = lw / 2;
                let fe = Math.min(f, H - y0);
                let maxR = Math.max(0, Math.min((x1 - x0) / 2, H - y0 - fe));
                let r1 = Math.max(0, Math.min((rTop1 >= 0 ? rTop1 : rad) - lw / 2, maxR));
                let r2 = Math.max(0, Math.min((rTop2 >= 0 ? rTop2 : rad) - lw / 2, maxR));
                let path = function() {
                    ctx.beginPath();
                    ctx.moveTo(x0 - fe, H);
                    ctx.arcTo(x0, H, x0, H - fe, fe);
                    ctx.arcTo(x0, y0, x0 + r1, y0, r1);
                    ctx.arcTo(x1, y0, x1, y0 + r2, r2);
                    ctx.arcTo(x1, H, x1 + fe, H, fe);
                    ctx.lineTo(x1 + fe, H);
                };
                path();
                ctx.strokeStyle = cream;
                ctx.stroke();
                ctx.setLineDash([d, d]);
                ctx.lineDashOffset = 0;
                path();
                ctx.strokeStyle = red;
                ctx.stroke();
                ctx.restore();
                return;
            }

            let x = lw / 2, y = lw / 2, w = width - lw, h = height - lw;
            tracePath(ctx, x, y, w, h, lw);
            ctx.strokeStyle = cream;
            ctx.stroke();
            ctx.setLineDash([d, d]);
            ctx.lineDashOffset = 0;
            tracePath(ctx, x, y, w, h, lw);
            ctx.strokeStyle = red;
            ctx.stroke();
        }
    }

    SettledCanvas {
        id: snowRimCanvas
        visible: decor.hasBackground
        targetWidth: decor.width
        targetHeight: decor.height
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: decor.corner
        property real unit: decor.u
        onVisibleChanged: if (visible) requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0 || !visible) return;

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, rad, rad);
            ctx.clip();

            let r = Festive.rng(7319);
            let base = 2.0 * unit;
            let amp = 0.9 * unit;
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - 14 * unit * (0.7 + r() * 0.8));
                edge.push([px, base + (r() - 0.3) * amp]);
            }
            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.82));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.66));
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.7, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();

            let strokeCol = Qt.darker(shade, 1.3);
            ctx.beginPath();
            ctx.moveTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.7, b[0], b[1]);
            }
            ctx.lineWidth = Math.max(0.5, 0.45 * unit);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.32);
            ctx.stroke();

            let count = Math.floor(w / (44 * unit));
            for (let i = 0; i < count; i++) {
                let ix = 22 * unit + r() * Math.max(1, w - 44 * unit);
                let iw = (0.65 + r() * 0.55) * unit;
                let il = (1.8 + r() * 2.4) * unit;
                let top = base + 0.25 * unit;
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.78));
                ig.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.12));
                ctx.beginPath();
                ctx.moveTo(ix - iw, top);
                ctx.quadraticCurveTo(ix - iw * 0.3, top + il * 0.6, ix + iw * 0.12, top + il);
                ctx.quadraticCurveTo(ix + iw * 0.35, top + il * 0.5, ix + iw, top);
                ctx.closePath();
                ctx.fillStyle = ig;
                ctx.fill();
            }

            ctx.restore();
        }
    }

    SettledCanvas {
        id: garlandCanvas
        visible: decor.isHorizontal
        y: decor.garlandYOffset
        targetWidth: decor.width
        targetHeight: decor.garlandHookY + decor.garlandSag + 7 * decor.u
        property color pine: Festive.green
        property color bow: Festive.red
        property int swags: decor.garlandSwags
        property real unit: decor.u
        property bool hasBg: decor.hasBackground
        onVisibleChanged: if (visible) requestPaint()
        onHasBgChanged: requestPaint()
        onSwagsChanged: requestPaint()
        onPineChanged: requestPaint()
        onBowChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || decor.garlandSpan <= 0 || !visible) return;
            let r = Festive.rng(7329);
            let dark = Qt.darker(pine, 1.75);
            let mid = pine;
            let light = Qt.lighter(pine, 1.35);
            let needle = 2.4 * unit;
            ctx.lineCap = "round";

            for (let i = 0; i < swags; i++) {
                ctx.beginPath();
                for (let t = 0; t <= 1.0001; t += 0.025) {
                    let p = decor.garlandPoint(i, t);
                    if (t === 0) ctx.moveTo(p.x, p.y);
                    else ctx.lineTo(p.x, p.y);
                }
                ctx.strokeStyle = dark;
                ctx.lineWidth = 2.0 * unit;
                ctx.stroke();

                let span = decor.garlandSpan / swags;
                let n = Math.ceil(span / (1.8 * unit));
                for (let k = 0; k <= n; k++) {
                    let p = decor.garlandPoint(i, k / n);
                    let side = (k % 2 === 0) ? 1 : -1;
                    let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                    let len = needle * (0.65 + r() * 0.5);
                    ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                    ctx.lineWidth = Math.max(0.65, 0.72 * unit);
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                    ctx.stroke();
                }
            }

            function drawBow(cx, cy) {
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(unit * 0.72, unit * 0.72);
                ctx.fillStyle = Qt.darker(bow, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.8, 5.8); ctx.lineTo(-1.4, 5.1); ctx.lineTo(-0.5, 6.4); ctx.lineTo(0, 1);
                ctx.moveTo(0.5, 0.5); ctx.lineTo(2.8, 5.8); ctx.lineTo(1.4, 5.1); ctx.lineTo(0.5, 6.4); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = bow;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.2, -5.2, -2.2, -4.4, 0.4); ctx.bezierCurveTo(-3.8, 2.0, -1.4, 1.2, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.2, 5.2, -2.2, 4.4, 0.4); ctx.bezierCurveTo(3.8, 2.0, 1.4, 1.2, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(bow, 1.6);
                ctx.lineWidth = 0.5;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.15, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(bow, 1.15);
                ctx.fill();
                ctx.restore();
            }

            for (let i = 1; i < swags; i++) {
                let p = decor.garlandPoint(i, 0);
                drawBow(p.x, p.y);
            }
        }
    }

    Repeater {
        model: decor.garlandBulbs
        delegate: FestiveBulb {
            required property var modelData
            visible: decor.isHorizontal
            u: 0.68 * decor.u
            x: modelData.x * (decor.paintWidth > 0 ? decor.width / decor.paintWidth : 1) - width / 2
            y: decor.garlandYOffset + modelData.y + 0.3 * decor.u
            rotation: modelData.tilt
            transformOrigin: Item.Top
            bulbColor: modelData.c
            period: modelData.period
            running: decor.running && decor.visible
        }
    }

    FestiveHolly {
        u: 0.78 * decor.u
        mirrored: !I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl
            ? (decor.hasBackground ? -width * 0.22 : -width * 0.10)
            : (decor.hasBackground ? decor.width - width * 0.78 : decor.width - width * 0.90)
        y: decor.hasBackground ? -height * 0.16 : -height * 0.06
    }

    SantaHat {
        u: 0.80 * decor.u
        swaying: decor.running && decor.visible
        baseRotation: I18n.rtl ? 16 : -16
        x: I18n.rtl
            ? (decor.hasBackground ? decor.width - width * 0.68 : decor.width - width * 0.68 - 4 * decor.u)
            : (decor.hasBackground ? -width * 0.32 : -width * 0.32 + 4 * decor.u)
        y: decor.hasBackground ? -height * 0.54 : -height * 0.36
    }
}
