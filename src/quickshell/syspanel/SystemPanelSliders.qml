import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

Rectangle {
    id: slidersBox
    required property var panel
    property alias volumeSlider: volRow.slider
    property alias micSlider: micRow.slider
    property alias brightnessSlider: briRow.slider

    function setAudioPct(node, pct, muted) {
        if (!node) return;
        if (pct > 0 && muted && node.audio && node.audio.muted) {
            Audio.toggleMute(node);
        }
        Audio.setVolume(node, pct);
    }

    property int lastNonZeroBri: panel.sysBrightness > 0 ? Math.round(panel.sysBrightness) : 50

    Layout.fillWidth: true
    Layout.preferredHeight: slidersCol.implicitHeight + panel.s(20)
    Layout.maximumHeight: slidersCol.implicitHeight + panel.s(20)
    radius: panel.boxRadius
    color: panel.isBrutal ? ThemeBackend.brutalCreamAlt : (slidersGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04)))
    border.width: panel.isBrutal ? ThemeBackend.brutalBorderWidth : 0
    border.color: ThemeBackend.brutalInk
    layer.enabled: panel.isBrutal
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: ThemeBackend.brutalInk
        shadowOpacity: 1.0
        shadowBlur: 0.0
        shadowVerticalOffset: panel.s(3)
        shadowHorizontalOffset: panel.s(3)
    }
    opacity: panel.introSliders
    transform: Translate { x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introSliders) }

    GlassFill {
        id: slidersGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.3
    }

    component SliderRow: RowLayout {
        id: row
        Layout.fillWidth: true
        spacing: slidersBox.panel.s(10)

        property string iconText: ""
        property bool muted: false
        property real externalValue: 0
        property color baseAccent: ThemeBackend.blue
        property color festiveAccent: Festive.green
        property color festiveMutedAccent: Qt.darker(Festive.red, 1.45)
        property color stripeColor: Festive.red
        property color glowTint: Festive.green
        property bool glowActive: !muted && externalValue > 0
        property bool showHolly: false
        property int seed: 71
        property int throttleMs: 50
        property bool allowRightClick: false

        readonly property alias slider: sliderItem

        signal draggingChanged(bool active)
        signal commitValue(int pct)
        signal iconClicked()
        signal iconRightClicked()

        Timer {
            id: syncDelay
            interval: 800
            repeat: false
            onTriggered: row.draggingChanged(false)
        }

        Timer {
            id: cmdThrottle
            interval: row.throttleMs
            property int targetPct: -1
            onTriggered: {
                if (targetPct >= 0) {
                    let pct = targetPct;
                    targetPct = -1;
                    row.commitValue(pct);
                }
            }
        }

        IconButton {
            Layout.alignment: Qt.AlignVCenter
            size: slidersBox.panel.s(26)
            cornerRadius: slidersBox.panel.s(8)
            buttonIcon: row.iconText
            iconFontSize: slidersBox.panel.s(15)
            acceptedButtons: row.allowRightClick ? (Qt.LeftButton | Qt.RightButton) : Qt.LeftButton
            accentColor: ThemeBackend.surface1
            textColor: slidersBox.panel.isBrutal ? (isHoveredOrHighlighted ? ThemeBackend.brutalInk : (row.muted ? ThemeBackend.brutalInkSub : row.baseAccent)) : (isHoveredOrHighlighted ? ThemeBackend.text : (row.muted ? ThemeBackend.overlay0 : row.baseAccent))
            onClicked: row.iconClicked()
            onRightClicked: row.iconRightClicked()
        }

        Item {
            Layout.fillWidth: true
            implicitWidth: sliderItem.implicitWidth
            implicitHeight: sliderItem.implicitHeight

            Loader {
                anchors.fill: parent
                active: Festive.onFor("syspanel")
                sourceComponent: Component {
                    SystemPanelControlGlow {
                        panel: slidersBox.panel
                        tint: row.glowTint
                        active: row.glowActive
                        u: sliderItem.height > 0 ? sliderItem.height / 18 : 1
                        spreadX: 28
                        spreadY: 18
                    }
                }
            }

            Draggable {
                id: sliderItem
                anchors.fill: parent
                implicitHeight: slidersBox.panel.s(18)
                from: 0.0
                to: 100.0
                stepSize: 1.0
                showValueBubble: true
                valueFormatter: function(v) { return Math.round(v); }
                value: row.externalValue
                backgroundColor: Festive.onFor("syspanel") ? Qt.darker(Festive.red, 1.75) : (slidersBox.panel.isBrutal ? "#ffffff" : ThemeBackend.surface1)
                readonly property color activeCol: Festive.onFor("syspanel")
                    ? (row.muted ? row.festiveMutedAccent : row.festiveAccent)
                    : (row.muted ? ThemeBackend.surface2 : row.baseAccent)
                accentColor: activeCol
                gradColor1: activeCol
                gradColor2: row.muted ? activeCol : Qt.lighter(activeCol, 1.05)
                gradColor3: row.muted ? activeCol : Qt.lighter(activeCol, 1.10)
                cornerRadius: slidersBox.panel.s(6)
                handleSize: slidersBox.panel.s(22)

                handleColor: Festive.onFor("syspanel") ? Festive.cream : (row.muted ? ThemeBackend.overlay0 : ThemeBackend.stepSurface(row.baseAccent, 1.15))
                handleHoverColor: Festive.onFor("syspanel") ? Festive.cream : (row.muted ? ThemeBackend.subtext0 : ThemeBackend.stepSurface(row.baseAccent, 1.5))
                handleDragColor: Festive.onFor("syspanel") ? Festive.cream : (row.muted ? ThemeBackend.text : ThemeBackend.stepSurface(row.baseAccent, 1.45))
                handleBorderColor: slidersBox.panel.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(0, 0, 0, 0.2)

                onDragStarted: {
                    syncDelay.stop();
                    row.draggingChanged(true);
                }
                onDragFinished: {
                    if (cmdThrottle.running && cmdThrottle.targetPct >= 0) {
                        cmdThrottle.stop();
                        let pct = cmdThrottle.targetPct;
                        cmdThrottle.targetPct = -1;
                        row.commitValue(pct);
                    }
                    syncDelay.restart();
                }
                onMoved: (val) => {
                    let pct = Math.max(0, Math.min(100, Math.round(val)));
                    sliderItem.value = pct;
                    cmdThrottle.targetPct = pct;
                    if (!cmdThrottle.running) cmdThrottle.start();
                }
            }

            Loader {
                anchors.fill: parent
                active: Festive.onFor("syspanel")
                sourceComponent: Component {
                    SystemPanelSliderChristmasDecor {
                        panel: slidersBox.panel
                        slider: sliderItem
                        stripeColor: row.stripeColor
                        creamColor: Festive.cream
                        muted: row.muted
                        showHolly: row.showHolly
                        seed: row.seed
                    }
                }
            }
        }
    }

    ColumnLayout {
        id: slidersCol
        anchors.fill: parent
        anchors.margins: panel.s(12)
        spacing: panel.s(6)

        SliderRow {
            id: volRow
            iconText: panel.sysMuted || panel.sysVolume === 0 ? "󰖁" : (panel.sysVolume > 50 ? "󰕾" : "󰖀")
            muted: panel.sysMuted
            externalValue: panel.sysVolume
            baseAccent: panel.volColor
            festiveAccent: Festive.green
            stripeColor: Festive.red
            glowTint: panel.sysMuted ? Festive.red : Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
            glowActive: !panel.sysMuted && panel.sysVolume > 0
            showHolly: true
            seed: 71
            throttleMs: 50
            allowRightClick: true
            onDraggingChanged: active => panel.isDraggingVol = active
            onCommitValue: pct => slidersBox.setAudioPct(Audio.defaultSink, pct, panel.sysMuted)
            onIconClicked: if (Audio.defaultSink) Audio.toggleMute(Audio.defaultSink)
            onIconRightClicked: panel.openDialog("audioOutput")
        }

        SliderRow {
            id: micRow
            iconText: panel.sysMicMuted || panel.sysMicVolume === 0 ? "󰍭" : "󰍬"
            muted: panel.sysMicMuted
            externalValue: panel.sysMicVolume
            baseAccent: ThemeBackend.blue
            festiveAccent: Festive.blue
            stripeColor: Festive.green
            glowTint: panel.sysMicMuted ? Festive.red : Festive.blue
            glowActive: !panel.sysMicMuted && panel.sysMicVolume > 0
            showHolly: false
            seed: 83
            throttleMs: 50
            allowRightClick: true
            onDraggingChanged: active => panel.isDraggingMic = active
            onCommitValue: pct => slidersBox.setAudioPct(Audio.defaultSource, pct, panel.sysMicMuted)
            onIconClicked: if (Audio.defaultSource) Audio.toggleMute(Audio.defaultSource)
            onIconRightClicked: panel.openDialog("audioInput")
        }

        SliderRow {
            id: briRow
            iconText: panel.sysBrightness > 66 ? "󰃠" : (panel.sysBrightness > 33 ? "󰃟" : (panel.sysBrightness > 0 ? "󰃞" : "󰃜"))
            muted: panel.sysBrightness <= 0
            externalValue: panel.sysBrightness
            baseAccent: panel.briColor
            festiveAccent: Festive.gold
            stripeColor: Festive.gold
            glowTint: Festive.gold
            glowActive: panel.sysBrightness > 0
            showHolly: false
            seed: 79
            throttleMs: 100
            allowRightClick: false
            onDraggingChanged: active => panel.isDraggingBri = active
            onCommitValue: pct => {
                if (pct > 0) slidersBox.lastNonZeroBri = pct;
                Quickshell.execDetached(["serpantinum-core", "brightness", "set", pct.toString()]);
            }
            onIconClicked: {
                let target = panel.sysBrightness > 0 ? 0 : Math.max(10, slidersBox.lastNonZeroBri);
                if (panel.sysBrightness > 0) slidersBox.lastNonZeroBri = Math.round(panel.sysBrightness);
                Quickshell.execDetached(["serpantinum-core", "brightness", "set", target.toString()]);
            }
        }
    }
}
