pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property Brightness.Monitor monitor
    required property ScreenState screenState

    required property real volume
    required property bool muted
    required property real sourceVolume
    required property bool sourceMuted
    required property real brightness

    implicitWidth: layout.implicitWidth + Tokens.padding.large + layout.anchors.horizontalCenterOffset * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    property bool appsShown
    // playback streams only (Quickshell reports isSink for these too, so go by media class)
    readonly property list<PwNode> appStreams: Audio.streams.filter(s => s.properties["media.class"] === "Stream/Output/Audio")
    // the drawer background covers the mixer with its own blob, only as tall as the volume part (drawers/ContentWindow.qml)
    readonly property real mixerWidth: apps.visible ? apps.width + layout.spacing : 0
    readonly property real mixerHeight: apps.height + Tokens.padding.large * 2

    RowLayout {
        id: layout

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: CUtils.clamp(Tokens.padding.large - Config.border.thickness, 0, Tokens.padding.large) / 2
        spacing: Tokens.spacing.medium

        RowLayout {
            id: apps

            visible: root.appsShown && root.appStreams.length > 0
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spacing.medium

            Repeater {
                // one slider per app name: browsers and games often open several streams
                model: ScriptModel {
                    values: [...new Set(root.appStreams.map(s => Audio.getStreamName(s)))]
                }

                ColumnLayout {
                    id: app

                    required property string modelData
                    readonly property list<PwNode> streams: root.appStreams.filter(s => Audio.getStreamName(s) === modelData)
                    readonly property bool muted: streams.every(s => s.audio?.muted)
                    readonly property real volume: streams[0]?.audio?.volume ?? 0
                    // desktop entry name ("Zen Browser"), not the stream's application.name ("Zen")
                    readonly property string label: DesktopEntries.heuristicLookup(modelData)?.name || modelData

                    function setVolume(v: real): void {
                        for (const s of streams)
                            Audio.setStreamVolume(s, v);
                    }

                    spacing: Tokens.spacing.small

                    HoverHandler {
                        id: appHover
                    }

                    QQC.ToolTip {
                        visible: appHover.hovered
                        delay: 300
                        x: -implicitWidth - app.Tokens.spacing.small
                        y: (parent.height - implicitHeight) / 2
                        padding: app.Tokens.padding.small

                        contentItem: StyledText {
                            text: app.label
                            color: Colours.palette.m3inverseOnSurface
                            font: Tokens.font.body.small
                        }

                        background: StyledRect {
                            color: Colours.palette.m3inverseSurface
                            radius: Tokens.rounding.small
                        }
                    }

                    CustomMouseArea {
                        function onWheel(event: WheelEvent) {
                            const step = GlobalConfig.services.audioIncrement;
                            app.setVolume(app.volume + (event.angleDelta.y > 0 ? step : -step));
                        }

                        implicitWidth: Tokens.sizes.osd.sliderWidth
                        implicitHeight: Tokens.sizes.osd.sliderHeight

                        OsdSlider {
                            anchors.fill: parent

                            icon: Icons.getVolumeIcon(value, app.muted)
                            sourceValue: app.volume
                            to: GlobalConfig.services.maxVolume
                            onApplyValue: v => app.setVolume(v)
                        }
                    }

                    MouseArea {
                        implicitWidth: Tokens.sizes.osd.sliderWidth
                        implicitHeight: implicitWidth
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const mute = !app.muted;
                            for (const s of app.streams)
                                Audio.setStreamMuted(s, mute);
                        }

                        IconImage {
                            anchors.centerIn: parent
                            implicitSize: parent.width * 0.8
                            asynchronous: true
                            source: Icons.getAppIcon(app.modelData, "audio-x-generic")
                            opacity: app.muted ? 0.4 : 1
                        }
                    }
                }
            }
        }

        ColumnLayout {
        spacing: Tokens.spacing.medium

        // Speaker volume
        CustomMouseArea {
            function onWheel(event: WheelEvent) {
                if (event.angleDelta.y > 0)
                    Audio.incrementVolume();
                else if (event.angleDelta.y < 0)
                    Audio.decrementVolume();
            }

            implicitWidth: Tokens.sizes.osd.sliderWidth
            implicitHeight: Tokens.sizes.osd.sliderHeight

            OsdSlider {
                anchors.fill: parent

                icon: Icons.getVolumeIcon(value, root.muted)
                sourceValue: root.volume
                to: GlobalConfig.services.maxVolume
                onApplyValue: v => Audio.setVolume(v)
            }
        }

        IconButton {
            Layout.alignment: Qt.AlignHCenter
            visible: root.appStreams.length > 0
            isRound: true
            type: IconButton.Text
            icon: root.appsShown ? "chevron_right" : "chevron_left"
            font: Tokens.font.icon.builders.small.weight(Font.Bold).build()
            onClicked: root.appsShown = !root.appsShown
        }

        // Microphone volume
        WrappedLoader {
            shouldBeActive: Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !root.screenState.session)

            sourceComponent: CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    if (event.angleDelta.y > 0)
                        Audio.incrementSourceVolume();
                    else if (event.angleDelta.y < 0)
                        Audio.decrementSourceVolume();
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                OsdSlider {
                    anchors.fill: parent

                    icon: Icons.getMicVolumeIcon(value, root.sourceMuted)
                    sourceValue: root.sourceVolume
                    to: GlobalConfig.services.maxVolume
                    onApplyValue: v => Audio.setSourceVolume(v)
                }
            }
        }

        // Brightness
        WrappedLoader {
            shouldBeActive: Config.osd.enableBrightness

            sourceComponent: CustomMouseArea {
                function onWheel(event: WheelEvent) {
                    const monitor = root.monitor;
                    if (!monitor)
                        return;
                    if (event.angleDelta.y > 0)
                        monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
                    else if (event.angleDelta.y < 0)
                        monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
                }

                implicitWidth: Tokens.sizes.osd.sliderWidth
                implicitHeight: Tokens.sizes.osd.sliderHeight

                OsdSlider {
                    anchors.fill: parent

                    icon: `brightness_${(Math.round(value * 6) + 1)}`
                    sourceValue: root.brightness
                    onApplyValue: v => root.monitor?.setBrightness(v)
                }
            }
        }
        }
    }

    component OsdSlider: FilledSlider {
        id: osdSlider

        property real sourceValue: 0
        property real pendingVal: -1
        property real lastSentVal: -1

        signal applyValue(v: real)

        function sendNow(v: real): void {
            lastSentVal = v;
            pendingVal = -1;
            applyValue(v);
        }

        value: sourceValue

        Binding {
            target: osdSlider
            property: "value"
            value: osdSlider.sourceValue
            when: !osdSlider.pressed && !settleTimer.running
        }

        Timer {
            id: throttleTimer

            interval: 75
            repeat: false
            onTriggered: {
                if (osdSlider.pendingVal >= 0 && Math.abs(osdSlider.pendingVal - osdSlider.lastSentVal) >= 0.005) {
                    osdSlider.sendNow(osdSlider.pendingVal);
                    throttleTimer.restart();
                }
            }
        }

        Timer {
            id: settleTimer

            interval: 250
            repeat: false
        }

        onMoved: {
            const v = Math.round(value * 100) / 100;
            if (!throttleTimer.running) {
                if (Math.abs(v - lastSentVal) >= 0.005) {
                    sendNow(v);
                    throttleTimer.restart();
                }
            } else {
                pendingVal = v;
            }
        }

        onPressedChanged: {
            if (!pressed) {
                throttleTimer.stop();
                const finalV = Math.round(value * 100) / 100;
                if (Math.abs(finalV - lastSentVal) >= 0.005)
                    sendNow(finalV);
                pendingVal = -1;
                settleTimer.restart();
            }
        }
    }

    component WrappedLoader: Loader {
        required property bool shouldBeActive

        asynchronous: true
        Layout.preferredHeight: shouldBeActive ? Tokens.sizes.osd.sliderHeight : 0
        opacity: shouldBeActive ? 1 : 0
        active: opacity > 0
        visible: active

        Behavior on Layout.preferredHeight {
            Anim {
                type: Anim.Emphasized
            }
        }

        Behavior on opacity {
            Anim {
                type: Anim.DefaultEffects
            }
        }
    }
}
