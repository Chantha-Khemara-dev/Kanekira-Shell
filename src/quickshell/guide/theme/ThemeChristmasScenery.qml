import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Item {
    id: card
    required property var tab
    readonly property var rootObj: tab.rootObj

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { card.brutalCfgRev++; }
        function onSettingsLoaded() { card.brutalCfgRev++; }
        function onRawSettingsChanged() { card.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void card.brutalCfgRev;
        if (card.tab && card.tab.brutalUi !== undefined) return Boolean(card.tab.brutalUi);
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: (card.tab && card.tab.brutalInk) ? card.tab.brutalInk : "#141417"
    readonly property color brutalCream: (card.tab && card.tab.brutalCream) ? card.tab.brutalCream : ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: (card.tab && card.tab.brutalCreamAlt) ? card.tab.brutalCreamAlt : ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: (card.tab && card.tab.brutalYellow) ? card.tab.brutalYellow : "#fee440"
    readonly property color brutalPurple: (card.tab && card.tab.brutalPurple) ? card.tab.brutalPurple : "#a370f7"
    readonly property color brutalTeal: (card.tab && card.tab.brutalTeal) ? card.tab.brutalTeal : "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: (card.tab && card.tab.brutalBorder)
        ? card.tab.brutalBorder
        : Math.max(2, Math.round(card.s(2)))

    onIsBrutalChanged: {
        toggleGlow.requestPaint();
        snowCanvas.requestPaint();
        hollyCanvas.requestPaint();
        treeCanvas.requestPaint();
    }

    Layout.fillWidth: true
    implicitHeight: row.implicitHeight

    function s(v) { return row.s(v); }
    readonly property real radius: card.isBrutal ? card.s(10) : ThemeBackend.borderRadius
    readonly property bool lit: tab.currentChristmasDecorations
    readonly property bool running: lit && visible && tab.visible

    property bool armed: false
    Timer {
        interval: 120
        running: !card.armed && card.visible && card.tab.visible
        onTriggered: card.armed = true
    }

    Rectangle {
        anchors.fill: parent
        visible: card.lit || card.isBrutal
        radius: card.radius
        color: card.isBrutal
            ? (card.lit ? card.brutalCreamAlt : card.brutalCream)
            : "transparent"
        border.width: card.isBrutal ? card.brutalBorder : 0
        border.color: card.isBrutal ? card.brutalInk : "transparent"
        gradient: (!card.isBrutal && card.lit) ? Gradient {
            GradientStop { position: 0.0; color: Qt.alpha(Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.14)), 0.55) }
            GradientStop { position: 1.0; color: Qt.alpha(Qt.tint(ThemeBackend.surface0, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.18)), 0.55) }
        } : null
    }

    Item {
        anchors.fill: parent
        visible: card.lit
        clip: true

        Loader {
            id: sceneryLoader
            anchors.fill: parent
            asynchronous: true
            active: card.armed && card.lit
            source: "ThemeChristmasScenery.qml"
            opacity: status === Loader.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        }

        Binding { target: sceneryLoader.item; property: "u"; value: card.s(1); when: sceneryLoader.item !== null }
        Binding { target: sceneryLoader.item; property: "lit"; value: card.lit; when: sceneryLoader.item !== null }
        Binding { target: sceneryLoader.item; property: "running"; value: card.running; when: sceneryLoader.item !== null }
        Binding { target: sceneryLoader.item; property: "radius"; value: card.radius; when: sceneryLoader.item !== null }
        Binding {
            target: sceneryLoader.item
            property: "isBrutal"
            value: card.isBrutal
            when: sceneryLoader.item !== null && sceneryLoader.item.hasOwnProperty("isBrutal")
        }

        Loader {
            id: garlandsLoader
            anchors.fill: parent
            asynchronous: true
            active: card.armed && card.lit && sceneryLoader.status === Loader.Ready
            source: "ThemeChristmasGarlands.qml"
            opacity: status === Loader.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
        }

        Binding { target: garlandsLoader.item; property: "u"; value: card.s(1); when: garlandsLoader.item !== null }
        Binding { target: garlandsLoader.item; property: "lit"; value: card.lit; when: garlandsLoader.item !== null }
        Binding { target: garlandsLoader.item; property: "running"; value: card.running; when: garlandsLoader.item !== null }
        Binding { target: garlandsLoader.item; property: "inset"; value: Math.max(card.radius, card.s(6)); when: garlandsLoader.item !== null }
    }

    SettingsRow {
        id: row
        anchors.left: parent.left
        anchors.right: parent.right
        rootObj: card.rootObj
        settingId: "christmas_decorations"
        icon: card.lit ? " " : "󰋑"
        iconTextColor: card.lit
            ? "transparent"
            : (card.isBrutal ? card.brutalInk : ThemeBackend.mauve)
        cornerRadius: card.radius
        verticalPadding: card.lit ? row.s(22) : row.s(14)
        baseColor: (card.lit || card.isBrutal) ? "transparent" : ThemeBackend.surface0
        hoverColor: card.lit
            ? "transparent"
            : (card.isBrutal ? Qt.alpha(card.brutalYellow, 0.25) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"
        title: I18n.t("guide.theme.christmas_decorations.title", "Enable christmas decorations")
        description: I18n.t("guide.theme.christmas_decorations.desc", "Decorate the network popup, dashboard, system panel and other shell windows for the holidays")
        searchKeywords: "christmas xmas new year holiday festive winter snow decorations decor garland lights santa"

        Item {
            id: toggleSlot
            readonly property real tu: xmasToggle.trackHeight / 24
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: xmasToggle.implicitWidth
            implicitHeight: xmasToggle.implicitHeight + 4 * toggleSlot.tu

            property real pulse: 1
            SequentialAnimation on pulse {
                running: card.running
                loops: Animation.Infinite
                NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine }
            }

            Canvas {
                id: toggleGlow
                visible: card.lit
                anchors.centerIn: xmasToggle
                width: xmasToggle.trackWidth + 44 * toggleSlot.tu
                height: xmasToggle.trackHeight + 30 * toggleSlot.tu
                opacity: card.lit ? 0.55 + 0.45 * toggleSlot.pulse : 0.7
                property color tint: card.isBrutal
                    ? card.brutalYellow
                    : (card.lit ? Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25)) : Festive.red)
                onTintChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height;
                    if (w <= 0 || h <= 0) return;
                    ctx.save();
                    ctx.translate(w / 2, h / 2);
                    ctx.scale(w / h, 1);
                    let g = ctx.createRadialGradient(0, 0, 0, 0, 0, h / 2);
                    g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, 0.42));
                    g.addColorStop(0.45, Qt.rgba(tint.r, tint.g, tint.b, 0.2));
                    g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
                    ctx.fillStyle = g;
                    ctx.beginPath();
                    ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
                    ctx.fill();
                    ctx.restore();
                }
            }

            Toggle {
                id: xmasToggle
                anchors.centerIn: parent
                anchors.verticalCenterOffset: card.lit ? 1 * toggleSlot.tu : 0
                checked: card.lit
                accentColor: card.isBrutal ? card.brutalTeal : Festive.green
                baseColor: card.isBrutal ? card.brutalCreamAlt : ThemeBackend.surface1
                handleColor: card.isBrutal ? card.brutalInk : (card.lit ? Festive.cream : ThemeBackend.crust)
                handleOffColor: card.isBrutal ? card.brutalInk : ThemeBackend.text
                onToggled: function(val) {
                    card.tab.updateChristmasDecorationsSetting(val);
                }
            }

            Item {
                id: toggleDecor
                visible: card.lit
                anchors.centerIn: xmasToggle
                width: xmasToggle.trackWidth
                height: xmasToggle.trackHeight

                Canvas {
                    id: snowCanvas
                    x: parent.height * 0.3
                    y: -3 * toggleSlot.tu
                    width: parent.width - parent.height * 0.6
                    height: 7 * toggleSlot.tu
                    property color snow: card.isBrutal ? card.brutalCream : Festive.snow
                    property color shade: card.isBrutal ? card.brutalTeal : Festive.snowShade
                    onWidthChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        let w = width, h = height;
                        if (w <= 0) return;
                        let r = Festive.rng(61);
                        let g = ctx.createLinearGradient(0, 0, 0, h);
                        g.addColorStop(0, snow);
                        g.addColorStop(1, shade);
                        ctx.beginPath();
                        ctx.moveTo(0, h * 0.55);
                        ctx.quadraticCurveTo(w * 0.05, h * 0.1, w * 0.2, h * 0.2);
                        for (let i = 1; i <= 4; i++) {
                            let x = w * (0.2 + i * 0.18);
                            ctx.quadraticCurveTo(x - w * 0.09, -h * 0.05 + r() * h * 0.2, Math.min(w, x), h * (0.15 + r() * 0.15));
                        }
                        ctx.lineTo(w, h * 0.55);
                        ctx.quadraticCurveTo(w * 0.85, h * 0.62, w * 0.72, h * 0.5);
                        ctx.quadraticCurveTo(w * 0.69, h * 0.95, w * 0.66, h * 0.5);
                        ctx.quadraticCurveTo(w * 0.4, h * 0.6, w * 0.3, h * 0.52);
                        ctx.quadraticCurveTo(w * 0.27, h * 0.85, w * 0.24, h * 0.5);
                        ctx.quadraticCurveTo(w * 0.1, h * 0.62, 0, h * 0.55);
                        ctx.closePath();
                        ctx.fillStyle = g;
                        ctx.fill();
                        if (card.isBrutal) {
                            ctx.strokeStyle = card.brutalInk;
                            ctx.lineWidth = Math.max(0.8, 0.7 * toggleSlot.tu);
                            ctx.stroke();
                        }
                    }
                }

                Canvas {
                    id: hollyCanvas
                    readonly property real u: toggleSlot.tu
                    x: -4 * u
                    y: -5 * u
                    width: 14 * u
                    height: 11 * u
                    property color leaf: card.isBrutal ? card.brutalTeal : Festive.green
                    property color berry: card.isBrutal ? card.brutalCoral : Festive.red
                    onUChanged: requestPaint()
                    onLeafChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        ctx.scale(u, u);
                        function lf(cx, cy, ang) {
                            ctx.save();
                            ctx.translate(cx, cy);
                            ctx.rotate(ang);
                            ctx.beginPath();
                            ctx.moveTo(0, 0);
                            ctx.quadraticCurveTo(2, -2.2, 4, -1.4);
                            ctx.quadraticCurveTo(5, -2.6, 7, -1.2);
                            ctx.quadraticCurveTo(6, 0, 7, 1.2);
                            ctx.quadraticCurveTo(5, 2.6, 4, 1.4);
                            ctx.quadraticCurveTo(2, 2.2, 0, 0);
                            let g = ctx.createLinearGradient(0, -2, 0, 2);
                            g.addColorStop(0, Qt.lighter(leaf, 1.3));
                            g.addColorStop(1, card.isBrutal ? leaf : Qt.darker(leaf, 1.5));
                            ctx.fillStyle = g;
                            ctx.fill();
                            ctx.strokeStyle = card.isBrutal ? card.brutalInk : Qt.rgba(1, 1, 1, 0.3);
                            ctx.lineWidth = card.isBrutal ? 0.65 : 0.35;
                            ctx.beginPath();
                            ctx.moveTo(0.6, 0);
                            ctx.lineTo(6.2, 0);
                            ctx.stroke();
                            ctx.restore();
                        }
                        lf(5.5, 5.5, Math.PI + 0.35);
                        lf(5.5, 5.5, -0.25);
                        let bs = [[5, 5], [6.8, 6], [5.6, 7.2]];
                        for (let i = 0; i < bs.length; i++) {
                            let rg = ctx.createRadialGradient(bs[i][0] - 0.4, bs[i][1] - 0.4, 0.1, bs[i][0], bs[i][1], 1.3);
                            rg.addColorStop(0, Qt.lighter(berry, 1.5));
                            rg.addColorStop(1, card.isBrutal ? berry : Qt.darker(berry, 1.4));
                            ctx.fillStyle = rg;
                            ctx.beginPath();
                            ctx.arc(bs[i][0], bs[i][1], 1.2, 0, Math.PI * 2);
                            ctx.fill();
                            if (card.isBrutal) {
                                ctx.strokeStyle = card.brutalInk;
                                ctx.lineWidth = 0.55;
                                ctx.stroke();
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: treeIcon
        visible: card.lit
        readonly property real u: card.s(1)
        width: card.s(row.iconSize)
        height: width
        x: I18n.rtl ? card.width - row.horizontalPadding - width : row.horizontalPadding
        y: (card.height - height) / 2

        property real glow: 1
        SequentialAnimation on glow {
            running: card.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutSine }
        }

        Rectangle {
            visible: card.lit
            x: parent.width / 2 - width / 2
            y: 4 * treeIcon.u - height / 2
            width: 16 * treeIcon.u
            height: width
            radius: width / 2
            color: Qt.rgba(card.isBrutal ? card.brutalYellow.r : Festive.gold.r,
                           card.isBrutal ? card.brutalYellow.g : Festive.gold.g,
                           card.isBrutal ? card.brutalYellow.b : Festive.gold.b,
                           0.3 * treeIcon.glow)
        }

        Canvas {
            id: treeCanvas
            anchors.fill: parent
            property bool lit: card.lit
            property color pine: card.isBrutal ? card.brutalTeal : Festive.green
            property color gold: card.isBrutal ? card.brutalYellow : Festive.gold
            property color red: card.isBrutal ? card.brutalCoral : Festive.red
            property color blue: card.isBrutal ? card.brutalPurple : Festive.blue
            property color dim: card.isBrutal ? card.brutalCreamAlt : ThemeBackend.overlay0
            onLitChanged: requestPaint()
            onPineChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let u = treeIcon.u;
                ctx.scale(u, u);
                ctx.fillStyle = "#6b4a2b";
                ctx.fillRect(14, 25, 4, 5);
                if (card.isBrutal) {
                    ctx.strokeStyle = card.brutalInk;
                    ctx.lineWidth = 0.8;
                    ctx.strokeRect(14, 25, 4, 5);
                }
                let tiers = [[16, 6, 7, 14], [16, 11, 9.5, 20], [16, 16, 12, 26]];
                for (let i = 0; i < tiers.length; i++) {
                    let t = tiers[i];
                    let g = ctx.createLinearGradient(0, t[1], 0, t[3]);
                    g.addColorStop(0, Qt.lighter(pine, 1.2));
                    g.addColorStop(1, card.isBrutal ? pine : Qt.darker(pine, 1.5));
                    ctx.beginPath();
                    ctx.moveTo(t[0], t[1]);
                    ctx.lineTo(t[0] + t[2], t[3]);
                    ctx.lineTo(t[0] - t[2], t[3]);
                    ctx.closePath();
                    ctx.fillStyle = g;
                    ctx.fill();
                    if (card.isBrutal) {
                        ctx.strokeStyle = card.brutalInk;
                        ctx.lineWidth = 0.85;
                        ctx.stroke();
                    }
                }
                let balls = [[13, 13, red], [19, 17, gold], [11.5, 21, blue], [20, 23.5, red], [16, 21.5, gold]];
                for (let i = 0; i < balls.length; i++) {
                    ctx.beginPath();
                    ctx.arc(balls[i][0], balls[i][1], 1.4, 0, Math.PI * 2);
                    ctx.fillStyle = lit ? balls[i][2] : dim;
                    ctx.fill();
                    if (card.isBrutal) {
                        ctx.strokeStyle = card.brutalInk;
                        ctx.lineWidth = 0.65;
                        ctx.stroke();
                    }
                }
                ctx.save();
                ctx.translate(16, 4.5);
                ctx.beginPath();
                for (let i = 0; i < 10; i++) {
                    let rr = i % 2 === 0 ? 3.6 : 1.5;
                    let a = -Math.PI / 2 + i * Math.PI / 5;
                    if (i === 0) ctx.moveTo(Math.cos(a) * rr, Math.sin(a) * rr);
                    else ctx.lineTo(Math.cos(a) * rr, Math.sin(a) * rr);
                }
                ctx.closePath();
                ctx.fillStyle = lit ? gold : dim;
                ctx.fill();
                if (card.isBrutal) {
                    ctx.strokeStyle = card.brutalInk;
                    ctx.lineWidth = 0.75;
                    ctx.stroke();
                }
                ctx.restore();
            }
        }
    }
}