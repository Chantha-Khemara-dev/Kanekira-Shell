//@ pragma UseQApplication
//@ pragma ShellId hypr-transition
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QT_LOGGING_RULES=quickshell.dbus.properties=false;quickshell.dbus.objectmanager.warning=false

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property string targetMode: Quickshell.env("HYPR_TARGET_MODE") || "win11"
    readonly property string bgImagePath: Quickshell.env("HYPR_TRANSITION_BG") || ""
    readonly property bool isWin11: targetMode === "win11"

    readonly property color snapBg0: "#11131a"
    readonly property color snapBg1: "#1c1f2b"
    readonly property color snapFg: "#f4f6fb"
    readonly property color snapSubfg: "#a6adc8"
    readonly property color snapAccent: isWin11 ? "#60cdff" : "#cba6f7"

    readonly property string iconSource: isWin11
        ? "file:///home/kanekira/.config/quickshell/serpantinum/modes/win11/modules/waffle/assets/icons/fluent/start-here.svg"
        : "file:///home/kanekira/.config/quickshell/serpantinum/src/assets/logo.svg"
    readonly property string modeTitle: isWin11 ? "Windows 11" : "Serpantinum"
    readonly property string modeSubtitle: isWin11 ? "Hyprland • Mode 2" : "Hyprland • Mode 1"

    // Choreography states matching iNiR WaffleFamilyTransition
    property bool _phase: false   // false = enter/hold, true = exit
    property real _overlayOpacity: 0.0
    property real _bgScale: 1.03

    property bool expanded: false
    property bool showIcon: false
    property bool showText: false
    property bool showAccent: false

    Component.onCompleted: {
        fadeIn.start()
        bgScaleIn.start()
        Qt.callLater(() => root.expanded = true)
    }

    // Staggered content reveal
    Timer { interval: 140; running: root.expanded && !root._phase; onTriggered: root.showIcon = true }
    Timer { interval: 210; running: root.expanded && !root._phase; onTriggered: root.showText = true }
    Timer { interval: 280; running: root.expanded && !root._phase; onTriggered: root.showAccent = true }

    function beginClose() {
        if (root._phase) return
        root._phase = true
        contentExitDelay.start()
    }

    IpcHandler {
        target: "transition"
        function finish(): void {
            root.beginClose()
        }
    }

    // Entry animations
    NumberAnimation {
        id: fadeIn
        target: root; property: "_overlayOpacity"
        from: 0.0; to: 1.0
        duration: 150
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: bgScaleIn
        target: root; property: "_bgScale"
        from: 1.03; to: 1.0
        duration: 280
        easing.type: Easing.OutCubic
    }

    // Exit choreography: card recedes first, then curtain fades out
    Timer {
        id: contentExitDelay
        interval: 90
        repeat: false
        onTriggered: {
            fadeOut.start()
            bgScaleOut.start()
            quitTimer.start()
        }
    }

    NumberAnimation {
        id: fadeOut
        target: root; property: "_overlayOpacity"
        to: 0.0
        duration: 220
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: bgScaleOut
        target: root; property: "_bgScale"
        to: 1.015
        duration: 220
        easing.type: Easing.OutCubic
    }

    Timer {
        id: quitTimer
        interval: 250
        repeat: false
        onTriggered: Qt.quit()
    }

    // Safety watchdog so overlay can never get stuck
    Timer {
        interval: 4500
        running: true
        repeat: false
        onTriggered: root.beginClose()
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: overlayWindow
            required property var modelData
            screen: modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "hypr-mode-transition"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            Item {
                anchors.fill: parent
                opacity: root._overlayOpacity

                // Base plate
                Rectangle {
                    anchors.fill: parent
                    color: root.snapBg0
                }

                // Blurred desktop curtain
                Image {
                    id: bgImg
                    anchors.fill: parent
                    source: root.bgImagePath ? ("file://" + root.bgImagePath) : ""
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    smooth: true
                    scale: root._bgScale
                    visible: status === Image.Ready

                    layer.enabled: true
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: 1.0
                        blurMax: 64
                        saturation: 0.1
                    }
                }

                // Subtle dark tint over blurred curtain
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0.05, 0.06, 0.09, 0.42)
                }

                // ── Fluent Acrylic Card (iNiR Waffle style) ──
                Rectangle {
                    id: acrylicCard
                    anchors.centerIn: parent
                    width: 268
                    height: 184
                    radius: 18
                    color: Qt.rgba(root.snapBg1.r, root.snapBg1.g, root.snapBg1.b, 0.86)
                    border.width: 1
                    border.color: Qt.rgba(root.snapFg.r, root.snapFg.g, root.snapFg.b, 0.14)

                    opacity: root._phase ? 0 : (root.expanded ? 1 : 0)
                    scale: root._phase ? 0.92 : (root.expanded ? 1 : 0.82)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root._phase ? 180 : 260
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: root._phase
                                ? [0.7, 0.0, 1.0, 0.5, 1.0, 1.0]
                                : [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: root._phase ? 200 : 320
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: root._phase
                                ? [0.7, 0.0, 1.0, 0.5, 1.0, 1.0]
                                : [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
                        }
                    }

                    // Accent shimmer bar at bottom
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.showAccent && !root._phase ? 52 : 0
                        height: 2.5
                        radius: 1.25
                        color: root.snapAccent
                        opacity: root._phase ? 0 : 1

                        Behavior on width {
                            NumberAnimation {
                                duration: root._phase ? 120 : 300
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: [0.0, 0.0, 0.0, 1.0, 1.0, 1.0]
                            }
                        }
                        Behavior on opacity { NumberAnimation { duration: 120 } }
                    }
                }

                // ── Mode SVG Icon ──
                Image {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -24
                    width: 50
                    height: 50
                    source: root.iconSource
                    sourceSize: Qt.size(50, 50)
                    smooth: true
                    opacity: root._phase ? 0 : (root.showIcon ? 1 : 0)
                    scale: root._phase ? 0.9 : (root.showIcon ? 1 : 0.7)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root._phase ? 120 : 240
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: root._phase ? 140 : 300
                            easing.type: Easing.OutBack
                        }
                    }

                    layer.enabled: root.isWin11
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: root.snapAccent
                    }
                }

                // ── Title & Subtitle ──
                Column {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 30
                    spacing: 3
                    opacity: root._phase ? 0 : (root.showText ? 1 : 0)
                    scale: root._phase ? 0.95 : (root.showText ? 1 : 0.92)

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root._phase ? 100 : 220
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: root._phase ? 120 : 260
                            easing.type: Easing.OutCubic
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.modeTitle
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: root.snapFg
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.modeSubtitle
                        font.pixelSize: 12
                        color: root.snapSubfg
                    }
                }
            }
        }
    }
}
