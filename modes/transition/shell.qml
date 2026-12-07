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
    readonly property bool isCaelestia: targetMode === "caelestia"
    readonly property bool isEnd4: targetMode === "end4"
    readonly property bool isInir: targetMode === "inir"
    readonly property bool isIris: targetMode === "iris"

    readonly property color snapBg0: "#11131a"
    readonly property color snapAccent: isWin11 ? "#60cdff" : (isCaelestia ? "#b4befe" : (isEnd4 ? "#f5c2e7" : (isInir ? "#a6e3a1" : (isIris ? "#89dceb" : "#cba6f7"))))

    readonly property string iconSource: isWin11
        ? Quickshell.shellPath("../win11/modules/waffle/assets/icons/fluent/start-here.svg")
        : (isCaelestia
            ? Quickshell.shellPath("../mode-switcher/assets/caelestia-logo.svg")
            : (isEnd4
                ? Quickshell.shellPath("../mode-switcher/assets/end4-logo.svg")
                : (isInir
                    ? Quickshell.shellPath("../mode-switcher/assets/inir-logo.svg")
                    : (isIris
                        ? Quickshell.shellPath("../mode-switcher/assets/iris-logo.svg")
                        : Quickshell.shellPath("../../src/assets/logo.svg")))))
    readonly property string modeTitle: isWin11 ? "Windows 11" : (isCaelestia ? "Caelestia" : (isEnd4 ? "End-4 pC" : (isInir ? "iNiR" : (isIris ? "iRiS" : "Serpantinum"))))

    // The Serpantinum logo has more padding inside its SVG, so it gets a bigger box
    readonly property int iconSize: isWin11 ? 88 : (isCaelestia ? 92 : (isEnd4 || isInir || isIris ? 92 : 108))

    // ── Animated state ──
    // The curtain starts as an exact copy of the screen (the grim snapshot), so it
    // can appear instantly and then *melt* into blur — no visible pop on entry.
    property bool _closing: false
    property real _overlayOpacity: 0.0
    property real _blur: 0.15
    property real _tint: 0.0
    property real _bgScale: 1.0
    property real _iconOpacity: 0.0
    property real _iconScale: 0.82
    property real _glowPulse: 0.0   // 0..1, breathing factor for the glow

    Component.onCompleted: enterAnim.start()

    function beginClose() {
        if (root._closing) return
        root._closing = true
        enterAnim.stop()
        exitAnim.start()
    }

    IpcHandler {
        target: "transition"
        function finish(): void {
            root.beginClose()
        }
    }

    // ── Entry: snapshot fades in fast, then blurs/darkens; icon settles in ──
    ParallelAnimation {
        id: enterAnim
        NumberAnimation { target: root; property: "_overlayOpacity"; to: 1.0; duration: 140; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "_blur"; to: 1.0; duration: 520; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "_tint"; to: 1.0; duration: 520; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "_bgScale"; from: 1.0; to: 1.04; duration: 900; easing.type: Easing.OutQuint }
        SequentialAnimation {
            PauseAnimation { duration: 120 }
            ParallelAnimation {
                NumberAnimation { target: root; property: "_iconOpacity"; to: 1.0; duration: 380; easing.type: Easing.OutCubic }
                NumberAnimation { target: root; property: "_iconScale"; to: 1.0; duration: 620; easing.type: Easing.OutQuint }
            }
        }
    }

    // ── Exit: icon gently zooms through, then the curtain dissolves ──
    SequentialAnimation {
        id: exitAnim
        ParallelAnimation {
            NumberAnimation { target: root; property: "_iconOpacity"; to: 0.0; duration: 260; easing.type: Easing.InOutCubic }
            NumberAnimation { target: root; property: "_iconScale"; to: 1.12; duration: 320; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                PauseAnimation { duration: 120 }
                ParallelAnimation {
                    NumberAnimation { target: root; property: "_overlayOpacity"; to: 0.0; duration: 380; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: root; property: "_bgScale"; to: 1.08; duration: 380; easing.type: Easing.InOutCubic }
                }
            }
        }
        ScriptAction { script: Qt.quit() }
    }

    // Slow breathing glow (drives a factor, so it never jumps when the icon fades)
    SequentialAnimation {
        running: !root._closing
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "_glowPulse"; to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "_glowPulse"; to: 0.0; duration: 1100; easing.type: Easing.InOutSine }
    }

    // Safety watchdog so overlay can never get stuck
    Timer {
        interval: 10000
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

                // Base plate (only visible if the snapshot failed)
                Rectangle {
                    anchors.fill: parent
                    color: root.snapBg0
                }

                // Desktop snapshot that melts into blur (downscaled FBO keeps iGPU locked at 60fps while the new shell boots)
                Image {
                    id: bgImg
                    anchors.fill: parent
                    source: root.bgImagePath ? ("file://" + root.bgImagePath) : ""
                    fillMode: Image.PreserveAspectCrop
                    cache: false
                    smooth: true
                    asynchronous: false
                    scale: root._bgScale
                    visible: status === Image.Ready

                    layer.enabled: true
                    layer.smooth: true
                    layer.textureSize: Qt.size(Math.max(1, Math.min(width, 640)), Math.max(1, Math.min(height, 360)))
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blur: root._blur
                        blurMax: 32
                        saturation: 1.0 - 0.8 * root._blur
                    }
                }

                // Dark tint, eased in together with the blur
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0.05, 0.06, 0.09, 0.42 * root._tint)
                }

                // ── Logo + Target Mode Indicator ──
                Column {
                    id: centerStage
                    anchors.centerIn: parent
                    spacing: 14
                    opacity: root._iconOpacity
                    scale: root._iconScale

                    Item {
                        id: iconStage
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: root.iconSize + 52
                        height: root.iconSize + 52

                        // Glow that follows the icon's own shape (blurred, accent-coloured copy)
                        Image {
                            id: glowIcon
                            anchors.centerIn: parent
                            width: root.iconSize
                            height: root.iconSize
                            source: root.iconSource
                            sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                            smooth: true
                            scale: 1.06 + 0.04 * root._glowPulse
                            opacity: 0.3 + 0.3 * root._glowPulse
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: root.snapAccent
                                blurEnabled: true
                                blur: 1.0
                                blurMax: 32
                                brightness: 0.1
                            }
                        }

                        Image {
                            anchors.centerIn: parent
                            width: root.iconSize
                            height: root.iconSize
                            source: root.iconSource
                            sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
                            smooth: true
                            mipmap: true
                            layer.enabled: !root.isWin11
                            layer.effect: MultiEffect {
                                brightness: 1.0
                                colorization: 1.0
                                colorizationColor: root.snapAccent
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.modeTitle
                        color: "#f5f7ff"
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                        renderType: Text.NativeRendering
                    }
                }
            }
        }
    }
}
