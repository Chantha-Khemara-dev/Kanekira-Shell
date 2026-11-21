import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import "../"
import "../reusables"

Rectangle {
    id: slidersBox
    required property var panel

    property alias volumeSlider: volSliderItem
    property alias brightnessSlider: briSliderItem
    property alias micSlider: micSliderItem

    Timer {
        id: volSyncDelay
        interval: 800
        repeat: false
        onTriggered: panel.isDraggingVol = false
    }

    Timer {
        id: micSyncDelay
        interval: 800
        repeat: false
        onTriggered: panel.isDraggingMic = false
    }

    Timer {
        id: briSyncDelay
        interval: 800
        repeat: false
        onTriggered: panel.isDraggingBri = false
    }

    Timer {
        id: volCmdThrottle
        interval: 50
        property int targetPct: -1
        onTriggered: {
            if (targetPct >= 0) {
                if (targetPct > 0 && panel.sysMuted && Audio.defaultSink && Audio.defaultSink.audio && Audio.defaultSink.audio.muted) {
                    Audio.toggleMute(Audio.defaultSink);
                }
                if (Audio.defaultSink) Audio.setVolume(Audio.defaultSink, targetPct);
                targetPct = -1;
            }
        }
    }

    Timer {
        id: micCmdThrottle
        interval: 50
        property int targetPct: -1
        onTriggered: {
            if (targetPct >= 0) {
                if (targetPct > 0 && panel.sysMicMuted && Audio.defaultSource && Audio.defaultSource.audio && Audio.defaultSource.audio.muted) {
                    Audio.toggleMute(Audio.defaultSource);
                }
                if (Audio.defaultSource) Audio.setVolume(Audio.defaultSource, targetPct);
                targetPct = -1;
            }
        }
    }

    Timer {
        id: briCmdThrottle
        interval: 100
        property int targetPct: -1
        onTriggered: {
            if (targetPct >= 0) {
                Quickshell.execDetached(["serpantinum-core", "brightness", "set", targetPct.toString()]);
                targetPct = -1;
            }
        }
    }

    component PillSliderItem: RowLayout {
        id: psRoot
        Layout.fillWidth: true
        Layout.preferredHeight: panel.s(32)
        spacing: panel.s(6)

        property real value: 50
        property real dragValue: 50
        property bool isLocalDragging: false
        property bool muted: false
        property string icon: "󰕾"
        property color fillColor: ThemeBackend.blue
        property string label: ""

        signal moved(real pct)
        signal dragStarted()
        signal dragFinished()
        signal iconClicked()
        signal iconRightClicked()

        readonly property real displayValue: isLocalDragging ? dragValue : value
        readonly property real fraction: Math.max(0.0, Math.min(1.0, displayValue / 100.0))

        Item {
            id: trackWrap
            Layout.fillWidth: true
            Layout.preferredHeight: panel.s(30)

            readonly property real trackH: panel.s(22)
            readonly property real handleW: panel.s(3.5)
            readonly property real handleGap: panel.s(3)
            readonly property real splitX: Math.max(panel.s(8), Math.min(width - panel.s(8), psRoot.fraction * width))

            // Left filled M3 bar
            Rectangle {
                x: 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, trackWrap.splitX - trackWrap.handleW / 2 - trackWrap.handleGap)
                height: trackWrap.trackH
                radius: panel.s(7)
                color: psRoot.muted ? ThemeBackend.surface2 : psRoot.fillColor
                Behavior on color { enabled: panel.visible; ColorAnimation { duration: 150 } }
            }

            // Crisp vertical pill thumb indicator
            Rectangle {
                x: trackWrap.splitX - width / 2
                anchors.verticalCenter: parent.verticalCenter
                width: trackWrap.handleW
                height: panel.s(28)
                radius: width / 2
                color: psRoot.muted ? ThemeBackend.overlay1 : ThemeBackend.text
            }

            // Right unfilled track
            Rectangle {
                x: trackWrap.splitX + trackWrap.handleW / 2 + trackWrap.handleGap
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - x)
                height: trackWrap.trackH
                radius: panel.s(7)
                color: ThemeBackend.surface1
            }

            // Floating percentage badge while dragging or hovered
            Rectangle {
                visible: sliderMa.pressed || sliderMa.containsMouse
                x: Math.max(0, Math.min(parent.width - width, trackWrap.splitX - width / 2))
                y: -height - panel.s(4)
                width: pctTxt.implicitWidth + panel.s(10)
                height: pctTxt.implicitHeight + panel.s(4)
                radius: panel.s(6)
                color: ThemeBackend.crust
                border.width: 1
                border.color: ThemeBackend.surface2
                z: 20

                Text {
                    id: pctTxt
                    anchors.centerIn: parent
                    text: Math.round(psRoot.displayValue) + "%"
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: panel.s(9)
                    color: ThemeBackend.text
                }
            }

            MouseArea {
                id: sliderMa
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.PointingHandCursor

                function emitValueFromX(mx) {
                    let pct = Math.max(0, Math.min(100, Math.round((mx / Math.max(1, width)) * 100)));
                    psRoot.dragValue = pct;
                    psRoot.moved(pct);
                }

                onPressed: (mouse) => {
                    mouse.accepted = true;
                    psRoot.isLocalDragging = true;
                    psRoot.dragValue = psRoot.value;
                    psRoot.dragStarted();
                    emitValueFromX(mouse.x);
                }
                onPositionChanged: (mouse) => {
                    if (pressed) emitValueFromX(mouse.x);
                }
                onReleased: {
                    psRoot.isLocalDragging = false;
                    psRoot.dragFinished();
                }
                onCanceled: {
                    psRoot.isLocalDragging = false;
                    psRoot.dragFinished();
                }
                onWheel: (wheel) => {
                    let delta = wheel.angleDelta.y > 0 ? 5 : -5;
                    let pct = Math.max(0, Math.min(100, Math.round(psRoot.displayValue + delta)));
                    psRoot.isLocalDragging = true;
                    psRoot.dragValue = pct;
                    psRoot.dragStarted();
                    psRoot.moved(pct);
                    psRoot.dragFinished();
                    psRoot.isLocalDragging = false;
                }
            }
        }

        // Right-side icon button
        Rectangle {
            Layout.preferredWidth: panel.s(24)
            Layout.preferredHeight: panel.s(24)
            Layout.alignment: Qt.AlignVCenter
            radius: panel.s(8)
            color: iconMa.containsMouse ? ThemeBackend.surface1 : "transparent"

            Text {
                anchors.centerIn: parent
                text: psRoot.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: panel.s(14)
                color: psRoot.muted ? ThemeBackend.overlay0 : (iconMa.containsMouse ? ThemeBackend.blue : ThemeBackend.subtext1)
            }

            MouseArea {
                id: iconMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) psRoot.iconRightClicked();
                    else psRoot.iconClicked();
                }
            }
        }
    }

    Layout.fillWidth: true
    Layout.preferredHeight: panel.s(42)
    Layout.maximumHeight: panel.s(42)
    radius: panel.boxRadius
    color: slidersGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))
    opacity: panel.introSliders
    transform: Translate {
        x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introSliders)
    }

    GlassFill {
        id: slidersGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.3
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: panel.s(10)
        anchors.rightMargin: panel.s(8)
        spacing: panel.s(8)

        // Brightness slider
        PillSliderItem {
            id: briSliderItem
            label: "Brightness"
            value: panel.sysBrightness
            fillColor: ThemeBackend.blue
            icon: panel.sysBrightness > 66 ? "󰃠" : (panel.sysBrightness > 33 ? "󰃟" : "󰃞")
            onDragStarted: {
                briSyncDelay.stop();
                panel.isDraggingBri = true;
            }
            onMoved: (pct) => {
                panel.sysBrightness = pct;
                briCmdThrottle.targetPct = pct;
                if (!briCmdThrottle.running) briCmdThrottle.start();
            }
            onDragFinished: {
                if (briCmdThrottle.targetPct >= 0) {
                    briCmdThrottle.stop();
                    Quickshell.execDetached(["serpantinum-core", "brightness", "set", briCmdThrottle.targetPct.toString()]);
                    briCmdThrottle.targetPct = -1;
                }
                briSyncDelay.restart();
            }
            onIconClicked: {
                let target = panel.sysBrightness > 20 ? 15 : 80;
                panel.sysBrightness = target;
                Quickshell.execDetached(["serpantinum-core", "brightness", "set", target.toString()]);
            }
            onIconRightClicked: panel.openDialog("nightLight")
        }

        // Volume slider
        PillSliderItem {
            id: volSliderItem
            label: "Volume"
            value: panel.sysVolume
            muted: panel.sysMuted
            fillColor: ThemeBackend.blue
            icon: panel.sysMuted || panel.sysVolume === 0 ? "󰖁" : (panel.sysVolume > 50 ? "󰕾" : "󰖀")
            onDragStarted: {
                volSyncDelay.stop();
                panel.isDraggingVol = true;
            }
            onMoved: (pct) => {
                volCmdThrottle.targetPct = pct;
                if (!volCmdThrottle.running) volCmdThrottle.start();
            }
            onDragFinished: {
                if (volCmdThrottle.running && volCmdThrottle.targetPct >= 0) {
                    volCmdThrottle.stop();
                    if (volCmdThrottle.targetPct > 0 && panel.sysMuted && Audio.defaultSink && Audio.defaultSink.audio && Audio.defaultSink.audio.muted) {
                        Audio.toggleMute(Audio.defaultSink);
                    }
                    if (Audio.defaultSink) Audio.setVolume(Audio.defaultSink, volCmdThrottle.targetPct);
                    volCmdThrottle.targetPct = -1;
                }
                volSyncDelay.restart();
            }
            onIconClicked: {
                if (Audio.defaultSink) Audio.toggleMute(Audio.defaultSink);
            }
            onIconRightClicked: panel.openDialog("audioOutput")
        }

        // Microphone slider
        PillSliderItem {
            id: micSliderItem
            label: "Mic"
            value: panel.sysMicVolume
            muted: panel.sysMicMuted
            fillColor: ThemeBackend.blue
            icon: panel.sysMicMuted || panel.sysMicVolume === 0 ? "󰍭" : "󰍬"
            onDragStarted: {
                micSyncDelay.stop();
                panel.isDraggingMic = true;
            }
            onMoved: (pct) => {
                micCmdThrottle.targetPct = pct;
                if (!micCmdThrottle.running) micCmdThrottle.start();
            }
            onDragFinished: {
                if (micCmdThrottle.running && micCmdThrottle.targetPct >= 0) {
                    micCmdThrottle.stop();
                    if (micCmdThrottle.targetPct > 0 && panel.sysMicMuted && Audio.defaultSource && Audio.defaultSource.audio && Audio.defaultSource.audio.muted) {
                        Audio.toggleMute(Audio.defaultSource);
                    }
                    if (Audio.defaultSource) Audio.setVolume(Audio.defaultSource, micCmdThrottle.targetPct);
                    micCmdThrottle.targetPct = -1;
                }
                micSyncDelay.restart();
            }
            onIconClicked: {
                if (Audio.defaultSource) Audio.toggleMute(Audio.defaultSource);
            }
            onIconRightClicked: panel.openDialog("audioInput")
        }
    }
}
