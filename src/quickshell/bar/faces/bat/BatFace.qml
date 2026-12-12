import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("bat")

    property string batStyle: String(readSetting("batStyle", "bat.style", "classic"))
    readonly property bool isShinchanExplicit: batStyle === "shinchan"
        || batStyle === "brutal-shinchan"
        || batStyle === "shinchan-cheek"
        || batStyle === "shinchan-action"
        || batStyle === "shinchan-chocobi"
        || batStyle === "shinchan-pajama"
        || batStyle === "shinchan-auto"
    readonly property bool isBrutalStyle: batStyle === "brutal" || isShinchanExplicit
    readonly property bool isBrutalCartridge: batStyle === "brutal-cartridge"
    readonly property bool isBrutalVolt: batStyle === "brutal-volt"
    readonly property bool isAnyBrutal: isBrutalStyle || isBrutalCartridge || isBrutalVolt
    readonly property bool isPillStyle: batStyle === "pill"
    readonly property bool isOutlineStyle: batStyle === "outline"
    readonly property bool usesWaveAnim: !root.isDesktop && !root.isAnyBrutal && (batStyle === "classic" || batStyle === "minimal" || batStyle === "christmas")

    // Shin-chan 3D pose state (Right-click on battery to cycle styles live!)
    readonly property var shinchanPoses: ["cheek", "action", "chocobi", "pajama", "auto"]
    property string configuredShinchanPose: String(readSetting("batShinchanPose", "bat.shinchanPose", "cheek"))
    property int shinchanPoseIdx: {
        if (batStyle === "shinchan-cheek") return 0;
        if (batStyle === "shinchan-action") return 1;
        if (batStyle === "shinchan-chocobi") return 2;
        if (batStyle === "shinchan-pajama") return 3;
        if (batStyle === "shinchan-auto") return 4;
        const idx = shinchanPoses.indexOf(configuredShinchanPose);
        return idx >= 0 ? idx : 0;
    }

    readonly property string selectedShinchanMode: shinchanPoses[Math.max(0, Math.min(shinchanPoses.length - 1, shinchanPoseIdx))]
    readonly property string activeShinchanPose: {
        if (selectedShinchanMode !== "auto") return selectedShinchanMode;
        if (isCharging) return "action";
        if (batCap <= 20) return "pajama";
        if (batCap >= 85) return "chocobi";
        return "cheek";
    }

    function cycleShinchanPose() {
        shinchanPoseIdx = (shinchanPoseIdx + 1) % shinchanPoses.length;
        if (typeof Sounds !== "undefined" && typeof Sounds.playSfx === "function") {
            Sounds.playSfx("system/quick_click.wav");
        }
    }

    property bool showPercent: Boolean(readSetting("batShowPercent", "bat.showPercent", true))
    property bool showIcon: Boolean(readSetting("batShowIcon", "bat.showIcon", true))

    pillStyle: batStyle
    useImplicitPillLength: true
    previewPadding: false
    slideVertical: true
    revealDelay: 100
    textSpacingHorizontal: root.isDesktop ? 0 : s(root.isCompact ? 5 : 6)
    pillSourceComponent: {
        if (root.isBrutalStyle) return root.isVertical ? sideBrutalComponent : topBrutalComponent;
        if (root.isBrutalCartridge) return root.isVertical ? sideCartridgeComponent : topCartridgeComponent;
        if (root.isBrutalVolt) return root.isVertical ? sideVoltComponent : topVoltComponent;
        if (root.isPillStyle) return root.isVertical ? sidePillComponent : topPillComponent;
        if (root.isOutlineStyle) return root.isVertical ? sideOutlineComponent : topOutlineComponent;
        if (root.batStyle === "button") return buttonLayoutComponent;
        return root.isVertical ? sideLayoutComponent : topLayoutComponent;
    }

    readonly property bool effectiveShowPercent: root.isDesktop ? false : showPercent
    readonly property bool effectiveShowIcon: root.isDesktop ? true : showIcon

    property bool isDesktop: isPreview ? false : (UPower.displayDevice.ready ? !UPower.displayDevice.isLaptopBattery : SystemInfo.isDesktop)
    readonly property int batCap: isPreview ? 82 : (UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) : 0)
    readonly property real batRatio: isDesktop ? 0.0 : Math.max(0.0, Math.min(1.0, batCap / 100.0))
    readonly property string batPercent: batCap + "%"
    readonly property bool isCharging: isPreview ? false : (UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged))
    readonly property bool isActivelyCharging: isCharging && UPower.displayDevice.changeRate > 0.5

    readonly property string batStatus: isPreview ? "Discharging" : (UPower.displayDevice.ready ? (UPower.displayDevice.state === UPowerDeviceState.FullyCharged ? "Full" : (UPower.displayDevice.state === UPowerDeviceState.Charging ? "Charging" : "Unknown")) : "Unknown")
    readonly property string batIcon: isDesktop ? "󰐥" : (isCharging ? "󰂄" : (batCap > 20 ? "󰁹" : "󰂃"))

    property real wavePhase: 0.8

    Timer {
        id: waveSettleTimer
        interval: root.isCharging ? 30000 : 1800
        repeat: false
        onTriggered: {
            if (!root.isActivelyCharging) waveAnimation.stop();
        }
    }

    NumberAnimation {
        id: waveAnimation
        target: root
        property: "wavePhase"
        from: 0
        to: Math.PI * 2
        duration: root.isCharging ? 1200 : 2200
        loops: Animation.Infinite
        running: root.visible && root.usesWaveAnim && (typeof batPill !== "undefined" && batPill ? (batPill.fillRatio > 0.0 && batPill.fillRatio < 1.0) : false) && root.isActivelyCharging
    }

    onIsChargingChanged: {
        if (isCharging && visible && usesWaveAnim && typeof batPill !== "undefined" && batPill && batPill.fillRatio > 0.0 && batPill.fillRatio < 1.0) {
            waveAnimation.start();
            waveSettleTimer.restart();
        } else if (!isCharging) {
            waveSettleTimer.restart();
        }
    }

    onVisibleChanged: {
        if (!visible) {
            waveAnimation.stop();
            waveSettleTimer.stop();
        } else if (isActivelyCharging && usesWaveAnim && typeof batPill !== "undefined" && batPill && batPill.fillRatio > 0.0 && batPill.fillRatio < 1.0) {
            waveAnimation.start();
        }
    }

    property color batDynamicColor: {
        if (isDesktop) return ThemeBackend.red;
        if (isCharging) return isVertical ? ThemeBackend.green : ThemeBackend.stepSurface(ThemeBackend.green, 1.15);
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return root.moduleAccent;
    }

    property color calmBatFillColor: {
        if (isDesktop) return ThemeBackend.subtext0;
        if (isCharging) return ThemeBackend.green;
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return root.moduleAccent;
    }

    property color calmBatBorderColor: {
        if (isDesktop) return ThemeBackend.subtext0;
        if (isCharging) return ThemeBackend.green;
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return ThemeBackend.subtext0;
    }

    readonly property color brutalFillColor: {
        if (isDesktop) return "#ff6b6b";
        if (isCharging) return "#6ee7b7";
        if (batCap <= 15) return "#ff6b6b";
        if (batCap <= 25) return "#fee440";
        if (activeShinchanPose === "action") return "#7cc6fe";
        if (activeShinchanPose === "chocobi") return "#86efac";
        if (activeShinchanPose === "pajama") return "#a5f3fc";
        return ThemeBackend.luma(root.moduleAccent) < 0.45
            ? Qt.tint("#fff8f0", Qt.alpha(root.moduleAccent, 0.55))
            : root.moduleAccent;
    }

    readonly property color voltBadgeColor: {
        if (isDesktop || (!isCharging && batCap <= 15)) return "#ff6b6b";
        if (isCharging) return "#6ee7b7";
        if (batCap <= 25) return "#ff9f68";
        return "#fee440";
    }

    readonly property bool batLow: !isDesktop && !isCharging && batCap <= 15
    readonly property bool batWarn: !isDesktop && !isCharging && batCap > 15 && batCap <= 25
    readonly property color candyA: batLow ? Festive.red : (isCharging ? Festive.green : (batWarn ? Festive.gold : Festive.red))
    readonly property color candyB: batLow ? Qt.darker(Festive.red, 2.1) : Festive.cream
    readonly property color festiveInk: batLow ? Festive.cream : Qt.darker(candyA, 3.2)
    readonly property color festiveHalo: batLow ? Qt.alpha(Qt.darker(Festive.red, 2.6), 0.9) : Qt.alpha(Festive.cream, 0.85)
    readonly property color festiveBulb: batLow ? Festive.red : (isCharging ? Festive.green : (batWarn ? Festive.gold : Festive.red))

    readonly property var batPill: pillLoader.item ? pillLoader.item.pill : null
    readonly property bool lockLook: activeTarget ? activeTarget.lockLook === true : false
    readonly property int pillHeight: s(lockLook ? 36 : (root.isCompact ? 28 : 30))
    readonly property color lockBatColor: {
        if (isDesktop) return ThemeBackend.red;
        if (isCharging) return ThemeBackend.green;
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return ThemeBackend.text;
    }

    onTextClicked: root.togglePanel("system")

    Item {
        visible: root.effectiveShowIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.batIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.isVertical ? (root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 13 : 14)) : s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.batDynamicColor, 1.15) : root.batDynamicColor
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: !root.isDesktop && root.effectiveShowPercent
        text: root.batPercent
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12.6)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // 3D Cel-Shaded Pop-Out Anime Shin-chan Sticker with 4 Styles ("cheek", "action", "chocobi", "pajama")
    component ShinchanAnime3D: Canvas {
        id: shinCanvas
        property string pose: root.activeShinchanPose
        property bool hovered: false
        property bool pressed: false
        property bool charging: root.isCharging
        property bool lowBat: root.batLow
        property real stretch: hovered ? 1.0 : 0.0
        property real bobPhase: 0.0
        property real popBoost: 0.0

        Behavior on stretch { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

        onPoseChanged: {
            popAnim.restart();
            requestPaint();
        }

        SequentialAnimation {
            id: popAnim
            NumberAnimation { target: shinCanvas; property: "popBoost"; from: 0.0; to: 1.0; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: shinCanvas; property: "popBoost"; to: 0.0; duration: 240; easing.type: Easing.OutBack }
        }

        SequentialAnimation on bobPhase {
            running: root.visible && (shinCanvas.charging || shinCanvas.pose === "pajama")
            loops: Animation.Infinite
            NumberAnimation { from: 0.0; to: 1.0; duration: shinCanvas.pose === "pajama" ? 1150 : 520; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.0; to: 0.0; duration: shinCanvas.pose === "pajama" ? 1150 : 520; easing.type: Easing.InOutSine }
        }

        antialiasing: true
        scale: (pressed ? 0.94 : (hovered ? 1.08 : 1.0)) + popBoost * 0.14
        rotation: pressed ? -4 : (hovered ? -5 : 0)
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
        Behavior on rotation { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }

        onStretchChanged: requestPaint()
        onBobPhaseChanged: requestPaint()
        onChargingChanged: requestPaint()
        onLowBatChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        function drawDieCutSilhouette(ctx, p, st) {
            ctx.beginPath();
            if (p === "cheek") {
                ctx.moveTo(15, 44);
                ctx.bezierCurveTo(15, 13, 55, 5, 72, 26);
                ctx.quadraticCurveTo(88, 30, 102 + st, 37);
                ctx.quadraticCurveTo(96 + st, 49, 75, 59);
                ctx.lineTo(75, 78);
                ctx.quadraticCurveTo(64, 96, 48, 92);
                ctx.lineTo(35, 97);
                ctx.quadraticCurveTo(21, 95, 22, 82);
                ctx.lineTo(13, 72);
                ctx.quadraticCurveTo(5, 65, 13, 55);
                ctx.closePath();
            } else if (p === "action") {
                ctx.moveTo(18, 46);
                ctx.bezierCurveTo(18, 12, 48, 4, 62, 6);
                ctx.lineTo(70, 2);
                ctx.lineTo(76, 13);
                ctx.bezierCurveTo(94, 22, 95, 54, 78, 66);
                ctx.lineTo(94, 72);
                ctx.lineTo(80, 86);
                ctx.quadraticCurveTo(54, 96, 26, 86);
                ctx.quadraticCurveTo(14, 74, 18, 46);
                ctx.closePath();
            } else if (p === "chocobi") {
                ctx.moveTo(18, 44);
                ctx.bezierCurveTo(18, 13, 62, 7, 79, 28);
                ctx.quadraticCurveTo(92, 34, 106, 42);
                ctx.lineTo(106, 74);
                ctx.quadraticCurveTo(84, 92, 54, 92);
                ctx.quadraticCurveTo(22, 92, 18, 72);
                ctx.closePath();
            } else {
                // pajama
                ctx.moveTo(18, 46);
                ctx.bezierCurveTo(18, 14, 62, 8, 80, 30);
                ctx.quadraticCurveTo(100, 36, 98, 56);
                ctx.quadraticCurveTo(88, 86, 54, 92);
                ctx.quadraticCurveTo(22, 92, 18, 72);
                ctx.closePath();
            }
        }

        function drawCheekPose(ctx, st, ink, skinGrad) {
            const mouthDark = "#8a383a";
            const tonguePink = "#e07a88";
            const shirtRed = "#e04848";
            const shortsYellow = "#fce35c";
            const shoeTan = "#f3ce88";

            // Legs & Shoes
            ctx.fillStyle = skinGrad;
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.6;

            ctx.beginPath();
            ctx.moveTo(29, 82); ctx.lineTo(29, 91); ctx.lineTo(36, 91); ctx.lineTo(36, 82);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = shoeTan;
            ctx.beginPath();
            ctx.moveTo(27, 90);
            ctx.quadraticCurveTo(23, 96, 33, 97);
            ctx.quadraticCurveTo(39, 96, 37, 90);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.moveTo(57, 77); ctx.lineTo(65, 83); ctx.lineTo(59, 89); ctx.lineTo(52, 83);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = shoeTan;
            ctx.beginPath();
            ctx.moveTo(52, 85);
            ctx.quadraticCurveTo(47, 91, 56, 93);
            ctx.quadraticCurveTo(63, 92, 60, 86);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Yellow Shorts
            ctx.fillStyle = shortsYellow;
            ctx.beginPath();
            ctx.moveTo(22, 72); ctx.lineTo(66, 68); ctx.lineTo(70, 78);
            ctx.quadraticCurveTo(60, 84, 52, 81); ctx.lineTo(46, 80);
            ctx.quadraticCurveTo(36, 87, 21, 82);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Red Shirt with 3D shade
            const shirtGrad = ctx.createLinearGradient(22, 56, 66, 76);
            shirtGrad.addColorStop(0, "#f25c5c");
            shirtGrad.addColorStop(1, "#c43535");
            ctx.fillStyle = shirtGrad;
            ctx.beginPath();
            ctx.moveTo(21, 61); ctx.lineTo(62, 56); ctx.lineTo(67, 71);
            ctx.quadraticCurveTo(44, 78, 21, 74);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Left Ear
            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.moveTo(19, 41);
            ctx.bezierCurveTo(9, 41, 8, 56, 17, 59);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // 3D Cel-Shaded Potato Head + Stretched Cheek
            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.moveTo(17, 42);
            ctx.bezierCurveTo(17, 13, 55, 5, 70, 26);
            ctx.quadraticCurveTo(84, 30, 96 + st, 35);
            ctx.quadraticCurveTo(85, 50, 60, 60);
            ctx.quadraticCurveTo(35, 68, 16, 61);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // 3D Forehead Specular Rim Light
            ctx.fillStyle = "rgba(255, 255, 255, 0.45)";
            ctx.beginPath();
            ctx.ellipse(52, 18, 11, 4.5, 0.25, 0, Math.PI * 2);
            ctx.fill();

            // Hair Cap + 3D sheen
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.moveTo(17, 42);
            ctx.bezierCurveTo(16, 15, 43, 6, 56, 11);
            ctx.quadraticCurveTo(38, 17, 27, 30);
            ctx.quadraticCurveTo(22, 36, 17, 42);
            ctx.closePath(); ctx.fill();

            ctx.strokeStyle = "rgba(255,255,255,0.28)";
            ctx.lineWidth = 2.0;
            ctx.beginPath();
            ctx.arc(36, 22, 11, Math.PI * 1.15, Math.PI * 1.55);
            ctx.stroke();

            // Thick Eyebrows
            ctx.strokeStyle = ink;
            ctx.lineWidth = 6.2;
            ctx.beginPath();
            ctx.moveTo(27, 28); ctx.lineTo(35, 19); ctx.lineTo(44, 26);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(50, 22); ctx.lineTo(55, 13); ctx.lineTo(64, 19);
            ctx.stroke();

            // Wavy Eyes + Pupils
            ctx.lineWidth = 2.9;
            ctx.beginPath();
            ctx.moveTo(26, 38.5);
            ctx.quadraticCurveTo(30, 35.5, 34, 37.5);
            ctx.quadraticCurveTo(38.5, 38.5, 43, 33.5);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(49, 32);
            ctx.quadraticCurveTo(54, 33, 58, 29.5);
            ctx.quadraticCurveTo(62, 27, 66, 26.5);
            ctx.stroke();

            ctx.fillStyle = ink;
            ctx.beginPath(); ctx.arc(38, 38.5, 2.3, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(56, 33, 2.3, 0, Math.PI * 2); ctx.fill();

            // Nostrils
            ctx.lineWidth = 2.2;
            ctx.beginPath(); ctx.arc(43, 45.5, 2.4, Math.PI * 0.7, Math.PI * 1.45); ctx.stroke();
            ctx.beginPath(); ctx.arc(46.5, 45.5, 1.4, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(56.5, 42.5, 1.4, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(59, 41.5, 2.4, -Math.PI * 0.45, Math.PI * 0.35); ctx.stroke();

            // Stretched Mouth
            ctx.fillStyle = mouthDark;
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.2;
            ctx.beginPath();
            ctx.moveTo(13, 63); ctx.lineTo(95 + st, 36.5);
            ctx.lineTo(95 + st, 41); ctx.lineTo(14, 67.5);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // 3D Glossy Pink Tongue
            const tongueWag = stretch * 2.4;
            const tGrad = ctx.createLinearGradient(50, 48, 74, 72);
            tGrad.addColorStop(0, "#f299a7");
            tGrad.addColorStop(1, "#c75d6d");
            ctx.fillStyle = tGrad;
            ctx.lineWidth = 3.4;
            ctx.beginPath();
            ctx.moveTo(49, 53);
            ctx.bezierCurveTo(51, 67, 63 + tongueWag, 75, 72 + tongueWag, 67);
            ctx.bezierCurveTo(79 + tongueWag, 60, 72, 48, 66, 46);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Gloss dot on tongue
            ctx.fillStyle = "rgba(255, 255, 255, 0.55)";
            ctx.beginPath();
            ctx.ellipse(66 + tongueWag * 0.5, 57, 3.2, 5.0, -0.35, 0, Math.PI * 2);
            ctx.fill();

            ctx.strokeStyle = ink;
            ctx.lineWidth = 2.5;
            ctx.beginPath();
            ctx.moveTo(57.5, 49.5); ctx.lineTo(62.5 + tongueWag * 0.4, 58.5);
            ctx.stroke();

            // Hands
            ctx.fillStyle = skinGrad;
            ctx.lineWidth = 3.3;
            ctx.beginPath(); ctx.arc(11.5, 66, 5.8, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
            ctx.beginPath(); ctx.arc(99 + st, 38.5, 6.2, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        }

        function drawActionPose(ctx, st, ink, skinGrad) {
            // Flowing Red Hero Scarf
            const scarfWave = st * 0.9;
            ctx.fillStyle = "#ef4444";
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.4;
            ctx.beginPath();
            ctx.moveTo(64, 66);
            ctx.quadraticCurveTo(84, 62 - scarfWave, 96 + scarfWave * 0.4, 72);
            ctx.quadraticCurveTo(82, 82, 66, 78);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Action Kamen Blue/White Suit Body
            const suitGrad = ctx.createLinearGradient(26, 62, 74, 92);
            suitGrad.addColorStop(0, "#60a5fa");
            suitGrad.addColorStop(1, "#2563eb");
            ctx.fillStyle = suitGrad;
            ctx.beginPath();
            ctx.moveTo(28, 66); ctx.lineTo(74, 66); ctx.lineTo(79, 89);
            ctx.quadraticCurveTo(52, 95, 24, 89);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Yellow Hero Belt
            ctx.fillStyle = "#fee440";
            ctx.fillRect(28, 79, 46, 7);
            ctx.strokeRect(28, 79, 46, 7);

            // Red Collar Scarf wrap
            ctx.fillStyle = "#ef4444";
            ctx.beginPath();
            ctx.ellipse(51, 68, 22, 6.5, 0, 0, Math.PI * 2);
            ctx.fill(); ctx.stroke();

            // Shin-chan Lower Face (Cheeks & Big Grin)
            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.moveTo(22, 42);
            ctx.bezierCurveTo(22, 72, 84, 72, 84, 42);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Chubby Hero Cheek Bulge
            ctx.fillStyle = "rgba(255, 130, 145, 0.35)";
            ctx.beginPath(); ctx.ellipse(34, 54, 6.5, 4.0, 0, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.ellipse(72, 54, 6.5, 4.0, 0, 0, Math.PI * 2); ctx.fill();

            // Confident Hero Laughing Mouth ("Bahaha!")
            ctx.fillStyle = "#991b1b";
            ctx.beginPath();
            ctx.moveTo(42, 54);
            ctx.quadraticCurveTo(54, 52, 66, 54);
            ctx.quadraticCurveTo(63, 66, 54, 66);
            ctx.quadraticCurveTo(45, 66, 42, 54);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Action Kamen 3D Helmet Dome
            const helmGrad = ctx.createRadialGradient(42, 18, 4, 53, 30, 38);
            helmGrad.addColorStop(0, "#ffffff");
            helmGrad.addColorStop(0.55, "#e0f2fe");
            helmGrad.addColorStop(1, "#60a5fa");
            ctx.fillStyle = helmGrad;
            ctx.beginPath();
            ctx.moveTo(20, 44);
            ctx.bezierCurveTo(18, 8, 86, 8, 86, 44);
            ctx.quadraticCurveTo(53, 49, 20, 44);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Yellow Lightning Fin Crest on Top
            ctx.fillStyle = "#fee440";
            ctx.beginPath();
            ctx.moveTo(52, 4); ctx.lineTo(61, 18); ctx.lineTo(48, 22); ctx.lineTo(44, 14);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Red-rimmed Glossy 3D Visor Goggles
            ctx.fillStyle = "#ef4444";
            ctx.beginPath();
            ctx.roundRect ? ctx.roundRect(24, 27, 58, 19, 9) : ctx.rect(24, 27, 58, 19);
            ctx.fill(); ctx.stroke();

            const visorGrad = ctx.createLinearGradient(28, 30, 78, 44);
            visorGrad.addColorStop(0, "#38bdf8");
            visorGrad.addColorStop(0.5, "#1e3a8a");
            visorGrad.addColorStop(1, "#0f172a");
            ctx.fillStyle = visorGrad;
            ctx.beginPath();
            ctx.roundRect ? ctx.roundRect(28, 30, 50, 13, 6) : ctx.rect(28, 30, 50, 13);
            ctx.fill(); ctx.stroke();

            // Glossy 3D Visor Reflection Slash
            ctx.fillStyle = "rgba(255, 255, 255, 0.72)";
            ctx.beginPath();
            ctx.moveTo(35, 32); ctx.lineTo(46, 32); ctx.lineTo(40, 41); ctx.lineTo(32, 41);
            ctx.closePath(); ctx.fill();
            ctx.beginPath();
            ctx.moveTo(52, 32); ctx.lineTo(57, 32); ctx.lineTo(52, 41); ctx.lineTo(48, 41);
            ctx.closePath(); ctx.fill();
        }

        function drawChocobiPose(ctx, st, ink, skinGrad) {
            // Red Shirt Body
            const shirtGrad = ctx.createLinearGradient(22, 62, 72, 92);
            shirtGrad.addColorStop(0, "#f25c5c");
            shirtGrad.addColorStop(1, "#c43535");
            ctx.fillStyle = shirtGrad;
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.5;
            ctx.beginPath();
            ctx.moveTo(26, 65); ctx.lineTo(74, 65); ctx.lineTo(78, 90);
            ctx.quadraticCurveTo(50, 96, 22, 90);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Left Ear
            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.arc(21, 44, 7.5, 0, Math.PI * 2);
            ctx.fill(); ctx.stroke();

            // Potato Head with Plump Happy Cheek
            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.moveTo(21, 42);
            ctx.bezierCurveTo(21, 11, 66, 7, 79, 30);
            ctx.bezierCurveTo(91, 38, 88, 66, 64, 68);
            ctx.bezierCurveTo(38, 72, 20, 62, 21, 42);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Hair Cap
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.moveTo(21, 41);
            ctx.bezierCurveTo(20, 14, 52, 8, 65, 16);
            ctx.quadraticCurveTo(44, 19, 31, 32);
            ctx.closePath(); ctx.fill();

            // Thick Happy Eyebrows
            ctx.strokeStyle = ink;
            ctx.lineWidth = 5.6;
            ctx.beginPath(); ctx.moveTo(31, 26); ctx.lineTo(40, 21); ctx.lineTo(48, 26); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(56, 25); ctx.lineTo(64, 20); ctx.lineTo(72, 25); ctx.stroke();

            // Big Sparkly Anime Eyes
            ctx.fillStyle = ink;
            ctx.beginPath(); ctx.arc(41, 37, 5.5, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(64, 36, 5.5, 0, Math.PI * 2); ctx.fill();

            ctx.fillStyle = "#ffffff";
            ctx.beginPath(); ctx.arc(39.5, 35, 2.3, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(43, 39, 1.1, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(62.5, 34, 2.3, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(66, 38, 1.1, 0, Math.PI * 2); ctx.fill();

            // Rosy 3D Blush
            ctx.fillStyle = "rgba(255, 107, 130, 0.45)";
            ctx.beginPath(); ctx.ellipse(32, 46, 6.2, 3.8, 0, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.ellipse(73, 45, 6.2, 3.8, 0, 0, Math.PI * 2); ctx.fill();

            // Big Joyful Open Mouth
            ctx.fillStyle = "#e05a68";
            ctx.lineWidth = 3.0;
            ctx.beginPath();
            ctx.ellipse(53, 53, 9.5, 8.0 + st * 0.2, 0, 0, Math.PI * 2);
            ctx.fill(); ctx.stroke();

            // Green 3D Chocobi Hexagon Box Held Up on Right
            const bx = 91;
            const by = 58 - st * 0.8;
            ctx.fillStyle = "#4ade80";
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.0;
            ctx.beginPath();
            ctx.moveTo(bx - 12, by - 14);
            ctx.lineTo(bx + 12, by - 14);
            ctx.lineTo(bx + 15, by + 13);
            ctx.lineTo(bx - 15, by + 13);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Pink Chocobi Star Emblem
            ctx.fillStyle = "#f472b6";
            ctx.beginPath();
            ctx.arc(bx, by, 5.8, 0, Math.PI * 2);
            ctx.fill(); ctx.stroke();

            // Hand holding Chocobi
            ctx.fillStyle = skinGrad;
            ctx.beginPath(); ctx.arc(bx - 12, by + 10, 5.5, 0, Math.PI * 2); ctx.fill(); ctx.stroke();
        }

        function drawPajamaPose(ctx, st, ink, skinGrad) {
            // Iconic Mint Green Pajama Top with Geometric Shapes
            const pjGrad = ctx.createLinearGradient(22, 64, 76, 94);
            pjGrad.addColorStop(0, "#a7f3d0");
            pjGrad.addColorStop(1, "#5eead4");
            ctx.fillStyle = pjGrad;
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.5;
            ctx.beginPath();
            ctx.moveTo(24, 65); ctx.lineTo(74, 65); ctx.lineTo(78, 91);
            ctx.quadraticCurveTo(50, 96, 20, 91);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Pajama Pattern (Yellow triangle, Pink circle, Blue square)
            ctx.fillStyle = "#fee440";
            ctx.beginPath(); ctx.moveTo(35, 74); ctx.lineTo(41, 83); ctx.lineTo(29, 83); ctx.closePath(); ctx.fill();
            ctx.fillStyle = "#fb7185";
            ctx.beginPath(); ctx.arc(54, 78, 4.2, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = "#60a5fa";
            ctx.fillRect(64, 74, 7, 7);

            // Ear
            ctx.fillStyle = skinGrad;
            ctx.beginPath(); ctx.arc(21, 45, 7.2, 0, Math.PI * 2); ctx.fill(); ctx.stroke();

            // Head
            ctx.fillStyle = skinGrad;
            ctx.beginPath();
            ctx.moveTo(21, 43);
            ctx.bezierCurveTo(21, 13, 66, 8, 79, 31);
            ctx.bezierCurveTo(91, 40, 88, 67, 63, 69);
            ctx.bezierCurveTo(38, 72, 20, 63, 21, 43);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Hair
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.moveTo(21, 41);
            ctx.bezierCurveTo(20, 14, 52, 8, 65, 16);
            ctx.quadraticCurveTo(44, 19, 31, 32);
            ctx.closePath(); ctx.fill();

            // Sleepy Droopy Eyebrows
            ctx.strokeStyle = ink;
            ctx.lineWidth = 5.4;
            ctx.beginPath(); ctx.moveTo(30, 30); ctx.lineTo(46, 26); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(56, 26); ctx.lineTo(72, 30); ctx.stroke();

            // Closed Sleepy Curved Eyes ("u u")
            ctx.lineWidth = 3.1;
            ctx.beginPath(); ctx.arc(39, 39, 6.2, 0.15 * Math.PI, 0.85 * Math.PI); ctx.stroke();
            ctx.beginPath(); ctx.arc(64, 39, 6.2, 0.15 * Math.PI, 0.85 * Math.PI); ctx.stroke();

            // Tiny Sleepy "o" Mouth
            ctx.fillStyle = "#e07a88";
            ctx.beginPath(); ctx.arc(52, 56, 4.2, 0, Math.PI * 2); ctx.fill(); ctx.stroke();

            // Animated 3D Glossy Sleep Bubble expanding from nose!
            const bubR = 8.0 + bobPhase * 4.2 + st * 0.4;
            const bubX = 76 + bubR * 0.45;
            const bubY = 47 + bubR * 0.15;
            const bubGrad = ctx.createRadialGradient(bubX - bubR * 0.35, bubY - bubR * 0.35, 1.5, bubX, bubY, bubR);
            bubGrad.addColorStop(0, "rgba(255, 255, 255, 0.95)");
            bubGrad.addColorStop(0.55, "rgba(165, 243, 252, 0.72)");
            bubGrad.addColorStop(1, "rgba(56, 189, 248, 0.85)");
            ctx.fillStyle = bubGrad;
            ctx.strokeStyle = "#0369a1";
            ctx.lineWidth = 2.2;
            ctx.beginPath();
            ctx.arc(bubX, bubY, bubR, 0, Math.PI * 2);
            ctx.fill(); ctx.stroke();

            // Bubble specular highlight
            ctx.fillStyle = "#ffffff";
            ctx.beginPath();
            ctx.arc(bubX - bubR * 0.32, bubY - bubR * 0.32, Math.max(1.8, bubR * 0.24), 0, Math.PI * 2);
            ctx.fill();
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            const sx = width / 120.0;
            const sy = height / 110.0;
            const sc = Math.min(sx, sy);
            const ox = (width - 120.0 * sc) * 0.5;
            const oy = (height - 110.0 * sc) * 0.5;

            const st = stretch * 7.5;
            const bobY = charging ? (-bobPhase * 3.0) : (pose === "pajama" ? Math.sin(bobPhase * Math.PI) * 1.2 : 0.0);
            const ink = "#2b1b16";

            ctx.save();
            ctx.translate(ox, oy + bobY * sc);
            ctx.scale(sc, sc);
            ctx.lineJoin = "round";
            ctx.lineCap = "round";

            // PASS 1: 3D Floating Drop Shadow cast onto battery
            ctx.save();
            ctx.translate(4.5, 5.5);
            drawDieCutSilhouette(ctx, pose, st);
            ctx.fillStyle = "rgba(20, 20, 23, 0.78)";
            ctx.fill();
            ctx.lineWidth = 10;
            ctx.strokeStyle = "rgba(20, 20, 23, 0.78)";
            ctx.stroke();
            ctx.restore();

            // PASS 2: Thick White 3D Die-Cut Vinyl Sticker Outline
            drawDieCutSilhouette(ctx, pose, st);
            ctx.fillStyle = "#fffdf7";
            ctx.fill();
            ctx.lineWidth = 11;
            ctx.strokeStyle = "#fffdf7";
            ctx.stroke();

            // Subtle crisp outer rim on sticker
            ctx.lineWidth = 2.4;
            ctx.strokeStyle = "#141417";
            ctx.stroke();

            // PASS 3: 3D Cel-Shaded Skin Gradient & Selected Shin-chan Pose
            const skinGrad = ctx.createRadialGradient(44, 24, 6, 52, 44, 48);
            skinGrad.addColorStop(0, "#ffeadb");
            skinGrad.addColorStop(0.65, "#fbd5bc");
            skinGrad.addColorStop(1, "#e5b092");

            if (pose === "action") {
                drawActionPose(ctx, st, ink, skinGrad);
            } else if (pose === "chocobi") {
                drawChocobiPose(ctx, st, ink, skinGrad);
            } else if (pose === "pajama") {
                drawPajamaPose(ctx, st, ink, skinGrad);
            } else {
                drawCheekPose(ctx, st, ink, skinGrad);
            }

            // PASS 4: Floating 3D Status Accent (Charging Bolt / Low-Bat Sweat)
            if (charging) {
                ctx.fillStyle = "#fee440";
                ctx.strokeStyle = ink;
                ctx.lineWidth = 2.4;
                ctx.beginPath();
                ctx.moveTo(95, 5); ctx.lineTo(86, 17); ctx.lineTo(92, 17);
                ctx.lineTo(88, 28); ctx.lineTo(100, 14); ctx.lineTo(94, 14);
                ctx.closePath();
                ctx.fill(); ctx.stroke();
            } else if (lowBat) {
                ctx.fillStyle = "#38bdf8";
                ctx.strokeStyle = ink;
                ctx.lineWidth = 2.2;
                ctx.beginPath();
                ctx.moveTo(85, 11);
                ctx.quadraticCurveTo(92, 20, 85, 25);
                ctx.quadraticCurveTo(78, 20, 85, 11);
                ctx.closePath();
                ctx.fill(); ctx.stroke();
            }

            ctx.restore();
        }
    }

    // Reusable crisp rounded-corner fill gauge for Neo-Brutal battery (with 3D glossy cel-shading option)
    component BrutalBatGauge: Canvas {
        id: gaugeCanvas
        property real fillRatio: root.batRatio
        property bool verticalFill: false
        property bool cel3d: false
        property real cornerRadius: 6
        property real borderWidth: 2
        property color baseColor: "#fff8f0"
        property color fillColor: "#4ecdc4"
        property color inkColor: "#141417"

        Behavior on fillRatio { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        function cssColor(c) {
            return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + c.a.toFixed(3) + ")";
        }

        function roundedRectPath(ctx, x, y, w, h, r) {
            const rr = Math.min(r, w / 2, h / 2);
            ctx.beginPath();
            ctx.moveTo(x + rr, y);
            ctx.lineTo(x + w - rr, y);
            ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
            ctx.lineTo(x + w, y + h - rr);
            ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
            ctx.lineTo(x + rr, y + h);
            ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
            ctx.lineTo(x, y + rr);
            ctx.quadraticCurveTo(x, y, x + rr, y);
            ctx.closePath();
        }

        onFillRatioChanged: requestPaint()
        onBaseColorChanged: requestPaint()
        onFillColorChanged: requestPaint()
        onInkColorChanged: requestPaint()
        onCel3dChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            const inset = borderWidth * 0.5;
            const w = Math.max(0, width - borderWidth);
            const h = Math.max(0, height - borderWidth);
            const r = Math.max(1, cornerRadius - inset);

            ctx.save();
            roundedRectPath(ctx, inset, inset, w, h, r);
            ctx.clip();

            ctx.fillStyle = cssColor(baseColor);
            ctx.fillRect(inset, inset, w, h);

            if (fillRatio > 0.005) {
                ctx.fillStyle = cssColor(fillColor);
                if (verticalFill) {
                    const fh = h * fillRatio;
                    const fy = inset + (h - fh);
                    ctx.fillRect(inset, fy, w, fh);

                    if (cel3d) {
                        // Left glossy highlight & right 3D depth shade
                        ctx.fillStyle = "rgba(255, 255, 255, 0.34)";
                        ctx.fillRect(inset + 2, fy + 2, Math.max(2, w * 0.22), Math.max(0, fh - 4));
                        ctx.fillStyle = "rgba(20, 20, 23, 0.14)";
                        ctx.fillRect(inset + w - Math.max(2, w * 0.18), fy, Math.max(2, w * 0.18), fh);
                    }

                    if (fillRatio < 0.985 && fh > 2) {
                        ctx.strokeStyle = cssColor(inkColor);
                        ctx.lineWidth = 1.4;
                        ctx.beginPath();
                        ctx.moveTo(inset, fy);
                        ctx.lineTo(inset + w, fy);
                        ctx.stroke();
                    }
                } else {
                    const fw = w * fillRatio;
                    ctx.fillRect(inset, inset, fw, h);

                    if (cel3d) {
                        // Top glossy 3D anime shine bar & bottom depth bevel
                        ctx.fillStyle = "rgba(255, 255, 255, 0.38)";
                        ctx.fillRect(inset + 2, inset + 2, Math.max(0, fw - 4), Math.max(2, h * 0.24));
                        ctx.fillStyle = "rgba(20, 20, 23, 0.14)";
                        ctx.fillRect(inset, inset + h - Math.max(2.5, h * 0.18), fw, Math.max(2.5, h * 0.18));
                    }

                    if (fillRatio < 0.985 && fw > 2) {
                        ctx.strokeStyle = cssColor(inkColor);
                        ctx.lineWidth = 1.4;
                        ctx.beginPath();
                        ctx.moveTo(inset + fw, inset);
                        ctx.lineTo(inset + fw, inset + h);
                        ctx.stroke();
                    }
                }
            }

            ctx.restore();
        }
    }

    // 1. 3D Pop-Out Anime Shin-chan Battery (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalBatWrap
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview
            clip: false

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real topPopSpace: root.isDesktop ? 0 : s(root.isCompact ? 3 : 4)
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.lockLook ? 8 : (root.isCompact ? 5.5 : 6.5))
            readonly property real hPad: s(root.isCompact ? 5 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace
            readonly property real capW: root.isDesktop ? 0 : s(root.isCompact ? 3.5 : 4.5)
            readonly property real capH: Math.round(plateH * 0.44)

            readonly property color inkColor: "#141417"
            readonly property color baseCream: brutalBatMouse.containsMouse ? "#ffffff" : "#fff8f0"
            readonly property color fillCol: brutalBatMouse.containsMouse ? Qt.lighter(root.brutalFillColor, 1.05) : root.brutalFillColor
            readonly property string shownIcon: (!root.isDesktop && root.isCharging) ? "󱐋" : root.batIcon

            readonly property real plateH: Math.max(s(19), root.pillHeight - extraSpace - topPopSpace)
            readonly property real shinSize: Math.max(s(24), root.pillHeight + s(2))
            readonly property real shinW: Math.round(shinSize * 1.08)
            readonly property real shinReserveW: (root.effectiveShowIcon && !root.isDesktop) ? Math.round(shinW * 0.82) : 0

            TextMetrics {
                id: brutalBatIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.isDesktop ? s(root.isCompact ? 14 : 15) : s(root.isCompact ? 10.5 : 11.5)
                text: root.isDesktop ? brutalBatWrap.shownIcon : ((!root.isDesktop && root.isCharging) ? "󱐋" : "")
            }

            TextMetrics {
                id: brutalBatPctMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: (!root.isDesktop && root.effectiveShowPercent) ? "100%" : ""
            }

            readonly property real desktopIconW: (root.effectiveShowIcon && root.isDesktop) ? Math.ceil(brutalBatIconMetrics.advanceWidth) : 0
            readonly property real chargeBoltW: (!root.isDesktop && root.isCharging) ? Math.ceil(brutalBatIconMetrics.advanceWidth) + s(2) : 0
            readonly property real textW: (!root.isDesktop && root.effectiveShowPercent) ? Math.ceil(brutalBatPctMetrics.advanceWidth) : 0
            readonly property real contentGap: (shinReserveW > 0 && !root.isDesktop && root.effectiveShowPercent) ? s(4) : 0
            readonly property real minPlateW: root.isDesktop ? s(root.isCompact ? 24 : 26) : s(root.isCompact ? 56 : 64)
            readonly property real plateW: Math.max(minPlateW, hPad * 2 + shinReserveW + desktopIconW + contentGap + chargeBoltW + textW)

            implicitHeight: root.pillHeight
            height: root.pillHeight
            implicitWidth: plateW + capW + extraSpace + s(2)
            width: implicitWidth
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            readonly property real plateShift: brutalBatMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalBatMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !brutalBatWrap.initAnimTrigger
                interval: 150
                onTriggered: brutalBatWrap.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalBatWrap.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // 3D Hard Offset Shadow beneath Battery Plate
            Rectangle {
                x: brutalBatWrap.liftSpace + brutalBatWrap.shadowOffset + s(2)
                y: brutalBatWrap.topPopSpace + brutalBatWrap.liftSpace + brutalBatWrap.shadowOffset
                width: brutalBatWrap.plateW
                height: brutalBatWrap.plateH
                radius: brutalBatWrap.cornerRadius
                color: brutalBatWrap.inkColor
            }

            // 3D Battery Positive Terminal Cap
            Rectangle {
                visible: !root.isDesktop
                x: brutalBatWrap.plateShift + s(2) + brutalBatWrap.plateW - 1
                y: brutalBatWrap.topPopSpace + brutalBatWrap.plateShift + Math.round((brutalBatWrap.plateH - brutalBatWrap.capH) / 2)
                width: brutalBatWrap.capW + 1
                height: brutalBatWrap.capH
                radius: s(1.8)
                color: brutalBatWrap.inkColor

                Behavior on x { NumberAnimation { duration: brutalBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
            }

            // Battery 3D Body Plate
            Item {
                id: batPlateBody
                x: brutalBatWrap.plateShift + s(2)
                y: brutalBatWrap.topPopSpace + brutalBatWrap.plateShift
                width: brutalBatWrap.plateW
                height: brutalBatWrap.plateH
                clip: false

                Behavior on x { NumberAnimation { duration: brutalBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                BrutalBatGauge {
                    anchors.fill: parent
                    fillRatio: root.isDesktop ? 1.0 : root.batRatio
                    verticalFill: false
                    cel3d: true
                    cornerRadius: brutalBatWrap.cornerRadius
                    borderWidth: brutalBatWrap.borderSize
                    baseColor: brutalBatWrap.baseCream
                    fillColor: brutalBatWrap.fillCol
                    inkColor: brutalBatWrap.inkColor
                }

                // Battery Border Frame
                Rectangle {
                    anchors.fill: parent
                    radius: brutalBatWrap.cornerRadius
                    color: "transparent"
                    border.width: brutalBatWrap.borderSize
                    border.color: brutalBatWrap.inkColor
                }

                // Desktop Power Icon (when Desktop mode)
                Text {
                    visible: root.effectiveShowIcon && root.isDesktop
                    anchors.centerIn: parent
                    text: brutalBatWrap.shownIcon
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(root.isCompact ? 14 : 15)
                    color: brutalBatWrap.inkColor
                }

                // Percentage + Charging Bolt (positioned cleanly on the right of 3D Shin-chan)
                Row {
                    visible: !root.isDesktop && root.effectiveShowPercent
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    anchors.rightMargin: brutalBatWrap.hPad
                    spacing: s(2)

                    Text {
                        visible: root.isCharging
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󱐋"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 10 : 11)
                        color: brutalBatWrap.inkColor
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.batPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        font.features: { "tnum": 1 }
                        color: brutalBatWrap.inkColor
                    }
                }

                // 3D Pop-Out Shin-chan Sticker Perched ABOVE & OVER the Left Edge of the Battery!
                ShinchanAnime3D {
                    visible: root.effectiveShowIcon && !root.isDesktop
                    z: 6
                    x: -s(2)
                    y: -brutalBatWrap.topPopSpace - s(2)
                    width: brutalBatWrap.shinW
                    height: brutalBatWrap.shinSize
                    pose: root.activeShinchanPose
                    hovered: brutalBatMouse.containsMouse
                    pressed: brutalBatMouse.pressed
                    charging: root.isCharging
                    lowBat: root.batLow
                }
            }

            MouseArea {
                id: brutalBatMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        root.cycleShinchanPose();
                    } else {
                        root.togglePanel("system");
                    }
                }
            }
        }
    }

    // 1b. 3D Pop-Out Anime Shin-chan Battery (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalBatSide
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview
            clip: false

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 5.5 : 6.5)
            readonly property real extraSpace: shadowOffset + liftSpace
            readonly property real capH: root.isDesktop ? 0 : s(root.isCompact ? 3 : 3.5)
            readonly property real capW: Math.round(plateW * 0.44)

            readonly property color inkColor: "#141417"
            readonly property color baseCream: brutalSideBatMouse.containsMouse ? "#ffffff" : "#fff8f0"
            readonly property color fillCol: brutalSideBatMouse.containsMouse ? Qt.lighter(root.brutalFillColor, 1.05) : root.brutalFillColor
            readonly property string shownIcon: (!root.isDesktop && root.isCharging) ? "󱐋" : root.batIcon

            readonly property real plateW: s(root.isCompact ? (root.isDesktop ? 24 : 26) : (root.isDesktop ? 26 : 30))
            readonly property real plateH: root.isDesktop ? plateW : s(root.isCompact ? 38 : 44)

            implicitWidth: plateW + extraSpace
            implicitHeight: plateH + capH + extraSpace + s(4)
            width: implicitWidth
            height: implicitHeight

            readonly property real plateShift: brutalSideBatMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalSideBatMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !brutalBatSide.initAnimTrigger
                interval: 150
                onTriggered: brutalBatSide.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                x: brutalBatSide.initAnimTrigger ? 0 : s(15)
                Behavior on x { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            Rectangle {
                x: brutalBatSide.liftSpace + brutalBatSide.shadowOffset
                y: s(4) + brutalBatSide.capH + brutalBatSide.liftSpace + brutalBatSide.shadowOffset
                width: brutalBatSide.plateW
                height: brutalBatSide.plateH
                radius: brutalBatSide.cornerRadius
                color: brutalBatSide.inkColor
            }

            Rectangle {
                visible: !root.isDesktop
                x: brutalBatSide.plateShift + Math.round((brutalBatSide.plateW - brutalBatSide.capW) / 2)
                y: s(4) + brutalBatSide.plateShift
                width: brutalBatSide.capW
                height: brutalBatSide.capH + 1
                radius: s(1.5)
                color: brutalBatSide.inkColor

                Behavior on x { NumberAnimation { duration: brutalSideBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
            }

            Item {
                x: brutalBatSide.plateShift
                y: s(4) + brutalBatSide.capH + brutalBatSide.plateShift
                width: brutalBatSide.plateW
                height: brutalBatSide.plateH
                clip: false

                Behavior on x { NumberAnimation { duration: brutalSideBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideBatMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                BrutalBatGauge {
                    anchors.fill: parent
                    fillRatio: root.isDesktop ? 1.0 : root.batRatio
                    verticalFill: true
                    cel3d: true
                    cornerRadius: brutalBatSide.cornerRadius
                    borderWidth: brutalBatSide.borderSize
                    baseColor: brutalBatSide.baseCream
                    fillColor: brutalBatSide.fillCol
                    inkColor: brutalBatSide.inkColor
                }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalBatSide.cornerRadius
                    color: "transparent"
                    border.width: brutalBatSide.borderSize
                    border.color: brutalBatSide.inkColor
                }

                // 3D Pop-Out Shin-chan Perched on Top of Vertical Battery
                ShinchanAnime3D {
                    visible: root.effectiveShowIcon && !root.isDesktop
                    z: 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -s(6)
                    width: brutalBatSide.plateW + s(2)
                    height: Math.round(width * 0.94)
                    pose: root.activeShinchanPose
                    hovered: brutalSideBatMouse.containsMouse
                    pressed: brutalSideBatMouse.pressed
                    charging: root.isCharging
                    lowBat: root.batLow
                }

                Text {
                    visible: !root.isDesktop && root.effectiveShowPercent
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: s(3)
                    text: root.batCap.toString()
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 8.5 : 9.5)
                    font.weight: Font.Black
                    color: brutalBatSide.inkColor
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.isDesktop && root.effectiveShowIcon
                    text: brutalBatSide.shownIcon
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(root.isCompact ? 13 : 14)
                    color: brutalBatSide.inkColor
                }
            }

            MouseArea {
                id: brutalSideBatMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        root.cycleShinchanPose();
                    } else {
                        root.togglePanel("system");
                    }
                }
            }
        }
    }

    // 2. Neo-Brutalism 4-cell cartridge style (Top / Horizontal Bar)
    Component {
        id: topCartridgeComponent

        Item {
            id: cartWrap
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 5 : 6)
            readonly property real extraSpace: shadowOffset + liftSpace
            readonly property real hPad: s(root.isCompact ? 6 : 7)

            readonly property color inkColor: "#141417"
            readonly property color baseCream: cartMouse.containsMouse ? "#ffffff" : "#fff8f0"
            readonly property color cellFill: cartMouse.containsMouse ? Qt.lighter(root.brutalFillColor, 1.06) : root.brutalFillColor
            readonly property color emptyCellFill: "#e9dfd3"

            readonly property int cellCount: 4
            readonly property real cellW: s(root.isCompact ? 5.5 : 6.5)
            readonly property real cellH: s(root.isCompact ? 11 : 13)
            readonly property real cellGap: s(2)
            readonly property real cellsTotalW: root.isDesktop ? 0 : (cellCount * cellW + (cellCount - 1) * cellGap + s(5))

            TextMetrics {
                id: cartPctMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10 : 11)
                font.weight: Font.Black
                text: (!root.isDesktop && root.effectiveShowPercent) ? "100%" : ""
            }

            readonly property real pctW: (!root.isDesktop && root.effectiveShowPercent) ? Math.ceil(cartPctMetrics.advanceWidth) + s(4) : 0
            readonly property real plateW: Math.max(s(26), hPad * 2 + cellsTotalW + pctW)
            readonly property real plateH: Math.max(s(20), root.pillHeight - extraSpace)

            implicitHeight: root.pillHeight
            height: root.pillHeight
            implicitWidth: plateW + extraSpace
            width: implicitWidth

            readonly property real plateShift: cartMouse.pressed
                ? (liftSpace + shadowOffset)
                : (cartMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !cartWrap.initAnimTrigger
                interval: 150
                onTriggered: cartWrap.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: cartWrap.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            Rectangle {
                x: cartWrap.liftSpace + cartWrap.shadowOffset
                y: cartWrap.liftSpace + cartWrap.shadowOffset
                width: cartWrap.plateW
                height: cartWrap.plateH
                radius: cartWrap.cornerRadius
                color: cartWrap.inkColor
            }

            Rectangle {
                x: cartWrap.plateShift
                y: cartWrap.plateShift
                width: cartWrap.plateW
                height: cartWrap.plateH
                radius: cartWrap.cornerRadius
                color: cartWrap.baseCream
                border.width: cartWrap.borderSize
                border.color: cartWrap.inkColor

                Behavior on x { NumberAnimation { duration: cartMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: cartMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    anchors.centerIn: parent
                    spacing: s(4)

                    Text {
                        visible: root.isDesktop
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰐥"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 13 : 14)
                        color: cartWrap.inkColor
                    }

                    Row {
                        visible: !root.isDesktop
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: cartWrap.cellGap

                        Repeater {
                            model: cartWrap.cellCount

                            delegate: Rectangle {
                                required property int index
                                readonly property real segStart: index / cartWrap.cellCount
                                readonly property real segEnd: (index + 1) / cartWrap.cellCount
                                readonly property real segFill: Math.max(0, Math.min(1, (root.batRatio - segStart) / (segEnd - segStart)))

                                width: cartWrap.cellW
                                height: cartWrap.cellH
                                radius: s(1.5)
                                color: cartWrap.emptyCellFill
                                border.width: 1.3
                                border.color: cartWrap.inkColor
                                clip: true

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: 1.3
                                    height: Math.max(0, (parent.height - 2.6) * parent.segFill)
                                    radius: s(0.8)
                                    color: cartWrap.cellFill
                                    Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                }
                            }
                        }
                    }

                    Text {
                        visible: !root.isDesktop && root.effectiveShowPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.batPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10 : 11)
                        font.weight: Font.Black
                        color: cartWrap.inkColor
                    }
                }
            }

            MouseArea {
                id: cartMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("system")
            }
        }
    }

    // 2b. Neo-Brutalism 4-cell cartridge style (Side / Vertical Bar)
    Component {
        id: sideCartridgeComponent

        Item {
            id: cartSide
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 5 : 6)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color baseCream: cartSideMouse.containsMouse ? "#ffffff" : "#fff8f0"
            readonly property color cellFill: cartSideMouse.containsMouse ? Qt.lighter(root.brutalFillColor, 1.06) : root.brutalFillColor
            readonly property color emptyCellFill: "#e9dfd3"

            readonly property real plateW: s(root.isCompact ? 24 : 26)
            readonly property real plateH: root.isDesktop ? plateW : s(root.isCompact ? 34 : 38)

            implicitWidth: plateW + extraSpace
            implicitHeight: plateH + extraSpace
            width: implicitWidth
            height: implicitHeight

            readonly property real plateShift: cartSideMouse.pressed
                ? (liftSpace + shadowOffset)
                : (cartSideMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !cartSide.initAnimTrigger
                interval: 150
                onTriggered: cartSide.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                x: cartSide.initAnimTrigger ? 0 : s(15)
                Behavior on x { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            Rectangle {
                x: cartSide.liftSpace + cartSide.shadowOffset
                y: cartSide.liftSpace + cartSide.shadowOffset
                width: cartSide.plateW
                height: cartSide.plateH
                radius: cartSide.cornerRadius
                color: cartSide.inkColor
            }

            Rectangle {
                x: cartSide.plateShift
                y: cartSide.plateShift
                width: cartSide.plateW
                height: cartSide.plateH
                radius: cartSide.cornerRadius
                color: cartSide.baseCream
                border.width: cartSide.borderSize
                border.color: cartSide.inkColor

                Behavior on x { NumberAnimation { duration: cartSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: cartSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                Text {
                    visible: root.isDesktop
                    anchors.centerIn: parent
                    text: "󰐥"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(root.isCompact ? 13 : 14)
                    color: cartSide.inkColor
                }

                Column {
                    visible: !root.isDesktop
                    anchors.centerIn: parent
                    spacing: s(2)

                    Repeater {
                        model: 4

                        delegate: Rectangle {
                            required property int index
                            readonly property int cellIdx: 3 - index
                            readonly property real segStart: cellIdx / 4.0
                            readonly property real segEnd: (cellIdx + 1) / 4.0
                            readonly property real segFill: Math.max(0, Math.min(1, (root.batRatio - segStart) / (segEnd - segStart)))

                            width: s(root.isCompact ? 12 : 14)
                            height: s(root.isCompact ? 4.5 : 5)
                            radius: s(1.2)
                            color: cartSide.emptyCellFill
                            border.width: 1.2
                            border.color: cartSide.inkColor
                            clip: true

                            Rectangle {
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.margins: 1.2
                                width: Math.max(0, (parent.width - 2.4) * parent.segFill)
                                radius: s(0.7)
                                color: cartSide.cellFill
                                Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }

            MouseArea {
                id: cartSideMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("system")
            }
        }
    }

    // 3. Neo-Brutalism high-contrast volt sticker badge (Top / Horizontal Bar)
    Component {
        id: topVoltComponent

        Item {
            id: voltWrap
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace
            readonly property real hPad: s(root.isCompact ? 7 : 9)

            readonly property color inkColor: "#141417"
            readonly property color badgeFill: voltMouse.containsMouse ? Qt.lighter(root.voltBadgeColor, 1.06) : root.voltBadgeColor
            readonly property color bevelCol: Qt.darker(root.voltBadgeColor, 1.22)
            readonly property string shownIcon: (!root.isDesktop && root.isCharging) ? "󱐋" : root.batIcon

            TextMetrics {
                id: voltIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isDesktop ? 14 : 15)
                text: root.effectiveShowIcon ? voltWrap.shownIcon : ""
            }

            TextMetrics {
                id: voltPctMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: (!root.isDesktop && root.effectiveShowPercent) ? "100%" : ""
            }

            readonly property real iconW: root.effectiveShowIcon ? Math.ceil(voltIconMetrics.advanceWidth) : 0
            readonly property real textW: (!root.isDesktop && root.effectiveShowPercent) ? Math.ceil(voltPctMetrics.advanceWidth) : 0
            readonly property real gapW: (root.effectiveShowIcon && !root.isDesktop && root.effectiveShowPercent) ? s(5) : 0
            readonly property real plateW: Math.max(s(26), hPad * 2 + iconW + gapW + textW)
            readonly property real plateH: Math.max(s(20), root.pillHeight - extraSpace)

            implicitHeight: root.pillHeight
            height: root.pillHeight
            implicitWidth: plateW + extraSpace
            width: implicitWidth

            readonly property real plateShift: voltMouse.pressed
                ? (liftSpace + shadowOffset)
                : (voltMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !voltWrap.initAnimTrigger
                interval: 150
                onTriggered: voltWrap.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: voltWrap.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            Rectangle {
                x: voltWrap.liftSpace + voltWrap.shadowOffset
                y: voltWrap.liftSpace + voltWrap.shadowOffset
                width: voltWrap.plateW
                height: voltWrap.plateH
                radius: voltWrap.cornerRadius
                color: voltWrap.inkColor
            }

            Rectangle {
                x: voltWrap.plateShift
                y: voltWrap.plateShift
                width: voltWrap.plateW
                height: voltWrap.plateH
                radius: voltWrap.cornerRadius
                color: voltWrap.badgeFill
                border.width: voltWrap.borderSize
                border.color: voltWrap.inkColor

                Behavior on x { NumberAnimation { duration: voltMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: voltMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }

                Rectangle {
                    visible: !voltMouse.pressed
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: voltWrap.borderSize + 2
                    anchors.rightMargin: voltWrap.borderSize + 2
                    anchors.bottomMargin: voltWrap.borderSize
                    height: 2
                    radius: 1
                    color: voltWrap.bevelCol
                }

                Row {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: voltMouse.pressed ? 0 : -0.5
                    spacing: voltWrap.gapW

                    Text {
                        visible: root.effectiveShowIcon
                        anchors.verticalCenter: parent.verticalCenter
                        text: voltWrap.shownIcon
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.isDesktop ? s(root.isCompact ? 14 : 15) : s(root.isCompact ? 12 : 13)
                        color: voltWrap.inkColor
                    }

                    Text {
                        visible: !root.isDesktop && root.effectiveShowPercent
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.batPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        color: voltWrap.inkColor
                    }
                }
            }

            MouseArea {
                id: voltMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("system")
            }
        }
    }

    // 3b. Neo-Brutalism high-contrast volt sticker badge (Side / Vertical Bar)
    Component {
        id: sideVoltComponent

        Item {
            id: voltSide
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color badgeFill: voltSideMouse.containsMouse ? Qt.lighter(root.voltBadgeColor, 1.06) : root.voltBadgeColor
            readonly property color bevelCol: Qt.darker(root.voltBadgeColor, 1.22)
            readonly property string shownIcon: (!root.isDesktop && root.isCharging) ? "󱐋" : root.batIcon

            readonly property real plateW: s(root.isCompact ? 24 : 26)
            readonly property real plateH: s(root.isCompact ? 24 : 26)

            implicitWidth: plateW + extraSpace
            implicitHeight: plateH + extraSpace
            width: implicitWidth
            height: implicitHeight

            readonly property real plateShift: voltSideMouse.pressed
                ? (liftSpace + shadowOffset)
                : (voltSideMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !voltSide.initAnimTrigger
                interval: 150
                onTriggered: voltSide.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                x: voltSide.initAnimTrigger ? 0 : s(15)
                Behavior on x { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            Rectangle {
                x: voltSide.liftSpace + voltSide.shadowOffset
                y: voltSide.liftSpace + voltSide.shadowOffset
                width: voltSide.plateW
                height: voltSide.plateH
                radius: voltSide.cornerRadius
                color: voltSide.inkColor
            }

            Rectangle {
                x: voltSide.plateShift
                y: voltSide.plateShift
                width: voltSide.plateW
                height: voltSide.plateH
                radius: voltSide.cornerRadius
                color: voltSide.badgeFill
                border.width: voltSide.borderSize
                border.color: voltSide.inkColor

                Behavior on x { NumberAnimation { duration: voltSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: voltSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }

                Rectangle {
                    visible: !voltSideMouse.pressed
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: voltSide.borderSize + 2
                    anchors.rightMargin: voltSide.borderSize + 2
                    anchors.bottomMargin: voltSide.borderSize
                    height: 2
                    radius: 1
                    color: voltSide.bevelCol
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: voltSideMouse.pressed ? 0 : -0.5
                    text: root.effectiveShowIcon ? voltSide.shownIcon : root.batCap.toString()
                    font.family: root.effectiveShowIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                    font.pixelSize: root.effectiveShowIcon ? s(root.isCompact ? 13 : 14) : s(root.isCompact ? 9 : 10)
                    font.weight: root.effectiveShowIcon ? Font.Normal : Font.Black
                    color: voltSide.inkColor
                }
            }

            MouseArea {
                id: voltSideMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("system")
            }
        }
    }

    // 4. Solid Pill style (Top & Side)
    Component {
        id: topPillComponent

        ClickButton {
            id: batSolidPill
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview

            height: root.pillHeight
            cornerRadius: height / 2
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.effectiveShowIcon ? root.batIcon : ""
            iconFontSize: s(root.isCompact ? 13.5 : 14.5)
            buttonText: (!root.isVertical && root.effectiveShowPercent) ? root.batPercent : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.batDynamicColor
            textColor: ThemeBackend.onColor(accentColor)

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !batSolidPill.initAnimTrigger; interval: 150; onTriggered: batSolidPill.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: batSolidPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("system")
        }
    }

    Component {
        id: sidePillComponent

        IconButton {
            id: batSolidSide
            readonly property var pill: null
            width: s(root.isCompact ? 28 : 30)
            height: s(root.isCompact ? 28 : 30)
            cornerRadius: width / 2
            buttonIcon: root.effectiveShowIcon ? root.batIcon : ""
            iconFontSize: s(root.isCompact ? 13.5 : 14.5)
            accentColor: root.batDynamicColor
            textColor: ThemeBackend.onColor(accentColor)
            onClicked: root.togglePanel("system")
        }
    }

    // 5. Crisp Outline style (Top & Side)
    Component {
        id: topOutlineComponent

        Item {
            id: outWrap
            readonly property var pill: null
            property bool initAnimTrigger: root.isPreview

            height: root.pillHeight
            implicitHeight: height
            implicitWidth: Math.max(s(root.isCompact ? 34 : 38), outRow.implicitWidth + s(root.isCompact ? 16 : 20))
            width: implicitWidth

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !outWrap.initAnimTrigger; interval: 150; onTriggered: outWrap.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: outWrap.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                radius: Math.max(4, ThemeBackend.borderRadius - s(2))
                color: outMouse.containsMouse ? Qt.alpha(root.batDynamicColor, 0.14) : Qt.alpha(ThemeBackend.surface0, 0.55)
                border.width: 1.5
                border.color: outMouse.containsMouse ? Qt.lighter(root.batDynamicColor, 1.15) : root.batDynamicColor
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }
            }

            Row {
                id: outRow
                anchors.centerIn: parent
                spacing: s(root.isCompact ? 5 : 6)

                Text {
                    visible: root.effectiveShowIcon
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.batIcon
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(root.isCompact ? 13 : 14)
                    color: root.batDynamicColor
                }

                Text {
                    visible: !root.isDesktop && root.effectiveShowPercent
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.batPercent
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 11 : 12)
                    font.bold: true
                    color: ThemeBackend.text
                }
            }

            MouseArea {
                id: outMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("system")
            }
        }
    }

    Component {
        id: sideOutlineComponent

        Item {
            id: outSide
            readonly property var pill: null
            width: s(root.isCompact ? 28 : 30)
            height: s(root.isCompact ? 28 : 30)
            implicitWidth: width
            implicitHeight: height

            Rectangle {
                anchors.fill: parent
                radius: Math.max(4, ThemeBackend.borderRadius - s(2))
                color: outSideMouse.containsMouse ? Qt.alpha(root.batDynamicColor, 0.14) : Qt.alpha(ThemeBackend.surface0, 0.55)
                border.width: 1.5
                border.color: outSideMouse.containsMouse ? Qt.lighter(root.batDynamicColor, 1.15) : root.batDynamicColor
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }
            }

            Text {
                anchors.centerIn: parent
                text: root.effectiveShowIcon ? root.batIcon : root.batCap.toString()
                font.family: root.effectiveShowIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                font.pixelSize: root.effectiveShowIcon ? s(root.isCompact ? 13 : 14) : s(root.isCompact ? 9 : 10)
                font.bold: !root.effectiveShowIcon
                color: root.batDynamicColor
            }

            MouseArea {
                id: outSideMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("system")
            }
        }
    }

    Component {
        id: buttonLayoutComponent

        Item {
            id: buttonLayout
            readonly property var pill: null
            implicitWidth: batButton.width
            implicitHeight: batButton.height

            ClickButton {
                id: batButton
                height: root.pillHeight
                width: root.isVertical ? height : Math.max(s(root.isCompact ? 32 : 36), implicitWidth)
                cornerRadius: root.lockLook ? ThemeBackend.borderRadius : Math.max(0, ThemeBackend.borderRadius - s(2))
                horizontalPadding: s(root.isCompact ? 10 : 12)
                buttonIcon: root.effectiveShowIcon ? root.batIcon : ""
                iconFontSize: s(root.isCompact ? 14 : 15)
                buttonText: (!root.isVertical && root.effectiveShowPercent) ? root.batPercent : ""
                textFontSize: s(root.isCompact ? 11 : 12)
                accentColor: ThemeBackend.stepSurface(ThemeBackend.surface0, root.isCompact && !root.lockLook ? 1.18 : 1.28)
                textColor: root.lockLook ? root.lockBatColor : root.batDynamicColor
                onClicked: root.togglePanel("system")
            }
        }
    }

    Component {
        id: topLayoutComponent

        Row {
            id: sysLayout
            spacing: 0
            readonly property var pill: batPill

            Rectangle {
                id: batPill
                property bool initAnimTrigger: root.isPreview

                property real value: root.isDesktop ? 0.0 : (root.isPreview ? 0.82 : (UPower.displayDevice.ready ? UPower.displayDevice.percentage : 0.0))
                property real animValue: value
                Behavior on animValue { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

                property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

                readonly property real maxWaveAmp: root.isCharging ? root.s(4.5) : root.s(2.5)
                readonly property real waveAmp: (fillRatio < 0.99 && fillRatio > 0.01) ? maxWaveAmp * Math.sin(fillRatio * Math.PI) : 0
                onFillRatioChanged: {
                    if (root.visible && root.usesWaveAnim && fillRatio > 0.0 && fillRatio < 1.0) {
                        if (!waveAnimation.running) waveAnimation.start();
                        if (!root.isActivelyCharging) waveSettleTimer.restart();
                    }
                }

                property color baseAccentColor: root.batDynamicColor
                property color accentColor: batMouseArea.pressed ? Qt.darker(baseAccentColor, 1.15) : (batMouseArea.containsMouse ? Qt.lighter(baseAccentColor, 1.08) : baseAccentColor)

                Text {
                    id: dummyPercentMetrics
                    visible: false
                    text: root.batPercent ? root.batPercent : "100%"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 11 : 12.6)
                    font.bold: true
                }

                Text {
                    id: dummyIconMetrics
                    visible: false
                    text: (!root.isDesktop && root.batStyle === "minimal" && root.isCharging) ? "󱐋" : (root.batIcon ? root.batIcon : "󰁹")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 12 : 13.5)
                }

                property real fullWidthWithPercent: dummyIconMetrics.implicitWidth + s(root.isCompact ? 5 : 6) + dummyPercentMetrics.implicitWidth + s(root.isCompact ? 16 : 18)

                height: root.pillHeight
                property real targetWidth: root.isDesktop ? s(root.isCompact ? 30 : 32) : (root.effectiveShowPercent ? Math.max(fullWidthWithPercent, contentRow.implicitWidth + s(root.isCompact ? 16 : 18)) : fullWidthWithPercent)
                width: targetWidth
                Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

                scale: batMouseArea.pressed ? 0.94 : (batMouseArea.containsMouse ? 1.04 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                radius: Math.max(0, ThemeBackend.borderRadius - s(2))
                property color baseColor: root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0
                color: batPillGlass.active ? "transparent" : (batMouseArea.pressed ? Qt.darker(baseColor, 1.15) : (batMouseArea.containsMouse ? ThemeBackend.stepSurface(baseColor, 1.08) : baseColor))
                Behavior on color { ColorAnimation { duration: 150 } }
                property color baseBorderColor: root.isCompact ? ThemeBackend.surface2 : ThemeBackend.surface1

                GlassFill {
                    id: batPillGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: parent.baseColor
                    tintAmount: 0.3
                    press: batMouseArea.pressed ? 1 : (batMouseArea.containsMouse ? 0.25 : 0)
                    Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }
                clip: true

                Timer {
                    running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !batPill.initAnimTrigger
                    interval: 150
                    onTriggered: batPill.initAnimTrigger = true
                }

                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    y: batPill.initAnimTrigger ? 0 : s(15)
                    Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                }
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Loader {
                    anchors.fill: parent
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillCandy {
                        visible: !root.isDesktop && batPill.fillRatio > 0.001
                        radius: batPill.radius
                        u: root.s(1)
                        fillRatio: batPill.fillRatio
                        marching: root.isActivelyCharging && batPill.fillRatio < 0.995 && root.isFaceVisible
                        colorA: root.candyA
                        colorB: root.candyB
                        opacity: batPillGlass.active ? 0.0 : 1.0
                    }
                }

                FluidWave {
                    id: pillWave
                    anchors.fill: parent
                    visible: root.usesWaveAnim && batPill.fillRatio > 0.001
                    radius: batPill.radius
                    fillLevel: batPill.fillRatio
                    waveAmp: (batPill.fillRatio < 0.99 && batPill.waveAmp > 0) ? Math.min(batPill.waveAmp, Math.min(width * batPill.fillRatio, width * (1.0 - batPill.fillRatio))) : 0
                    phase: root.wavePhase
                    vertical: 0.0
                    color1: (root.batStyle === "minimal") ? root.calmBatFillColor : Qt.lighter(batPill.accentColor, 1.20)
                    color2: (root.batStyle === "minimal") ? root.calmBatFillColor : batPill.accentColor
                    opacity: batPillGlass.active ? 0.0 : 1.0
                }

                Row {
                    id: contentRow
                    anchors.centerIn: parent
                    spacing: root.isDesktop ? 0 : s(root.isCompact ? 5 : 6)
                    readonly property bool festive: root.isChristmasStyle && !root.isDesktop && !batPillGlass.active

                    Text {
                        id: batIconText
                        visible: root.effectiveShowIcon
                        text: (!root.isDesktop && root.batStyle === "minimal" && root.isCharging) ? "󱐋" : root.batIcon
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 12 : 13.5)
                        color: contentRow.festive ? root.festiveInk : (root.isDesktop ? ThemeBackend.red : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0))
                        style: contentRow.festive ? Text.Outline : Text.Normal
                        styleColor: root.festiveHalo
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        id: batPercentText
                        visible: !root.isDesktop && root.effectiveShowPercent
                        text: root.batPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.isCompact ? s(11) : s(12.6)
                        font.bold: true
                        color: contentRow.festive ? root.festiveInk : ThemeBackend.text
                        style: contentRow.festive ? Text.Outline : Text.Normal
                        styleColor: root.festiveHalo
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                WaveClip {
                    id: waveClipBox
                    anchors.fill: parent
                    visible: root.usesWaveAnim
                    radius: batPill.radius
                    fillLevel: batPill.fillRatio
                    waveAmp: pillWave.waveAmp
                    phase: root.wavePhase

                    Row {
                        x: contentRow.x
                        y: contentRow.y
                        spacing: contentRow.spacing

                        Text {
                            visible: batIconText.visible
                            text: batIconText.text
                            font.family: batIconText.font.family
                            font.pixelSize: batIconText.font.pixelSize
                            color: batPillGlass.active ? ThemeBackend.text : Qt.alpha(ThemeBackend.onColor(batPill.accentColor), 0.85)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            visible: batPercentText.visible
                            text: batPercentText.text
                            font.family: batPercentText.font.family
                            font.pixelSize: batPercentText.font.pixelSize
                            font.bold: batPercentText.font.bold
                            color: batPillGlass.active ? ThemeBackend.text : ThemeBackend.onColor(batPill.accentColor)
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                MouseArea {
                    id: batMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.isPreview
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePanel("system")
                }

                Loader {
                    anchors.fill: parent
                    z: 5
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillDecor {
                        radius: batPill.radius
                        u: root.s(1)
                        compact: root.isCompact
                        hovered: batMouseArea.containsMouse
                        active: false
                        ringAlways: root.batLow
                        running: root.isFaceVisible
                        mirrored: I18n.rtl
                        seed: 53
                        bulbColor: root.festiveBulb
                        bulbPeriod: root.batLow ? 260 : 1300
                        showHolly: false
                        showSparkle: !root.isVertical
                        showGarland: false
                        showHat: false
                        idleRing: 0
                    }
                }
            }

            Item {
                id: batCapBox
                visible: !root.isDesktop && root.batStyle === "minimal"
                width: visible ? s(root.isCompact ? 4 : 5) : 0
                height: root.pillHeight

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: s(root.isCompact ? 3 : 4)
                    height: Math.round(root.pillHeight * 0.38)
                    radius: s(1.5)
                    color: batPill.baseBorderColor
                }
            }
        }
    }

    Component {
        id: sideLayoutComponent

        Column {
            id: sysSideLayout
            spacing: 0
            readonly property var pill: batBtn

            Item {
                id: sideBatCapBox
                visible: !root.isDesktop && root.batStyle === "minimal"
                width: batBtn.width
                height: visible ? s(root.isCompact ? 3 : 4) : 0

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: Math.round(batBtn.width * 0.38)
                    height: s(root.isCompact ? 2.5 : 3)
                    radius: s(1)
                    color: batBtn.baseBorderColor
                }
            }

            Rectangle {
                id: batBtn
                width: s(root.isCompact ? (root.isDesktop ? 28 : 26) : (root.isDesktop ? 30 : 28))
                height: root.isDesktop ? width : s(root.isCompact ? 36 : 40)
                Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }
                Behavior on height { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

                radius: Math.max(0, ThemeBackend.borderRadius - s(2))
                property color baseColor: root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0
                color: batBtnGlass.active ? "transparent" : (sideBatMouseArea.pressed ? Qt.darker(baseColor, 1.15) : (sideBatMouseArea.containsMouse ? ThemeBackend.stepSurface(baseColor, 1.08) : baseColor))
                Behavior on color { ColorAnimation { duration: 150 } }

                GlassFill {
                    id: batBtnGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: parent.baseColor
                    tintAmount: 0.3
                    press: sideBatMouseArea.pressed ? 1 : (sideBatMouseArea.containsMouse ? 0.25 : 0)
                    Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                }
                property color baseBorderColor: root.isCompact ? ThemeBackend.surface2 : ThemeBackend.surface1
                clip: true

                scale: sideBatMouseArea.pressed ? 0.94 : (sideBatMouseArea.containsMouse ? 1.04 : 1.0)
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                property real value: root.isDesktop ? 0.0 : (root.isPreview ? 0.82 : (UPower.displayDevice.ready ? UPower.displayDevice.percentage : 0.0))
                property color baseAccentColor: root.batDynamicColor
                property color accentColor: sideBatMouseArea.pressed ? Qt.darker(baseAccentColor, 1.15) : (sideBatMouseArea.containsMouse ? Qt.lighter(baseAccentColor, 1.08) : baseAccentColor)
                property bool initAnimTrigger: root.isPreview

                property real animValue: value
                Behavior on animValue { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

                property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

                readonly property real maxWaveAmp: root.isCharging ? root.s(4.5) : root.s(2.5)
                readonly property real waveAmp: (fillRatio < 0.99 && fillRatio > 0.01) ? maxWaveAmp * Math.sin(fillRatio * Math.PI) : 0

                onFillRatioChanged: {
                    if (root.visible && root.usesWaveAnim && fillRatio > 0.0 && fillRatio < 1.0) {
                        if (!waveAnimation.running) waveAnimation.start();
                        if (!root.isActivelyCharging) waveSettleTimer.restart();
                    }
                }

                Timer {
                    running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !batBtn.initAnimTrigger
                    interval: 150
                    onTriggered: batBtn.initAnimTrigger = true
                }

                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    x: batBtn.initAnimTrigger ? 0 : s(15)
                    Behavior on x { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                }
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Loader {
                    anchors.fill: parent
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillCandy {
                        visible: !root.isDesktop && batBtn.fillRatio > 0.001
                        vertical: true
                        radius: batBtn.radius
                        u: root.s(1)
                        fillRatio: batBtn.fillRatio
                        marching: root.isActivelyCharging && batBtn.fillRatio < 0.995 && root.isFaceVisible
                        colorA: root.candyA
                        colorB: root.candyB
                        opacity: batBtnGlass.active ? 0.0 : 1.0
                    }
                }

                FluidWave {
                    id: sideBatWave
                    anchors.fill: parent
                    visible: root.usesWaveAnim && batBtn.fillRatio > 0.001
                    radius: batBtn.radius
                    fillLevel: batBtn.fillRatio
                    waveAmp: (batBtn.fillRatio < 0.99 && batBtn.waveAmp > 0) ? Math.min(batBtn.waveAmp, Math.min(height * batBtn.fillRatio, height * (1.0 - batBtn.fillRatio))) : 0
                    phase: root.wavePhase
                    vertical: 1.0
                    color1: (root.batStyle === "minimal") ? root.calmBatFillColor : Qt.lighter(batBtn.accentColor, 1.20)
                    color2: (root.batStyle === "minimal") ? root.calmBatFillColor : batBtn.accentColor
                    opacity: batBtnGlass.active ? 0.0 : 1.0
                }

                Item {
                    id: sideContentBox
                    anchors.centerIn: parent
                    visible: root.effectiveShowIcon
                    width: sideBatIconText.implicitWidth
                    height: sideBatIconText.implicitHeight

                    Text {
                        id: sideBatIconText
                        anchors.centerIn: parent
                        text: (!root.isDesktop && root.batStyle === "minimal" && root.isCharging) ? "󱐋" : root.batIcon
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 12 : 13)
                        readonly property bool festive: root.isChristmasStyle && !root.isDesktop && !batBtnGlass.active
                        color: festive ? root.festiveInk : (root.isDesktop ? ThemeBackend.red : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0))
                        style: festive ? Text.Outline : Text.Normal
                        styleColor: root.festiveHalo
                    }
                }

                WaveClip {
                    id: sideWaveClipBox
                    anchors.fill: parent
                    visible: root.usesWaveAnim && root.effectiveShowIcon
                    radius: batBtn.radius
                    fillLevel: batBtn.fillRatio
                    waveAmp: sideBatWave.waveAmp
                    phase: root.wavePhase
                    vertical: true

                    Text {
                        x: sideContentBox.x
                        y: sideContentBox.y
                        text: sideBatIconText.text
                        font.family: sideBatIconText.font.family
                        font.pixelSize: sideBatIconText.font.pixelSize
                        color: batBtnGlass.active ? ThemeBackend.text : Qt.alpha(ThemeBackend.onColor(batBtn.accentColor), 0.85)
                    }
                }

                MouseArea {
                    id: sideBatMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.isPreview
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePanel("system")
                }

                Loader {
                    anchors.fill: parent
                    z: 5
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillDecor {
                        radius: batBtn.radius
                        u: root.s(1)
                        compact: root.isCompact
                        hovered: sideBatMouseArea.containsMouse
                        active: false
                        ringAlways: root.batLow
                        running: root.isFaceVisible
                        mirrored: I18n.rtl
                        seed: 53
                        bulbColor: root.festiveBulb
                        bulbPeriod: root.batLow ? 260 : 1300
                        showHolly: false
                        showSparkle: !root.isVertical
                        showGarland: false
                        showHat: false
                        idleRing: 0
                    }
                }
            }
        }
    }
}