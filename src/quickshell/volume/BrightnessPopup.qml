import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: window
    visible: false
    focus: true

    function s(val) {
        return Scaler.s(val);
    }

    property var exitCallback: null

    function startExit(onFinished) {
        introAnim.stop();
        exitCallback = onFinished;
        exitAnim.restart();
    }

    function resetAndPlayIntro() {
        exitAnim.stop();
        exitCallback = null;
        introAnim.restart();
    }

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { window.cfgRev++; }
        function onSettingsLoaded() { window.cfgRev++; }
        function onRawSettingsChanged() { window.cfgRev++; }
    }
    readonly property string brightnessPopupStyle: {
        let _ = window.cfgRev;
        if (typeof Config === "undefined" || !Config) return "native";
        let gen = Config.getSetting("general", {}) || {};
        return String(gen.brightnessPopupStyle || "native");
    }
    readonly property bool useBrutalShell: brightnessPopupStyle === "brutal" || (brightnessPopupStyle === "native" && ThemeBackend.brutalUi)

    property int bri: (typeof OsdController !== "undefined") ? OsdController.sysBrightness : 100
    property int lastNonZeroBri: bri > 0 ? bri : 100
    readonly property bool isOff: bri <= 0
    readonly property color accentCol: isOff ? ThemeBackend.overlay0 : (Festive.onFor("brightness") ? Festive.gold : ThemeBackend.mauve)

    function applyBrightness(pct) {
        let target = Math.max(0, Math.min(100, Math.round(pct)));
        if (target > 0) {
            window.lastNonZeroBri = target;
        }
        window.bri = target;
        Quickshell.execDetached(["serpantinum-core", "brightness", "set", target.toString()]);
    }

    function toggleBrightness() {
        if (window.bri > 0) {
            window.lastNonZeroBri = window.bri;
            applyBrightness(0);
        } else {
            applyBrightness(window.lastNonZeroBri > 0 ? window.lastNonZeroBri : 100);
        }
    }

    Connections {
        target: (typeof OsdController !== "undefined") ? OsdController : null
        function onSysBrightnessChanged() {
            if (!briSlider.pressed) {
                let v = OsdController.sysBrightness;
                if (v > 0) window.lastNonZeroBri = v;
                window.bri = v;
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 40
        repeat: false
        onTriggered: window.forceActiveFocus()
    }

    onVisibleChanged: {
        if (visible) {
            if (typeof OsdController !== "undefined") {
                let v = OsdController.sysBrightness;
                if (v > 0) lastNonZeroBri = v;
                bri = v;
            }
            forceActiveFocus();
            focusTimer.restart();
            resetAndPlayIntro();
        } else {
            introAnim.stop();
            exitAnim.stop();
            introMain = 0;
            introHeader = 0;
            introContent = 0;
        }
    }

    Component.onCompleted: {
        if (visible) {
            forceActiveFocus();
            focusTimer.restart();
            resetAndPlayIntro();
        }
    }

    property real introMain: 0
    property real introHeader: 0
    property real introContent: 0

    ParallelAnimation {
        id: introAnim
        running: false
        NumberAnimation { target: window; property: "introMain"; to: 1.0; duration: 150; easing.type: Easing.OutCubic }
        SequentialAnimation {
            PauseAnimation { duration: 15 }
            NumberAnimation { target: window; property: "introHeader"; to: 1.0; duration: 180; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 30 }
            NumberAnimation { target: window; property: "introContent"; to: 1.0; duration: 200; easing.type: Easing.OutCubic }
        }
    }

    SequentialAnimation {
        id: exitAnim
        running: false
        ParallelAnimation {
            NumberAnimation { target: window; property: "introContent"; to: 0.0; duration: 195; easing.type: Easing.InOutCubic }
            NumberAnimation { target: window; property: "introHeader"; to: 0.0; duration: 200; easing.type: Easing.InOutCubic }
            NumberAnimation { target: window; property: "introMain"; to: 0.0; duration: 210; easing.type: Easing.InOutCubic }
        }
        ScriptAction {
            script: {
                if (window.exitCallback) {
                    let cb = window.exitCallback;
                    window.exitCallback = null;
                    cb();
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        scale: 0.96 + (0.04 * introMain)
        opacity: introMain
        transform: Translate { y: window.s(14) * (1 - introMain) }

        Rectangle {
            visible: window.useBrutalShell
            x: window.s(4)
            y: window.s(4)
            width: parent.width - window.s(4)
            height: parent.height - window.s(4)
            radius: ThemeBackend.borderRadius
            color: ThemeBackend.brutalInk
        }

        Rectangle {
            anchors.fill: parent
            anchors.rightMargin: window.useBrutalShell ? window.s(4) : 0
            anchors.bottomMargin: window.useBrutalShell ? window.s(4) : 0
            radius: window.brightnessPopupStyle === "minimal" ? window.s(8) : ThemeBackend.borderRadius
            color: window.useBrutalShell
                ? ThemeBackend.brutalCream
                : (window.brightnessPopupStyle === "glass"
                    ? Qt.alpha(ThemeBackend.base, 0.55)
                    : (window.brightnessPopupStyle === "solid"
                        ? ThemeBackend.base
                        : (window.brightnessPopupStyle === "minimal"
                            ? Qt.alpha(ThemeBackend.mantle, 0.94)
                            : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)))))
            border.width: window.useBrutalShell
                ? ThemeBackend.brutalBorderWidth
                : ((window.brightnessPopupStyle === "glass" || window.brightnessPopupStyle === "minimal") && !ThemeBackend.macosBlur ? 1 : 0)
            border.color: window.useBrutalShell
                ? ThemeBackend.brutalInk
                : (window.brightnessPopupStyle === "glass"
                    ? Qt.alpha(ThemeBackend.text, 0.22)
                    : Qt.alpha(ThemeBackend.surface2, 0.6))
            clip: true

            WallpaperBlur {
                z: -1
                anchors.fill: parent
                surfaceEnabled: window.visible && !window.useBrutalShell && window.brightnessPopupStyle !== "solid" && window.brightnessPopupStyle !== "minimal"
                topLeftRadius: parent.topLeftRadius
                topRightRadius: parent.topRightRadius
                bottomLeftRadius: parent.bottomLeftRadius
                bottomRightRadius: parent.bottomRightRadius
            }

            Loader {
                z: 0
                anchors.fill: parent
                active: Festive.onFor("brightness")
                sourceComponent: Component {
                    VolumeChristmasUnder {
                        popup: window
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: window.s(18)
                spacing: window.s(14)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: window.s(18)
                    opacity: introHeader
                    transform: Translate { y: window.s(12) * (1.0 - introHeader) }

                    Item {
                        Layout.preferredWidth: window.s(106)
                        Layout.preferredHeight: window.s(106)

                        MultiEffect {
                            source: centralCore
                            anchors.fill: centralCore
                            visible: !coreGlass.active
                            shadowEnabled: true
                            shadowColor: "#000000"
                            shadowOpacity: 0.45
                            shadowBlur: 1.0
                            shadowVerticalOffset: window.s(4)
                            z: -1
                        }

                        Rectangle {
                            id: centralCore
                            anchors.fill: parent
                            radius: ThemeBackend.borderRadius
                            color: coreGlass.active ? "transparent" : ThemeBackend.base
                            border.color: window.isOff ? ThemeBackend.surface2 : Qt.lighter(window.accentCol, 1.1)
                            border.width: coreGlass.active ? 0 : 2
                            clip: !coreGlass.active
                            Behavior on border.color { ColorAnimation { duration: 200 } }

                            GlassFill {
                                id: coreGlass
                                anchors.fill: parent
                                radius: parent.radius
                                tintColor: ThemeBackend.surface0
                                tintAmount: 0.3
                                shadow: 1
                                press: coreMa.containsMouse ? 0.25 : 0
                                Behavior on press { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                            }

                            FluidWave {
                                id: orbWave
                                anchors.fill: parent

                                property real wavePhase: 0.8
                                NumberAnimation {
                                    id: orbWaveAnim
                                    target: orbWave
                                    property: "wavePhase"
                                    running: window.visible && coreMa.containsMouse && window.bri > 0 && window.bri < 100
                                    loops: Animation.Infinite
                                    from: 0
                                    to: Math.PI * 2
                                    duration: 1200
                                }

                                radius: ThemeBackend.borderRadius
                                fillLevel: Math.max(0.0, Math.min(1.0, window.bri / 100.0))
                                waveAmp: fillLevel < 0.99 ? (window.s(6) * Math.sin(fillLevel * Math.PI)) : 0
                                phase: wavePhase
                                vertical: 1.0
                                color1: Qt.lighter(window.accentCol, 1.15)
                                color2: window.accentCol
                                visible: window.bri > 0 && !coreGlass.active
                            }

                            LiquidFill {
                                anchors.centerIn: parent
                                width: parent.height
                                height: parent.width
                                rotation: -90
                                radius: centralCore.radius
                                fillLevel: orbWave.fillLevel
                                waveAmp: orbWave.waveAmp
                                phase: orbWave.wavePhase
                                color1: orbWave.color1
                                color2: orbWave.color2
                                bodyAlpha: 0.4
                                visible: coreGlass.active && window.bri > 0
                                property real lift: (orbWave.fillLevel > 0.001 && orbWave.fillLevel < 0.999) ? 1.0 : 0.0
                                Behavior on lift { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                                scale: 1.0 + 0.07 * lift
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: window.s(2)

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: window.s(24)
                                    color: window.isOff ? ThemeBackend.subtext0 : ThemeBackend.text
                                    text: window.isOff ? "OFF" : (window.bri + "%")
                                    Behavior on color { ColorAnimation { duration: 200 } }
                                }
                            }

                            Item {
                                id: waveClipItem
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right

                                property real fillRatio: window.bri / 100.0
                                property real waveAmp: fillRatio < 0.99 ? window.s(6) * Math.sin(fillRatio * Math.PI) : 0
                                property real waveCenterOffset: 0.375 * waveAmp * (Math.sin(orbWave.wavePhase) - Math.cos(orbWave.wavePhase))
                                property real baseClipHeight: parent.height * fillRatio

                                height: Math.min(parent.height, Math.max(0, baseClipHeight - waveCenterOffset))
                                clip: true
                                visible: window.bri > 0

                                Text {
                                    width: centralCore.width * 0.85
                                    height: centralCore.height * 0.4
                                    x: (centralCore.width - width) / 2
                                    y: (centralCore.height - height) / 2 - (centralCore.height - waveClipItem.height)
                                    horizontalAlignment: Text.AlignHCenter
                                    verticalAlignment: Text.AlignVCenter
                                    fontSizeMode: Text.Fit
                                    minimumPixelSize: window.s(8)
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: window.s(24)
                                    color: coreGlass.active ? ThemeBackend.text : ThemeBackend.crust
                                    text: window.bri + "%"
                                }
                            }

                            MouseArea {
                                id: coreMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.toggleBrightness()
                                onWheel: (wheel) => {
                                    let delta = wheel.angleDelta.y > 0 ? 5 : -5;
                                    window.applyBrightness(window.bri + delta);
                                }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: window.s(12)

                        ColumnLayout {
                            spacing: window.s(2)
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Black
                                font.pixelSize: window.s(16)
                                color: ThemeBackend.text
                                text: typeof I18n !== "undefined" ? I18n.t("guide.bar.modules.brightness", "Brightness") : "Brightness"
                            }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: window.s(11)
                                color: ThemeBackend.subtext0
                                text: window.isOff ? "Click gauge to restore" : "Click gauge to toggle on/off"
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(24)
                            spacing: window.s(10)

                            IconButton {
                                Layout.alignment: Qt.AlignVCenter
                                size: window.s(28)
                                cornerRadius: window.s(8)
                                buttonIcon: window.bri > 66 ? "󰃠" : (window.bri > 33 ? "󰃟" : (window.bri > 0 ? "󰃞" : "󰃜"))
                                iconFontSize: window.s(15)
                                accentColor: ThemeBackend.surface1
                                textColor: isHoveredOrHighlighted ? ThemeBackend.text : (window.isOff ? ThemeBackend.overlay0 : ThemeBackend.subtext0)
                                onClicked: window.toggleBrightness()
                            }

                            Draggable {
                                id: briSlider
                                Layout.fillWidth: true
                                Layout.preferredHeight: window.s(16)
                                Layout.alignment: Qt.AlignVCenter
                                from: 0.0
                                to: 100.0
                                value: window.bri
                                backgroundColor: ThemeBackend.surface1
                                accentColor: window.accentCol
                                gradColor1: window.accentCol
                                gradColor2: Qt.lighter(window.accentCol, 1.05)
                                gradColor3: Qt.lighter(window.accentCol, 1.10)
                                cornerRadius: window.s(5)
                                handleSize: window.s(18)
                                handleColor: Qt.lighter(window.accentCol, 1.15)
                                handleHoverColor: Qt.lighter(window.accentCol, 1.45)
                                handleDragColor: Qt.lighter(window.accentCol, 1.4)
                                handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                                onMoved: (val) => {
                                    window.applyBrightness(val);
                                }

                                Loader {
                                    z: 4
                                    anchors.fill: parent
                                    active: Festive.onFor("brightness")
                                    sourceComponent: Component {
                                        VolumeSliderChristmasDecor {
                                            popup: window
                                            slider: briSlider
                                            muted: window.isOff
                                            stripeColor: Festive.gold
                                        }
                                    }
                                }
                            }

                            Text {
                                Layout.preferredWidth: window.s(34)
                                Layout.alignment: Qt.AlignVCenter
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Bold
                                font.pixelSize: window.s(11)
                                color: ThemeBackend.subtext0
                                text: window.bri + "%"
                                horizontalAlignment: Text.AlignRight
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: window.s(8)
                    opacity: introContent
                    transform: Translate { y: window.s(8) * (1.0 - introContent) }

                    Repeater {
                        model: [25, 50, 75, 100]
                        delegate: Rectangle {
                            required property int modelData
                            readonly property bool isCurrent: Math.abs(window.bri - modelData) <= 2

                            Layout.fillWidth: true
                            Layout.preferredHeight: window.s(34)
                            radius: Math.max(window.s(8), ThemeBackend.borderRadius - window.s(2))
                            color: isCurrent
                                   ? (Festive.onFor("brightness") ? Festive.gold : ThemeBackend.mauve)
                                   : (presetMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.85) : Qt.alpha(ThemeBackend.surface0, 0.6))
                            border.width: 1
                            border.color: isCurrent ? Qt.lighter(Festive.onFor("brightness") ? Festive.gold : ThemeBackend.mauve, 1.15) : Qt.alpha(ThemeBackend.surface2, 0.4)

                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }

                            scale: presetMa.pressed ? 0.96 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

                            Text {
                                anchors.centerIn: parent
                                text: modelData + "%"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: window.s(12)
                                font.weight: isCurrent ? Font.Bold : Font.Medium
                                color: isCurrent ? ThemeBackend.crust : ThemeBackend.text
                            }

                            MouseArea {
                                id: presetMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: window.applyBrightness(modelData)
                            }
                        }
                    }
                }
            }
        }

        Loader {
            z: 20
            anchors.fill: parent
            active: Festive.onFor("brightness")
            sourceComponent: Component {
                VolumeChristmasOver {
                    popup: window
                }
            }
        }
    }
}
