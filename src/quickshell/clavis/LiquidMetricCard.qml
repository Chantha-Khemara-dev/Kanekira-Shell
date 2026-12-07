import QtQuick
import QtQuick.Layouts
import "../"

Rectangle {
    id: root

    required property string iconText
    required property string label
    required property string valueText
    required property string subText
    required property real level
    property bool active: true
    property color accentColor: ThemeBackend.mauve

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    readonly property real targetLevel: Math.max(0, Math.min(1, isNaN(level) ? 0 : level))
    property real animatedLevel: targetLevel
    Behavior on animatedLevel {
        NumberAnimation { duration: 480; easing.type: Easing.OutCubic }
    }

    readonly property real waveAmplitude: s(4.5) * Math.max(0, Math.min(1, animatedLevel / 0.08, (1 - animatedLevel) / 0.08))
    property real phase: 0.0

    radius: s(22)
    color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
    border.width: 1
    border.color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.28)
    clip: true

    Timer {
        interval: 33
        repeat: true
        running: root.active && root.visible
        onTriggered: {
            root.phase += 0.09;
            liquidCanvas.requestPaint();
        }
    }

    onAnimatedLevelChanged: liquidCanvas.requestPaint()

    Canvas {
        id: liquidCanvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);
            if (w <= 0 || h <= 0) return;

            const r = Math.min(root.radius, w / 2, h / 2);
            ctx.save();
            // Rounded rectangle clip path
            ctx.beginPath();
            ctx.moveTo(r, 0);
            ctx.lineTo(w - r, 0);
            ctx.quadraticCurveTo(w, 0, w, r);
            ctx.lineTo(w, h - r);
            ctx.quadraticCurveTo(w, h, w - r, h);
            ctx.lineTo(r, h);
            ctx.quadraticCurveTo(0, h, 0, h - r);
            ctx.lineTo(0, r);
            ctx.quadraticCurveTo(0, 0, r, 0);
            ctx.closePath();
            ctx.clip();

            const lvl = root.animatedLevel;
            if (lvl > 0.005) {
                const baseY = h * (1.0 - lvl);
                const amp = root.waveAmplitude;
                const ph = root.phase;

                // Back wave (lighter)
                ctx.fillStyle = Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22);
                ctx.beginPath();
                ctx.moveTo(0, h);
                for (let x = 0; x <= w; x += 6) {
                    const y = baseY + Math.sin((x / w) * Math.PI * 2.2 - ph * 0.85) * amp;
                    ctx.lineTo(x, y);
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fill();

                // Front wave
                ctx.fillStyle = Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.42);
                ctx.beginPath();
                ctx.moveTo(0, h);
                for (let x = 0; x <= w; x += 6) {
                    const y = baseY + Math.sin((x / w) * Math.PI * 2.0 + ph) * amp;
                    ctx.lineTo(x, y);
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fill();
            }
            ctx.restore();
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.s(11)
        spacing: root.s(2)

        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)

            Text {
                text: root.iconText
                color: root.accentColor
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(15)
            }

            Text {
                text: root.label
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }

        Item { Layout.fillHeight: true }

        Text {
            text: root.valueText
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(18)
            font.bold: true
        }

        Text {
            text: root.subText
            color: ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(10)
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
