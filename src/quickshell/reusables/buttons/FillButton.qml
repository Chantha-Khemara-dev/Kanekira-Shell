import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Item {
    id: root
    implicitWidth: root.maxWidth > 0 ? Math.min(desiredWidth, root.maxWidth) : desiredWidth
    implicitHeight: 56

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    readonly property bool brutalUi: {
        void root.brutalCfgRev;
        if (typeof Config === "undefined" || !Config) return false;
        var opts = Config.options;
        var raw;
        if (opts) {
            var gVal = (opts.general && opts.general.brutalUi !== undefined) ? opts.general.brutalUi : undefined;
            var tVal = (opts.theme && opts.theme.brutalUi !== undefined) ? opts.theme.brutalUi : undefined;
            raw = (gVal !== undefined) ? gVal : tVal;
        }
        if (raw === undefined && typeof Config.getSetting === "function") {
            var gen = Config.getSetting("general", {}) || {};
            var thm = Config.getSetting("theme", {}) || {};
            raw = (gen.brutalUi !== undefined) ? gen.brutalUi : thm.brutalUi;
        }
        if (typeof raw === "function") {
            try { raw = raw(); } catch (e) { raw = false; }
        }
        return Boolean(raw);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: 2
    readonly property int brutalShadowOffset: root.brutalUi
        ? (root.isTriggered ? 1 : (btnMa.pressed ? 2 : (root.isHoveredOrHighlighted ? 4 : 3)))
        : 0

    readonly property color brutalFillAccent: {
        var a = String(root.accentColor).toLowerCase();
        if (a.indexOf("ff6b6b") !== -1) return root.brutalCoral;
        if (a.indexOf("4ecdc4") !== -1) return root.brutalTeal;
        if (a.indexOf("a370f7") !== -1) return root.brutalPurple;
        if (a.indexOf("fee440") !== -1) return root.brutalYellow;
        return root.brutalYellow;
    }

    property int horizontalPadding: 30
    property int cornerRadius: 12
    readonly property real effectiveRadius: Math.max(0, Math.min(root.brutalUi ? Math.min(root.cornerRadius, 9) : root.cornerRadius, Math.min(width > 0 ? width : desiredWidth, height > 0 ? height : implicitHeight) / 2))

    property string buttonText: ""
    property string subText: ""
    property string buttonIcon: "󰐊"
    property int iconFontSize: 20
    property int textFontSize: 16
    property int maxTextWidth: 0
    property int maxWidth: 0
    property int contentAlignment: Qt.AlignHCenter

    property bool vertical: false
    property color accentColor: ThemeBackend.blue
    property color baseColor: ThemeBackend.mantle
    property color hoverColor: ThemeBackend.base
    property color textColor: ThemeBackend.text
    property color restTextColor: root.accentColor
    property real bgOpacity: 1.0
    property color filledTextColor: ThemeBackend.onColor(accentColor)
    property int fillDuration: 800
    property int autoResetTimeout: 1200
    property bool action_highlight: false

    readonly property color activeRestTextColor: root.brutalUi
        ? root.brutalInk
        : root.restTextColor

    readonly property color activeHoverTextColor: root.brutalUi
        ? root.brutalInk
        : root.textColor

    readonly property color activeFilledTextColor: root.brutalUi
        ? root.brutalInk
        : root.filledTextColor

    readonly property color activeAccentColor: root.brutalUi
        ? root.brutalFillAccent
        : root.accentColor

    property real iconTextWidth: buttonIcon !== "" ? iconFontSize : 0
    property real textColWidth: Math.max(buttonText !== "" ? buttonText.length * (textFontSize * 0.6) : 0, subText !== "" ? subText.length * (textFontSize * 0.4) : 0)
    property real calculatedContentWidth: iconTextWidth + (iconTextWidth > 0 && textColWidth > 0 ? 12 : 0) + textColWidth
    property real desiredWidth: Math.max(200, calculatedContentWidth + horizontalPadding * 2)

    signal triggered()

    property int chargingSoundHandle: -1
    property real fillLevel: 0.0
    property bool isTriggered: false
    property real flashOpacity: 0.0
    property real popScale: 1.0

    property bool isHoveredOrHighlighted: (btnMa.containsMouse || root.action_highlight) && !root.isTriggered
    readonly property bool hasContent: root.buttonText !== "" || root.subText !== "" || root.buttonIcon !== ""

    function reset() {
        resetTimer.stop();
        root.isTriggered = false;
        fillAnim.stop();
        drainAnim.start();
    }

    Timer {
        id: resetTimer
        interval: root.autoResetTimeout
        repeat: false
        onTriggered: root.reset()
    }

    component ButtonContent : Item {
        id: bRoot
        property color contentTextColor: root.activeRestTextColor
        property real currentFill: 0.0

        implicitWidth: contentRow.implicitWidth
        implicitHeight: contentRow.implicitHeight

        RowLayout {
            id: contentRow
            layoutDirection: I18n.layoutDirection
            x: {
                if (root.contentAlignment === Qt.AlignHCenter) {
                    return Math.round((parent.width - width) / 2);
                }
                let alignLeft = (root.contentAlignment === Qt.AlignLeft && !I18n.rtl) || (root.contentAlignment === Qt.AlignRight && I18n.rtl);
                return alignLeft ? root.horizontalPadding : (parent.width - width - root.horizontalPadding);
            }
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            Text {
                id: iconText
                visible: root.buttonIcon !== ""
                text: root.buttonIcon
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.iconFontSize
                font.bold: root.brutalUi
                color: bRoot.contentTextColor
                Behavior on color { ColorAnimation { duration: 150 } }

                property real iconXInBRoot: contentRow.x + iconText.x + (iconText.width / 2)
                property real charNorm: bRoot.width > 0 ? iconXInBRoot / bRoot.width : 0
                property real bump: bRoot.currentFill > 0.001 && bRoot.currentFill < 0.999
                                    ? Math.exp(-Math.pow((bRoot.currentFill - charNorm) * 9, 2))
                                    : 0.0

                transform: [
                    Translate { y: -iconText.bump * 1.0 },
                    Scale {
                        origin.x: width / 2
                        origin.y: height / 2
                        xScale: 1.0 + iconText.bump * 0.03
                        yScale: 1.0 + iconText.bump * 0.03
                    }
                ]
            }

            ColumnLayout {
                id: textCol
                visible: root.buttonText !== "" || root.subText !== ""
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                Text {
                    id: rtlMainText
                    visible: I18n.rtl && root.buttonText !== ""
                    text: root.buttonText
                    font.family: ThemeBackend.fontFamily
                    font.weight: root.brutalUi ? Font.Black : Font.Bold
                    font.pixelSize: root.textFontSize
                    color: bRoot.contentTextColor
                    horizontalAlignment: root.contentAlignment === Qt.AlignHCenter ? Text.AlignHCenter : I18n.textAlignment
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Row {
                    id: charRow
                    visible: !I18n.rtl
                    spacing: 0
                    Repeater {
                        model: Array.from(root.buttonText)
                        Item {
                            id: charSlot
                            required property string modelData
                            required property int index

                            width: charText.implicitWidth
                            height: charText.implicitHeight

                            property real charXInBRoot: contentRow.x + textCol.x + charRow.x + charSlot.x + (charSlot.width / 2)
                            property real charNorm: bRoot.width > 0 ? charXInBRoot / bRoot.width : 0
                            property real bump: bRoot.currentFill > 0.001 && bRoot.currentFill < 0.999
                                                ? Math.exp(-Math.pow((bRoot.currentFill - charNorm) * 9, 2))
                                                : 0.0

                            property real animScale: 1.0
                            property real animY: 0.0
                            property real animRotation: 0.0

                            Component.onCompleted: entranceAnim.restart()

                            SequentialAnimation {
                                id: entranceAnim
                                PauseAnimation { duration: charSlot.index * 20 }
                                ParallelAnimation {
                                    NumberAnimation {
                                        target: charSlot
                                        property: "animScale"
                                        from: 0.55
                                        to: 1.0
                                        duration: 250
                                        easing.type: Easing.OutBack
                                        easing.overshoot: 1.35
                                    }
                                    NumberAnimation {
                                        target: charSlot
                                        property: "animY"
                                        from: 4
                                        to: 0
                                        duration: 250
                                        easing.type: Easing.OutBack
                                        easing.overshoot: 1.25
                                    }
                                    NumberAnimation {
                                        target: charSlot
                                        property: "animRotation"
                                        from: (charSlot.index % 2 === 0 ? -10 : 10)
                                        to: 0
                                        duration: 250
                                        easing.type: Easing.OutCubic
                                    }
                                    NumberAnimation {
                                        target: charSlot
                                        property: "opacity"
                                        from: 0.0
                                        to: 1.0
                                        duration: 150
                                        easing.type: Easing.OutQuad
                                    }
                                }
                            }

                            Text {
                                id: charText
                                anchors.centerIn: parent
                                text: charSlot.modelData === " " ? "\u00A0" : charSlot.modelData
                                font.family: ThemeBackend.fontFamily
                                font.weight: root.brutalUi ? Font.Black : Font.Bold
                                font.pixelSize: root.textFontSize
                                color: bRoot.contentTextColor
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            transform: [
                                Translate { y: charSlot.animY - (charSlot.bump * 3.5) },
                                Scale {
                                    origin.x: charSlot.width / 2
                                    origin.y: charSlot.height / 2
                                    xScale: charSlot.animScale * (1.0 + charSlot.bump * 0.12)
                                    yScale: charSlot.animScale * (1.0 + charSlot.bump * 0.12)
                                },
                                Rotation {
                                    origin.x: charSlot.width / 2
                                    origin.y: charSlot.height / 2
                                    angle: charSlot.animRotation + (charSlot.bump * (charSlot.index % 2 === 0 ? -7 : 7))
                                }
                            ]
                        }
                    }
                }

                Text {
                    id: subTextItem
                    visible: root.subText !== ""
                    text: root.subText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Math.max(10, root.textFontSize - 6)
                    font.weight: root.brutalUi ? Font.Bold : Font.Normal
                    color: bRoot.contentTextColor
                    horizontalAlignment: root.contentAlignment === Qt.AlignHCenter ? Text.AlignHCenter : I18n.textAlignment
                    opacity: root.brutalUi ? 0.9 : 0.8
                    Behavior on color { ColorAnimation { duration: 150 } }

                    property real subTextXInBRoot: contentRow.x + textCol.x + subTextItem.x + (subTextItem.width / 2)
                    property real charNorm: bRoot.width > 0 ? subTextXInBRoot / bRoot.width : 0
                    property real bump: bRoot.currentFill > 0.001 && bRoot.currentFill < 0.999
                                        ? Math.exp(-Math.pow((bRoot.currentFill - charNorm) * 9, 2))
                                        : 0.0

                    transform: [
                        Translate { y: -subTextItem.bump * 2.5 },
                        Scale {
                            origin.x: width / 2
                            origin.y: height / 2
                            xScale: 1.0 + subTextItem.bump * 0.08
                            yScale: 1.0 + subTextItem.bump * 0.08
                        }
                    ]
                }
            }
        }
    }

    Rectangle {
        id: cardShadow
        anchors.fill: parent
        anchors.leftMargin: root.brutalUi ? root.brutalShadowOffset : 0
        anchors.topMargin: root.brutalUi ? root.brutalShadowOffset : 2
        anchors.rightMargin: root.brutalUi ? -root.brutalShadowOffset : 0
        anchors.bottomMargin: root.brutalUi ? -root.brutalShadowOffset : -2
        radius: root.effectiveRadius
        color: root.brutalUi ? root.brutalInk : Qt.rgba(0, 0, 0, 0.14)
        scale: root.brutalUi ? 1.0 : btnShape.scale
        opacity: root.brutalUi
            ? (root.isTriggered ? 0.45 : 1.0) * root.bgOpacity
            : (root.isTriggered ? 0.06 : (root.isHoveredOrHighlighted ? 0.24 : 0.14))
        z: -2
        Behavior on opacity { NumberAnimation { duration: 150 } }
    }

    Rectangle {
        id: cardGlowShadow
        visible: !root.brutalUi && opacity > 0.001
        anchors.fill: parent
        anchors.topMargin: 2
        anchors.bottomMargin: -2
        radius: Math.min(root.effectiveRadius + 2, Math.min(width, height) / 2)
        color: root.accentColor
        scale: btnShape.scale
        opacity: root.isHoveredOrHighlighted && !root.isTriggered ? 0.18 : 0.0
        z: -2
        Behavior on opacity { NumberAnimation { duration: 250 } }
    }

    Rectangle {
        id: btnShape
        anchors.fill: parent
        radius: root.effectiveRadius
        clip: root.brutalUi ? true : !glass.active
        border.width: root.brutalUi ? root.brutalBorder : 0
        border.color: root.brutalUi ? root.brutalInk : "transparent"
        color: root.brutalUi
            ? Qt.alpha(root.isHoveredOrHighlighted ? root.brutalCreamAlt : root.brutalCream, Math.min(1, root.bgOpacity))
            : (glass.active ? "transparent" : Qt.alpha(root.isHoveredOrHighlighted ? root.hoverColor : root.baseColor, Math.min(1, root.bgOpacity * (root.isHoveredOrHighlighted ? root.hoverColor.a : root.baseColor.a))))

        Behavior on color { ColorAnimation { duration: 150 } }

        GlassFill {
            id: glass
            visible: !root.brutalUi
            anchors.fill: parent
            shadow: 1
            press: (btnMa.pressed && !root.isTriggered) ? 0.6 + 0.4 * root.fillLevel : (root.isHoveredOrHighlighted ? 0.25 : 0)
            pulse: Math.min(1, root.flashOpacity * 2.5)
            Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            radius: root.effectiveRadius
            tintColor: root.isHoveredOrHighlighted ? root.hoverColor : root.baseColor
            tintAmount: (root.isHoveredOrHighlighted ? 0.4 : 0.28) * root.bgOpacity
            Behavior on tintAmount { NumberAnimation { duration: 150 } }
        }

        scale: (btnMa.pressed && !root.isTriggered ? 0.96 : (root.isHoveredOrHighlighted ? 1.02 : 1.0)) * root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        SequentialAnimation {
            id: btnPopAnim
            NumberAnimation { target: root; property: "popScale"; to: 0.95; duration: 110; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
        }

        property real wavePhase: 0.0
        NumberAnimation on wavePhase {
            running: root.visible && root.fillLevel > 0.0 && root.fillLevel < 1.0
            loops: Animation.Infinite
            from: 0; to: Math.PI * 2; duration: 800
        }

        readonly property real waveAmp: {
            if (root.fillLevel <= 0.001 || root.fillLevel >= 0.99) return 0;
            let span = root.vertical ? height : width;
            return Math.min(10, Math.min(span * root.fillLevel, span - span * root.fillLevel)) * Math.sin(root.fillLevel * Math.PI);
        }

        Loader {
            anchors.fill: parent
            active: !glass.active && root.fillLevel > 0.001
            sourceComponent: Component {
                FluidWave {
                    anchors.fill: parent
                    radius: root.effectiveRadius
                    fillLevel: root.fillLevel
                    waveAmp: btnShape.waveAmp
                    phase: btnShape.wavePhase
                    vertical: root.vertical ? 1.0 : 0.0
                    color1: root.brutalUi ? Qt.darker(root.activeAccentColor, 1.12) : Qt.darker(root.accentColor, 1.15)
                    color2: root.activeAccentColor
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: glass.active && root.fillLevel > 0.001
            sourceComponent: Component {
                Item {
                    anchors.fill: parent
                    LiquidFill {
                        anchors.centerIn: parent
                        width: root.vertical ? parent.height : parent.width
                        height: root.vertical ? parent.width : parent.height
                        rotation: root.vertical ? -90 : 0
                        radius: root.effectiveRadius
                        fillLevel: root.fillLevel
                        waveAmp: btnShape.waveAmp
                        phase: btnShape.wavePhase
                        color1: Qt.lighter(root.accentColor, 1.1)
                        color2: root.accentColor
                        bodyAlpha: 0.4
                        property real lift: (root.fillLevel > 0.001 && root.fillLevel < 0.999) ? 1.0 : 0.0
                        Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                        transformOrigin: root.vertical ? Item.Center : Item.Left
                        scale: 1.0 + 0.07 * lift
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.effectiveRadius
            color: root.brutalUi ? root.brutalTeal : "#ffffff"
            opacity: root.flashOpacity
            visible: !glass.active && root.flashOpacity > 0.001
            PropertyAnimation on opacity { id: btnFlashAnim; to: 0; duration: 400; easing.type: Easing.OutExpo }
        }

        Loader {
            anchors.fill: parent
            active: root.hasContent
            sourceComponent: Component {
                ButtonContent {
                    width: btnShape.width
                    height: btnShape.height
                    contentTextColor: root.isHoveredOrHighlighted ? root.activeHoverTextColor : root.activeRestTextColor
                    currentFill: root.fillLevel
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: root.hasContent && root.fillLevel > 0.001
            sourceComponent: Component {
                WaveClip {
                    anchors.fill: parent
                    radius: root.effectiveRadius
                    fillLevel: root.fillLevel
                    waveAmp: btnShape.waveAmp
                    phase: btnShape.wavePhase
                    vertical: root.vertical

                    ButtonContent {
                        width: btnShape.width
                        height: btnShape.height
                        contentTextColor: root.activeFilledTextColor
                        currentFill: root.fillLevel
                    }
                }
            }
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.isTriggered
            cursorShape: root.isTriggered ? Qt.ArrowCursor : Qt.PointingHandCursor

            onPressed: {
                if (!root.isTriggered) {
                    if (root.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(root.chargingSoundHandle);
                        root.chargingSoundHandle = -1;
                    }
                    if (typeof Sounds !== "undefined") {
                        root.chargingSoundHandle = Sounds.playUntilStopped("reusables/fillbutton/charge_loop.wav", 0.6, false);
                    }
                    drainAnim.stop();
                    fillAnim.start();
                }
            }

            onReleased: {
                if (!root.isTriggered && root.fillLevel < 1.0) {
                    if (root.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(root.chargingSoundHandle);
                        root.chargingSoundHandle = -1;
                    }
                    fillAnim.stop();
                    drainAnim.start();
                }
            }

            onCanceled: {
                if (!root.isTriggered && root.fillLevel < 1.0) {
                    if (root.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(root.chargingSoundHandle);
                        root.chargingSoundHandle = -1;
                    }
                    fillAnim.stop();
                    drainAnim.start();
                }
            }
        }

        NumberAnimation {
            id: fillAnim
            target: root
            property: "fillLevel"
            to: 1.0
            duration: root.fillDuration * (1.0 - root.fillLevel)
            easing.type: Easing.InSine
            onFinished: {
                root.isTriggered = true;
                root.flashOpacity = 0.5;
                btnPopAnim.start();
                if (root.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                    Sounds.stopSfx(root.chargingSoundHandle);
                    root.chargingSoundHandle = -1;
                }
                if (typeof Sounds !== "undefined") {
                    Sounds.playSfx("reusables/fillbutton/button.wav");
                }
                btnFlashAnim.start();
                root.triggered();
                if (root.autoResetTimeout > 0) {
                    resetTimer.restart();
                }
            }
        }

        NumberAnimation {
            id: drainAnim
            target: root
            property: "fillLevel"
            to: 0.0
            duration: (root.fillDuration * 1.875) * root.fillLevel
            easing.type: Easing.OutQuad
        }
    }

    Component.onDestruction: {
        if (root.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
            Sounds.stopSfx(root.chargingSoundHandle);
            root.chargingSoundHandle = -1;
        }
    }
}