import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    property string kbStyle: String(readSetting("kbStyle", "kb.style", "button"))
    readonly property bool isBrutalStyle: kbStyle === "brutal" || kbStyle.indexOf("shinchan") === 0
    property bool showIcon: Boolean(readSetting("kbShowIcon", "kb.showIcon", true))

    // 3 poses: "dance", "ruffle", "shock" (Right-click on keycap to switch pose live!)
    readonly property var kbPoses: ["auto", "dance", "ruffle", "shock"]
    property int kbPoseIdx: {
        if (kbStyle === "shinchan-dance") return 1;
        if (kbStyle === "shinchan-ruffle") return 2;
        if (kbStyle === "shinchan-shock") return 3;
        return 0;
    }
    readonly property string selectedKbMode: kbPoses[Math.max(0, Math.min(kbPoses.length - 1, kbPoseIdx))]
    property int layoutSwitchTick: 0

    readonly property string activeKbPose: {
        if (selectedKbMode !== "auto") return selectedKbMode;
        var l = String(root.kbLayout || "").toLowerCase();
        if (l.indexOf("kh") === 0 || l.indexOf("km") === 0) return "ruffle";
        if (layoutSwitchTick % 3 === 1) return "shock";
        return "dance";
    }

    function cycleKbPose() {
        kbPoseIdx = (kbPoseIdx + 1) % kbPoses.length;
        if (typeof Sounds !== "undefined" && typeof Sounds.playSfx === "function") {
            Sounds.playSfx("system/quick_click.wav");
        }
    }

    pillStyle: kbStyle
    revealDelay: 100
    textSpacingVertical: s(isCompact ? 5 : 6)
    pillSourceComponent: isBrutalStyle
        ? (root.isVertical ? sideBrutalComponent : topBrutalComponent)
        : (root.isVertical ? sideButtonComponent : topButtonComponent)

    readonly property bool lockLook: activeTarget ? activeTarget.lockLook === true : false
    readonly property string kbLayout: KeyboardLayout.layout
    readonly property var kbPill: pillLoader.item
    readonly property bool wantsLayout: !root.isPreview && (!module || module.moduleActive)

    SubscriptionGate {
        target: KeyboardLayout
        wanted: root.wantsLayout
    }

    function markLoaded() {
        if (barWindow && KeyboardLayout.ready) barWindow.fastPollerLoaded = true;
    }

    function switchLayout() {
        if (root.isPreview) return;
        root.layoutSwitchTick++;
        KeyboardLayout.switchNext();
    }

    onBarWindowChanged: markLoaded()

    Component.onCompleted: markLoaded()

    Connections {
        target: KeyboardLayout
        function onReadyChanged() { root.markLoaded(); }
        function onLayoutChanged() {
            root.layoutSwitchTick++;
            root.markLoaded();
        }
    }

    onTextClicked: root.switchLayout()

    Item {
        visible: root.showIcon && !root.isVertical
        width: s(root.isCompact ? 18 : 20)
        height: width

        Text {
            anchors.centerIn: parent
            text: "󰌌"
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.subtext0
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        text: root.kbLayout
        font.family: ThemeBackend.fontFamily
        font.pixelSize: s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    // Pure flat-vector 3D Vinyl Sticker Shin-chan (No gradient APIs -> 100% crash-free in Quickshell)
    component KbShinchanSticker: Canvas {
        id: stickerCanvas
        property string pose: "dance"
        property bool hovered: false
        property bool pressed: false
        property real animPhase: 0.0
        property real popBoost: 0.0

        Behavior on popBoost { NumberAnimation { duration: 160; easing.type: Easing.OutQuad } }

        onPoseChanged: {
            popAnim.restart();
            requestPaint();
        }

        SequentialAnimation {
            id: popAnim
            NumberAnimation { target: stickerCanvas; property: "popBoost"; from: 0.0; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: stickerCanvas; property: "popBoost"; to: 0.0; duration: 220; easing.type: Easing.OutBack }
        }

        SequentialAnimation on animPhase {
            running: root.visible && (stickerCanvas.hovered || stickerCanvas.pressed || stickerCanvas.pose === "shock")
            loops: Animation.Infinite
            NumberAnimation { from: 0.0; to: 1.0; duration: stickerCanvas.pose === "shock" ? 260 : 500; easing.type: Easing.InOutSine }
            NumberAnimation { from: 1.0; to: 0.0; duration: stickerCanvas.pose === "shock" ? 260 : 500; easing.type: Easing.InOutSine }
        }

        antialiasing: true
        scale: (pressed ? 0.94 : (hovered ? 1.10 : 1.0)) + popBoost * 0.14
        rotation: pressed ? -4 : (hovered ? (pose === "shock" ? (animPhase - 0.5) * 10 : -5) : 0)
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }
        Behavior on rotation { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

        onAnimPhaseChanged: requestPaint()
        onHoveredChanged: requestPaint()
        onPressedChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()

        function traceOutline(ctx, p, sway) {
            ctx.beginPath();
            if (p === "dance") {
                ctx.moveTo(16, 42);
                ctx.bezierCurveTo(16, 12, 62, 6, 82, 24);
                ctx.lineTo(98 + sway, 20);
                ctx.lineTo(93 + sway, 32);
                ctx.quadraticCurveTo(96, 52, 74, 62);
                ctx.quadraticCurveTo(84, 78, 66, 88);
                ctx.lineTo(68, 99);
                ctx.lineTo(44, 99);
                ctx.lineTo(42, 86);
                ctx.lineTo(24, 78);
                ctx.lineTo(14, 56);
                ctx.closePath();
            } else if (p === "ruffle") {
                ctx.moveTo(16, 46);
                ctx.bezierCurveTo(14, 14, 48, 4, 76, 10);
                ctx.bezierCurveTo(96, 14, 102, 38, 94, 62);
                ctx.bezierCurveTo(88, 84, 64, 96, 36, 92);
                ctx.bezierCurveTo(16, 88, 12, 66, 16, 46);
                ctx.closePath();
            } else {
                ctx.moveTo(14, 48);
                ctx.bezierCurveTo(14, 12, 64, 6, 86, 26);
                ctx.bezierCurveTo(100, 38, 98, 72, 82, 86);
                ctx.lineTo(86, 99);
                ctx.lineTo(22, 99);
                ctx.lineTo(20, 82);
                ctx.closePath();
            }
        }

        function paintDance(ctx, sway, ink, skin, skinShade) {
            // Ponytail
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.moveTo(76, 22);
            ctx.lineTo(96 + sway, 21);
            ctx.lineTo(92 + sway, 30);
            ctx.lineTo(74, 29);
            ctx.closePath();
            ctx.fill();

            // Arms
            ctx.fillStyle = skin;
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.2;
            ctx.beginPath();
            ctx.moveTo(28, 60); ctx.lineTo(18, 36); ctx.lineTo(25, 34); ctx.lineTo(35, 56);
            ctx.closePath(); ctx.fill(); ctx.stroke();
            ctx.beginPath(); ctx.arc(21, 32, 5.5, 0, 6.2832); ctx.fill(); ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(72, 56); ctx.lineTo(84, 34); ctx.lineTo(90, 38); ctx.lineTo(79, 60);
            ctx.closePath(); ctx.fill(); ctx.stroke();
            ctx.beginPath(); ctx.arc(87, 32, 5.5, 0, 6.2832); ctx.fill(); ctx.stroke();

            // Legs
            ctx.beginPath();
            ctx.moveTo(42, 78); ctx.lineTo(38, 94); ctx.lineTo(46, 94); ctx.lineTo(50, 78);
            ctx.closePath(); ctx.fill(); ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(58, 76); ctx.lineTo(66, 92); ctx.lineTo(58, 95); ctx.lineTo(52, 79);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Red suit + 3D cel-shaded spheres
            ctx.fillStyle = "#dc2626";
            ctx.beginPath();
            ctx.moveTo(30, 62); ctx.quadraticCurveTo(54, 56, 76, 62);
            ctx.quadraticCurveTo(84, 78, 64, 84);
            ctx.quadraticCurveTo(42, 86, 30, 76);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = "#ef4444";
            ctx.beginPath(); ctx.arc(41, 61, 12.5, 0, 6.2832); ctx.fill(); ctx.stroke();
            ctx.beginPath(); ctx.arc(57, 61, 12.5, 0, 6.2832); ctx.fill(); ctx.stroke();

            // 3D specular highlights on red spheres
            ctx.fillStyle = "rgba(255, 255, 255, 0.45)";
            ctx.beginPath(); ctx.arc(37, 56, 3.2, 0, 6.2832); ctx.fill();
            ctx.beginPath(); ctx.arc(53, 56, 3.2, 0, 6.2832); ctx.fill();

            // Ear & Head
            ctx.fillStyle = skin;
            ctx.beginPath(); ctx.arc(76, 44, 7.2, 0, 6.2832); ctx.fill(); ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(20, 44);
            ctx.bezierCurveTo(20, 12, 68, 8, 78, 32);
            ctx.bezierCurveTo(84, 48, 66, 62, 42, 60);
            ctx.bezierCurveTo(24, 58, 18, 52, 20, 44);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // 3D cheek shadow & forehead highlight
            ctx.fillStyle = skinShade;
            ctx.beginPath(); ctx.ellipse(48, 55, 16, 4, 0, 0, 6.2832); ctx.fill();
            ctx.fillStyle = "rgba(255, 255, 255, 0.45)";
            ctx.beginPath(); ctx.ellipse(46, 17, 10, 4, 0.1, 0, 6.2832); ctx.fill();

            // Hair cap
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.moveTo(20, 43);
            ctx.bezierCurveTo(20, 13, 62, 8, 78, 28);
            ctx.quadraticCurveTo(52, 16, 28, 30);
            ctx.closePath(); ctx.fill();

            // Brows, wavy eyes & mouth
            ctx.strokeStyle = ink;
            ctx.lineWidth = 5.6;
            ctx.beginPath(); ctx.moveTo(28, 25); ctx.lineTo(37, 19); ctx.lineTo(45, 25); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(52, 24); ctx.lineTo(61, 18); ctx.lineTo(69, 24); ctx.stroke();

            ctx.lineWidth = 2.6;
            ctx.beginPath();
            ctx.moveTo(28, 34); ctx.quadraticCurveTo(33, 31, 38, 34); ctx.quadraticCurveTo(42, 36, 46, 33);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(52, 35); ctx.quadraticCurveTo(57, 38, 62, 35); ctx.quadraticCurveTo(66, 33, 70, 36);
            ctx.stroke();

            ctx.fillStyle = "#c45c5e";
            ctx.beginPath(); ctx.ellipse(42, 45, 6.2, 4.4, -0.15, 0, 6.2832); ctx.fill(); ctx.stroke();
        }

        function paintRuffle(ctx, ink, skin, skinShade) {
            // Ruffled collar
            ctx.fillStyle = "#fff8f0";
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.2;
            ctx.beginPath();
            ctx.moveTo(24, 72); ctx.lineTo(32, 86); ctx.lineTo(40, 76); ctx.lineTo(48, 88);
            ctx.lineTo(56, 78); ctx.lineTo(64, 88); ctx.lineTo(74, 76); ctx.closePath();
            ctx.fill(); ctx.stroke();

            // Chubby face
            ctx.fillStyle = skin;
            ctx.beginPath();
            ctx.moveTo(20, 44);
            ctx.bezierCurveTo(20, 14, 88, 12, 92, 46);
            ctx.bezierCurveTo(94, 72, 72, 86, 48, 84);
            ctx.bezierCurveTo(26, 82, 18, 64, 20, 44);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = skinShade;
            ctx.beginPath(); ctx.ellipse(54, 76, 22, 6, 0, 0, 6.2832); ctx.fill();

            // Curly rust hair swirls
            ctx.fillStyle = "#c2590c";
            ctx.beginPath();
            ctx.arc(42, 18, 11, 0, 6.2832);
            ctx.arc(60, 15, 12.5, 0, 6.2832);
            ctx.arc(78, 19, 13, 0, 6.2832);
            ctx.fill(); ctx.stroke();

            ctx.fillStyle = "rgba(255, 255, 255, 0.32)";
            ctx.beginPath(); ctx.arc(57, 11, 4, 0, 6.2832); ctx.fill();
            ctx.beginPath(); ctx.arc(75, 14, 4.5, 0, 6.2832); ctx.fill();

            // Intense brows & eyes
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.2;
            ctx.beginPath(); ctx.moveTo(30, 32); ctx.lineTo(47, 36); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(76, 32); ctx.lineTo(57, 36); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(51, 28); ctx.lineTo(51, 40); ctx.stroke();

            ctx.fillStyle = ink;
            ctx.beginPath(); ctx.ellipse(38, 39, 5.5, 2.8, 0.12, 0, 6.2832); ctx.fill();
            ctx.beginPath(); ctx.ellipse(66, 39, 5.5, 2.8, -0.12, 0, 6.2832); ctx.fill();

            ctx.beginPath(); ctx.arc(49, 52, 1.5, 0, 6.2832); ctx.fill();
            ctx.beginPath(); ctx.arc(55, 52, 1.5, 0, 6.2832); ctx.fill();

            ctx.fillStyle = "#b95c5e";
            ctx.beginPath();
            ctx.moveTo(62, 65);
            ctx.quadraticCurveTo(70, 62, 76, 67);
            ctx.quadraticCurveTo(69, 73, 62, 65);
            ctx.closePath(); ctx.fill(); ctx.stroke();
        }

        function paintShock(ctx, ink, skin, skinShade) {
            // Red shirt
            ctx.fillStyle = "#dc2626";
            ctx.strokeStyle = ink;
            ctx.lineWidth = 3.4;
            ctx.beginPath();
            ctx.moveTo(22, 74); ctx.lineTo(82, 70); ctx.lineTo(86, 98); ctx.lineTo(22, 98);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            // Raised hands
            ctx.fillStyle = skin;
            ctx.beginPath(); ctx.arc(33, 75, 7.5, 0, 6.2832); ctx.fill(); ctx.stroke();
            ctx.beginPath(); ctx.arc(71, 72, 7.5, 0, 6.2832); ctx.fill(); ctx.stroke();

            // Ear & Head
            ctx.beginPath(); ctx.arc(20, 50, 7.5, 0, 6.2832); ctx.fill(); ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(20, 46);
            ctx.bezierCurveTo(20, 12, 82, 10, 90, 42);
            ctx.bezierCurveTo(94, 62, 74, 74, 48, 72);
            ctx.bezierCurveTo(26, 70, 18, 58, 20, 46);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = skinShade;
            ctx.beginPath(); ctx.ellipse(30, 56, 8, 12, 0.3, 0, 6.2832); ctx.fill();

            // Hair cap
            ctx.fillStyle = ink;
            ctx.beginPath();
            ctx.moveTo(20, 45);
            ctx.bezierCurveTo(20, 13, 66, 8, 84, 28);
            ctx.quadraticCurveTo(54, 18, 28, 32);
            ctx.closePath(); ctx.fill();

            // Panicked brows
            ctx.strokeStyle = ink;
            ctx.lineWidth = 5.4;
            ctx.beginPath(); ctx.moveTo(31, 28); ctx.lineTo(39, 20); ctx.lineTo(47, 29); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(53, 27); ctx.lineTo(60, 18); ctx.lineTo(69, 25); ctx.stroke();

            // Wide shocked eyes
            ctx.fillStyle = "#ffffff";
            ctx.strokeStyle = ink;
            ctx.lineWidth = 2.8;
            ctx.beginPath(); ctx.arc(41, 39, 8.2, 0, 6.2832); ctx.fill(); ctx.stroke();
            ctx.beginPath(); ctx.arc(64, 36, 8.2, 0, 6.2832); ctx.fill(); ctx.stroke();

            ctx.fillStyle = ink;
            ctx.beginPath(); ctx.arc(42, 40, 3.3, 0, 6.2832); ctx.fill();
            ctx.beginPath(); ctx.arc(63, 37, 3.3, 0, 6.2832); ctx.fill();

            // Screaming mouth + tongue
            ctx.fillStyle = "#991b1b";
            ctx.beginPath();
            ctx.moveTo(43, 54);
            ctx.quadraticCurveTo(60, 46, 75, 51);
            ctx.bezierCurveTo(78, 65, 54, 70, 43, 54);
            ctx.closePath(); ctx.fill(); ctx.stroke();

            ctx.fillStyle = "#fb7185";
            ctx.beginPath();
            ctx.ellipse(61, 61, 8.5, 4.2, -0.15, 0, 6.2832);
            ctx.fill();
        }

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();
            ctx.clearRect(0, 0, width, height);
            if (width <= 0 || height <= 0) return;

            var sx = width / 112.0;
            var sy = height / 104.0;
            var sc = Math.min(sx, sy);
            var ox = (width - 112.0 * sc) * 0.5;
            var oy = (height - 104.0 * sc) * 0.5;

            var sway = (animPhase - 0.5) * 6.0;
            var ink = "#241714";
            var skin = "#fbd5bc";
            var skinShade = "rgba(217, 155, 122, 0.45)";

            ctx.save();
            ctx.translate(ox, oy);
            ctx.scale(sc, sc);
            ctx.lineJoin = "round";
            ctx.lineCap = "round";

            // 1. 3D drop shadow
            ctx.save();
            ctx.translate(3.5, 4.5);
            traceOutline(ctx, pose, sway);
            ctx.fillStyle = "rgba(20, 20, 23, 0.78)";
            ctx.fill();
            ctx.strokeStyle = "rgba(20, 20, 23, 0.78)";
            ctx.lineWidth = 8;
            ctx.stroke();
            ctx.restore();

            // 2. White 3D vinyl sticker border
            traceOutline(ctx, pose, sway);
            ctx.fillStyle = "#fffdf7";
            ctx.fill();
            ctx.strokeStyle = "#fffdf7";
            ctx.lineWidth = 9.5;
            ctx.stroke();
            ctx.strokeStyle = "#141417";
            ctx.lineWidth = 2.0;
            ctx.stroke();

            // 3. Character art
            if (pose === "ruffle") {
                paintRuffle(ctx, ink, skin, skinShade);
            } else if (pose === "shock") {
                paintShock(ctx, ink, skin, skinShade);
            } else {
                paintDance(ctx, sway, ink, skin, skinShade);
            }

            ctx.restore();
        }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: kbPill
            property bool initAnimTrigger: root.isPreview
            height: s(root.lockLook ? 36 : (root.isCompact ? 28 : 30))
            maxWidth: s(root.isCompact ? 96 : 100)
            cornerRadius: root.lockLook ? ThemeBackend.borderRadius : Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? "󰌌" : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.kbLayout
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.festiveFill(root.lockLook ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.28) : (root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0), false)
            textColor: ThemeBackend.text

            property real targetWidth: Math.max(s(root.isCompact ? (root.showIcon ? 48 : 32) : (root.showIcon ? 52 : 36)), implicitWidth)
            width: targetWidth

            Behavior on width {
                enabled: barWindow && barWindow.startupCascadeFinished
                NumberAnimation { duration: 480; easing.type: Easing.OutQuint }
            }

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !kbPill.initAnimTrigger; interval: 70; onTriggered: kbPill.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: kbPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.switchLayout()

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: kbPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: kbPill.isHoveredOrHighlighted
                    active: false
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 41
                    bulbColor: Festive.red
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        ClickButton {
            id: kbSide
            width: s(root.isCompact ? 28 : 30)
            height: s(root.isCompact ? 28 : 30)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: 0
            buttonText: root.kbLayout
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.festiveFill(root.lockLook ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.28) : (root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0), false)
            textColor: ThemeBackend.text

            onClicked: root.switchLayout()

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: kbSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: kbSide.isHoveredOrHighlighted
                    active: false
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 41
                    bulbColor: Festive.red
                }
            }
        }
    }

    // Neo-Brutalism 3D Anime Keycap Style (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalKbPill
            property bool initAnimTrigger: root.isPreview
            readonly property bool isHoveredOrHighlighted: brutalKbMouse.containsMouse
            clip: false

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real topPopSpace: s(root.isCompact ? 3 : 4)
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.lockLook ? 8 : (root.isCompact ? 5.5 : 6.5))
            readonly property real hPad: s(root.isCompact ? 6 : 8)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property real baseH: s(root.lockLook ? 36 : (root.isCompact ? 28 : 30))
            readonly property real plateH: Math.max(s(19), baseH - extraSpace - topPopSpace)
            readonly property real shinSize: Math.max(s(24), baseH + s(2))
            readonly property real shinW: Math.round(shinSize * 1.08)
            readonly property real stickerReserveW: root.showIcon ? Math.round(shinW * 0.84) : 0

            readonly property color inkColor: "#141417"
            readonly property color keycapFill: brutalKbMouse.containsMouse ? "#ffe97d" : "#fff8f0"
            readonly property color bevelFill: brutalKbMouse.containsMouse ? "#ebd04d" : "#e5d8c8"

            TextMetrics {
                id: kbTextMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 11 : 12)
                font.weight: Font.Black
                text: root.kbLayout || "US"
            }

            readonly property real minTotalWidth: s(root.isCompact ? (root.showIcon ? 60 : 36) : (root.showIcon ? 68 : 40))
            readonly property real maxTotalWidth: s(root.isCompact ? 116 : 128)
            readonly property real rawW: hPad * 2 + stickerReserveW + Math.ceil(kbTextMetrics.advanceWidth) + extraSpace + s(4)

            height: baseH
            implicitHeight: baseH
            implicitWidth: Math.max(minTotalWidth, Math.min(maxTotalWidth, rawW))
            width: implicitWidth

            readonly property real plateW: Math.max(s(26), width - extraSpace - s(2))
            readonly property real plateShift: brutalKbMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalKbMouse.containsMouse ? 0 : liftSpace)

            Behavior on width {
                enabled: barWindow && barWindow.startupCascadeFinished
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !brutalKbPill.initAnimTrigger
                interval: 70
                onTriggered: brutalKbPill.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalKbPill.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // Hard drop shadow
            Rectangle {
                x: brutalKbPill.liftSpace + brutalKbPill.shadowOffset + s(2)
                y: brutalKbPill.topPopSpace + brutalKbPill.liftSpace + brutalKbPill.shadowOffset
                width: brutalKbPill.plateW
                height: brutalKbPill.plateH
                radius: brutalKbPill.cornerRadius
                color: brutalKbPill.inkColor
            }

            // 3D Keycap plate
            Item {
                x: brutalKbPill.plateShift + s(2)
                y: brutalKbPill.topPopSpace + brutalKbPill.plateShift
                width: brutalKbPill.plateW
                height: brutalKbPill.plateH
                clip: false

                Behavior on x { NumberAnimation { duration: brutalKbMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalKbMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalKbPill.cornerRadius
                    color: brutalKbPill.keycapFill
                    border.width: brutalKbPill.borderSize
                    border.color: brutalKbPill.inkColor
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: brutalKbPill.borderSize + 2
                        anchors.rightMargin: brutalKbPill.borderSize + 2
                        anchors.topMargin: brutalKbPill.borderSize
                        height: 2
                        radius: 1
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }

                    Rectangle {
                        visible: !brutalKbMouse.pressed
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: brutalKbPill.borderSize + 2
                        anchors.rightMargin: brutalKbPill.borderSize + 2
                        anchors.bottomMargin: brutalKbPill.borderSize
                        height: 2.5
                        radius: 1
                        color: brutalKbPill.bevelFill
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                }

                // 3D Pop-Out Shin-chan Sticker on left
                KbShinchanSticker {
                    visible: root.showIcon
                    z: 6
                    x: -s(2)
                    y: -brutalKbPill.topPopSpace - s(2)
                    width: brutalKbPill.shinW
                    height: brutalKbPill.shinSize
                    pose: root.activeKbPose
                    hovered: brutalKbMouse.containsMouse
                    pressed: brutalKbMouse.pressed
                }

                // Layout code ("US", "KH", etc.)
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: brutalKbMouse.pressed ? 0 : -0.5
                    anchors.right: parent.right
                    anchors.rightMargin: brutalKbPill.hPad
                    text: root.kbLayout
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 11 : 12)
                    font.weight: Font.Black
                    color: brutalKbPill.inkColor
                }
            }

            MouseArea {
                id: brutalKbMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        root.cycleKbPose();
                    } else {
                        root.switchLayout();
                    }
                }
            }
        }
    }

    // Neo-Brutalism 3D Anime Keycap Style (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalKbSide
            readonly property bool isHoveredOrHighlighted: brutalSideMouse.containsMouse
            clip: false

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real topPopSpace: root.showIcon ? s(4) : 0
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 5.5 : 6.5)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color keycapFill: brutalSideMouse.containsMouse ? "#ffe97d" : "#fff8f0"
            readonly property color bevelFill: brutalSideMouse.containsMouse ? "#ebd04d" : "#e5d8c8"

            readonly property real plateW: s(root.isCompact ? 28 : 32)
            readonly property real plateH: s(root.isCompact ? 30 : 34)

            width: plateW + extraSpace
            height: plateH + extraSpace + topPopSpace
            implicitWidth: width
            implicitHeight: height

            readonly property real plateShift: brutalSideMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalSideMouse.containsMouse ? 0 : liftSpace)

            Rectangle {
                x: brutalKbSide.liftSpace + brutalKbSide.shadowOffset
                y: brutalKbSide.topPopSpace + brutalKbSide.liftSpace + brutalKbSide.shadowOffset
                width: brutalKbSide.plateW
                height: brutalKbSide.plateH
                radius: brutalKbSide.cornerRadius
                color: brutalKbSide.inkColor
            }

            Item {
                x: brutalKbSide.plateShift
                y: brutalKbSide.topPopSpace + brutalKbSide.plateShift
                width: brutalKbSide.plateW
                height: brutalKbSide.plateH
                clip: false

                Behavior on x { NumberAnimation { duration: brutalSideMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.fill: parent
                    radius: brutalKbSide.cornerRadius
                    color: brutalKbSide.keycapFill
                    border.width: brutalKbSide.borderSize
                    border.color: brutalKbSide.inkColor
                    Behavior on color { ColorAnimation { duration: 120 } }

                    Rectangle {
                        visible: !brutalSideMouse.pressed
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: brutalKbSide.borderSize + 2
                        anchors.rightMargin: brutalKbSide.borderSize + 2
                        anchors.bottomMargin: brutalKbSide.borderSize
                        height: 2
                        radius: 1
                        color: brutalKbSide.bevelFill
                    }
                }

                KbShinchanSticker {
                    visible: root.showIcon
                    z: 6
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: -brutalKbSide.topPopSpace - s(2)
                    width: brutalKbSide.plateW + s(2)
                    height: Math.round(width * 0.92)
                    pose: root.activeKbPose
                    hovered: brutalSideMouse.containsMouse
                    pressed: brutalSideMouse.pressed
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: s(3)
                    text: root.kbLayout
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 9.5 : 10.5)
                    font.weight: Font.Black
                    color: brutalKbSide.inkColor
                }
            }

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        root.cycleKbPose();
                    } else {
                        root.switchLayout();
                    }
                }
            }
        }
    }
}