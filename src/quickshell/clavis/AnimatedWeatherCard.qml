import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: root

    property bool active: true

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    readonly property int code: (typeof Weather !== "undefined") ? Number(Weather.currentCode) : -1
    readonly property bool isDay: (typeof Weather !== "undefined") ? (Number(Weather.currentIsDay) === 1) : true

    readonly property string conditionType: {
        if (code === 0 || code === 1) return "clear";
        if (code === 2 || code === 3 || code === 45 || code === 48) return "cloudy";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "rain";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
        if (code >= 95 && code <= 99) return "storm";
        return "cloudy";
    }

    readonly property string conditionText: {
        if (code === 0) return isDay ? "Clear Sky" : "Clear Night";
        if (code === 1) return "Mainly Clear";
        if (code === 2) return "Partly Cloudy";
        if (code === 3) return "Overcast";
        if (code === 45 || code === 48) return "Foggy";
        if (code >= 51 && code <= 57) return "Drizzle";
        if (code >= 61 && code <= 67) return "Rain";
        if (code >= 71 && code <= 77) return "Snow";
        if (code >= 80 && code <= 82) return "Rain Showers";
        if (code === 85 || code === 86) return "Snow Showers";
        if (code >= 95) return "Thunderstorm";
        return "Weather";
    }

    readonly property string locationName: {
        if (typeof Weather === "undefined" || !Weather.activeLocation) return "Local Weather";
        return String(Weather.activeLocation.name || Weather.activeLocation.city || "Local Weather");
    }

    readonly property color skyTop: {
        if (conditionType === "storm") return "#1e2235";
        if (conditionType === "rain") return isDay ? "#2c3e55" : "#182030";
        if (conditionType === "snow") return isDay ? "#4f6d8c" : "#1f2a3c";
        if (conditionType === "clear") return isDay ? "#2563eb" : "#0f172a";
        return isDay ? "#3b5978" : "#1a2234";
    }

    readonly property color skyBottom: {
        if (conditionType === "storm") return "#312e4a";
        if (conditionType === "rain") return isDay ? "#475f7a" : "#222f46";
        if (conditionType === "snow") return isDay ? "#82a0bc" : "#2f3f58";
        if (conditionType === "clear") return isDay ? "#60a5fa" : "#1e1b4b";
        return isDay ? "#647d96" : "#29354d";
    }

    radius: s(22)
    clip: true
    border.width: 1
    border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.14)

    gradient: Gradient {
        GradientStop { position: 0.0; color: root.skyTop }
        GradientStop { position: 1.0; color: root.skyBottom }
    }

    property real animTick: 0.0

    Timer {
        interval: 33
        repeat: true
        running: root.active && root.visible
        onTriggered: {
            root.animTick += 0.033;
            weatherCanvas.requestPaint();
        }
    }

    Canvas {
        id: weatherCanvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0) return;

            const t = root.animTick;
            const cond = root.conditionType;

            if (cond === "clear" && root.isDay) {
                const cx = w * 0.80;
                const cy = h * 0.34;
                const r = Math.min(w, h) * 0.17;

                // Soft glow
                const grad = ctx.createRadialGradient(cx, cy, r * 0.3, cx, cy, r * 2.4);
                grad.addColorStop(0, "rgba(253, 224, 71, 0.55)");
                grad.addColorStop(1, "rgba(253, 224, 71, 0.0)");
                ctx.fillStyle = grad;
                ctx.beginPath();
                ctx.arc(cx, cy, r * 2.4, 0, Math.PI * 2);
                ctx.fill();

                // Rotating rays
                ctx.strokeStyle = "rgba(254, 240, 138, 0.65)";
                ctx.lineWidth = 2;
                for (let i = 0; i < 8; i++) {
                    const ang = t * 0.5 + (i * Math.PI) / 4;
                    ctx.beginPath();
                    ctx.moveTo(cx + Math.cos(ang) * (r * 1.25), cy + Math.sin(ang) * (r * 1.25));
                    ctx.lineTo(cx + Math.cos(ang) * (r * 1.65), cy + Math.sin(ang) * (r * 1.65));
                    ctx.stroke();
                }

                // Sun core
                ctx.fillStyle = "#fde047";
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.fill();
            } else if (cond === "clear" && !root.isDay) {
                // Twinkling stars
                for (let i = 0; i < 14; i++) {
                    const sx = ((i * 73 + 19) % 92) * 0.01 * w;
                    const sy = ((i * 41 + 13) % 76) * 0.01 * h;
                    const alpha = 0.25 + 0.65 * (0.5 + 0.5 * Math.sin(t * 2.2 + i * 1.7));
                    ctx.fillStyle = "rgba(248, 250, 252, " + alpha.toFixed(2) + ")";
                    ctx.beginPath();
                    ctx.arc(sx, sy, (i % 3 === 0 ? 1.8 : 1.1), 0, Math.PI * 2);
                    ctx.fill();
                }

                // Crescent moon
                const mx = w * 0.80;
                const my = h * 0.34;
                const mr = Math.min(w, h) * 0.15;
                ctx.fillStyle = "#fef9c3";
                ctx.beginPath();
                ctx.arc(mx, my, mr, 0, Math.PI * 2);
                ctx.fill();
                ctx.fillStyle = root.skyTop;
                ctx.beginPath();
                ctx.arc(mx + mr * 0.42, my - mr * 0.22, mr * 0.85, 0, Math.PI * 2);
                ctx.fill();
            }

            if (cond === "cloudy" || cond === "rain" || cond === "storm" || cond === "snow") {
                // Layered drifting clouds
                const drawCloud = (cx, cy, scale, alpha) => {
                    ctx.fillStyle = "rgba(255, 255, 255, " + alpha + ")";
                    ctx.beginPath();
                    ctx.arc(cx, cy, 14 * scale, 0, Math.PI * 2);
                    ctx.arc(cx + 14 * scale, cy - 5 * scale, 17 * scale, 0, Math.PI * 2);
                    ctx.arc(cx + 30 * scale, cy, 13 * scale, 0, Math.PI * 2);
                    ctx.fill();
                };
                const drift1 = ((t * 10) % (w + 90)) - 60;
                const drift2 = ((t * 6 + w * 0.5) % (w + 90)) - 60;
                drawCloud(drift1, h * 0.28, 1.05, 0.22);
                drawCloud(drift2, h * 0.42, 0.85, 0.16);
            }

            if (cond === "rain" || cond === "storm") {
                ctx.strokeStyle = "rgba(186, 230, 253, 0.55)";
                ctx.lineWidth = 1.5;
                for (let i = 0; i < 18; i++) {
                    const rx = ((i * 53 + t * 55) % (w + 20)) - 10;
                    const ry = ((i * 37 + t * 210) % (h + 20)) - 10;
                    ctx.beginPath();
                    ctx.moveTo(rx, ry);
                    ctx.lineTo(rx - 4, ry + 11);
                    ctx.stroke();
                }
                if (cond === "storm" && Math.sin(t * 4.7) > 0.96) {
                    ctx.fillStyle = "rgba(255, 255, 255, 0.16)";
                    ctx.fillRect(0, 0, w, h);
                }
            } else if (cond === "snow") {
                ctx.fillStyle = "rgba(241, 245, 249, 0.80)";
                for (let i = 0; i < 20; i++) {
                    const sx = ((i * 47 + Math.sin(t * 1.5 + i) * 14) % w + w) % w;
                    const sy = ((i * 31 + t * 48) % (h + 10)) - 5;
                    ctx.beginPath();
                    ctx.arc(sx, sy, (i % 2 === 0 ? 2.2 : 1.5), 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: root.s(16)
        spacing: root.s(12)

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: root.s(2)

            Text {
                text: (typeof Weather !== "undefined") ? Weather.currentTempFormatted : "--°"
                color: "#ffffff"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(28)
                font.bold: true
            }

            Text {
                text: root.conditionText
                color: Qt.rgba(1, 1, 1, 0.90)
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                text: root.locationName
                color: Qt.rgba(1, 1, 1, 0.72)
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(10)
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }
}
