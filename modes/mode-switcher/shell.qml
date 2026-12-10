//@ pragma ShellId hypr-mode-switcher
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QT_LOGGING_RULES=quickshell.dbus.properties=false;qt.qpa.wayland.textinput.warning=false

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property string homeDir: Quickshell.env("HOME")

    property string currentMode: Quickshell.env("HYPR_CURRENT_MODE") || "serpantinum"
    readonly property bool availKnown: (Quickshell.env("HYPR_AVAILABLE_MODES") || "") !== ""
    readonly property var availableModes: availKnown ? Quickshell.env("HYPR_AVAILABLE_MODES").split(",") : []
    property int selectedIndex: modeIndex(currentMode)
    property bool _open: false
    property bool _closing: false
    property string fontMain: "Adwaita Sans"

    readonly property var modesModel: [
        {
            id: "serpantinum",
            name: "Serpantinum",
            accent: "#cba6f7",
            logoSize: 90,
            tintLogo: true,
            logo: Quickshell.shellPath("../../src/assets/logo.svg")
        },
        {
            id: "win11",
            name: "Windows 11",
            accent: "#60cdff",
            logoSize: 68,
            tintLogo: false,
            logo: Quickshell.shellPath("../win11/modules/waffle/assets/icons/fluent/start-here.svg")
        },
        {
            id: "caelestia",
            name: "Caelestia",
            accent: "#b4befe",
            logoSize: 76,
            tintLogo: true,
            logo: Quickshell.shellPath("assets/caelestia-logo.svg")
        },
        {
            id: "inir",
            name: "iNiR",
            accent: "#a6e3a1",
            logoSize: 76,
            tintLogo: true,
            logo: Quickshell.shellPath("assets/inir-logo.svg")
        },
        {
            id: "iris",
            name: "iRiS",
            accent: "#89dceb",
            logoSize: 76,
            tintLogo: true,
            logo: Quickshell.shellPath("assets/iris-logo.svg")
        }
    ]

    function modeIndex(m) {
        if (m === "win11") return 1
        if (m === "caelestia") return 2
        if (m === "inir") return 3
        if (m === "iris") return 4
        return 0
    }

    function closeAndQuit() {
        if (_closing) return
        _closing = true
        _open = false
        quitTimer.restart()
    }

    function pickMode(modeId) {
        if (_closing) return
        if (root.availKnown && root.availableModes.indexOf(modeId) < 0) return
        if (modeId === root.currentMode) {
            closeAndQuit()
            return
        }
        _closing = true
        _open = false
        // Resolve from this config's location, not ~/.local/bin: manual/zip
        // installs may not have the symlink, which made every pick a no-op.
        const togglePath = Quickshell.shellPath("../../scripts/bin/hypr-mode-toggle.sh")
        Quickshell.execDetached([togglePath, modeId])
        switchQuitTimer.restart()
    }

    Timer {
        id: quitTimer
        interval: 140
        repeat: false
        onTriggered: Qt.quit()
    }

    Timer {
        id: switchQuitTimer
        interval: 90
        repeat: false
        onTriggered: Qt.quit()
    }

    FileView {
        id: activeModeReader
        path: root.homeDir + "/.config/serpantinum/active-mode"
        printErrors: false
        onLoaded: {
            if (Quickshell.env("HYPR_CURRENT_MODE")) return
            const m = text().trim()
            if (m === "serpantinum" || m === "win11" || m === "caelestia" || m === "inir" || m === "iris") {
                root.currentMode = m
                root.selectedIndex = root.modeIndex(m)
            }
        }
    }

    Component.onCompleted: _open = true

    PanelWindow {
        id: win

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "hypr-mode-switcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: true

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
                    root.closeAndQuit()
                    event.accepted = true
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_A || event.key === Qt.Key_H) {
                    const n = root.modesModel.length
                    root.selectedIndex = (root.selectedIndex + n - 1) % n
                    event.accepted = true
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_D || event.key === Qt.Key_L || event.key === Qt.Key_Tab) {
                    root.selectedIndex = (root.selectedIndex + 1) % root.modesModel.length
                    event.accepted = true
                } else if (event.key === Qt.Key_1) {
                    root.pickMode("serpantinum")
                    event.accepted = true
                } else if (event.key === Qt.Key_2) {
                    root.pickMode("win11")
                    event.accepted = true
                } else if (event.key === Qt.Key_3) {
                    root.pickMode("caelestia")
                    event.accepted = true
                } else if (event.key === Qt.Key_4) {
                    root.pickMode("inir")
                    event.accepted = true
                } else if (event.key === Qt.Key_5) {
                    root.pickMode("iris")
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    root.pickMode(root.modesModel[root.selectedIndex].id)
                    event.accepted = true
                }
            }

            // Dark smoked-glass scrim over Niri blur (click anywhere outside icons to close)
            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.02, 0.025, 0.045, 0.62)
                opacity: root._open ? 1.0 : 0.0
                Behavior on opacity {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.closeAndQuit()
                }
            }

            // Centered 6 pure floating Icon + Name items (no card boxes/backgrounds)
            Row {
                anchors.centerIn: parent
                spacing: 18
                opacity: root._open ? 1.0 : 0.0
                scale: root._open ? 1.0 : 0.94

                Behavior on opacity {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
                Behavior on scale {
                    NumberAnimation { duration: 200; easing.type: Easing.OutBack }
                }

                Repeater {
                    model: root.modesModel

                    Item {
                        id: cardSlot

                        required property var modelData
                        required property int index

                        readonly property bool isSelected: root.selectedIndex === index
                        readonly property bool isActive: root.currentMode === modelData.id
                        readonly property bool isHovered: cardMouse.containsMouse
                        readonly property bool isAvailable: !root.availKnown || root.availableModes.indexOf(modelData.id) >= 0
                        readonly property bool highlighted: isSelected || isHovered

                        width: 132
                        height: 156

                        scale: highlighted ? 1.12 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                        }

                        Column {
                            anchors.centerIn: parent
                            spacing: 12
                            opacity: cardSlot.isAvailable ? 1.0 : 0.30
                            Behavior on opacity { NumberAnimation { duration: 160 } }

                            Item {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 104
                                height: 104

                                // Soft icon-shaped accent glow
                                Image {
                                    anchors.centerIn: parent
                                    width: cardSlot.modelData.logoSize
                                    height: cardSlot.modelData.logoSize
                                    sourceSize: Qt.size(160, 160)
                                    fillMode: Image.PreserveAspectFit
                                    source: cardSlot.modelData.logo
                                    smooth: true
                                    opacity: cardSlot.highlighted ? 0.55 : (cardSlot.isActive ? 0.32 : 0.16)
                                    Behavior on opacity { NumberAnimation { duration: 160 } }
                                    layer.enabled: true
                                    layer.effect: MultiEffect {
                                        brightness: 1.0
                                        colorization: 1.0
                                        colorizationColor: cardSlot.modelData.accent
                                        blurEnabled: true
                                        blur: 1.0
                                        blurMax: 32
                                    }
                                }

                                // Crisp foreground icon
                                Image {
                                    anchors.centerIn: parent
                                    width: cardSlot.modelData.logoSize
                                    height: cardSlot.modelData.logoSize
                                    sourceSize: Qt.size(160, 160)
                                    fillMode: Image.PreserveAspectFit
                                    source: cardSlot.modelData.logo
                                    smooth: true
                                    mipmap: true
                                    antialiasing: true
                                    opacity: cardSlot.highlighted || cardSlot.isActive ? 1.0 : 0.78
                                    Behavior on opacity { NumberAnimation { duration: 150 } }
                                    layer.enabled: cardSlot.modelData.tintLogo
                                    layer.effect: MultiEffect {
                                        brightness: 1.0
                                        colorization: 1.0
                                        colorizationColor: cardSlot.modelData.accent
                                    }
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: cardSlot.modelData.name
                                font.family: root.fontMain
                                font.pixelSize: 16
                                font.weight: Font.DemiBold
                                color: "#f5f7ff"
                                opacity: cardSlot.highlighted || cardSlot.isActive ? 1.0 : 0.78
                                renderType: Text.NativeRendering
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    shadowEnabled: true
                                    shadowColor: Qt.rgba(0, 0, 0, 0.75)
                                    shadowBlur: 0.4
                                    shadowVerticalOffset: 2
                                }
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = cardSlot.index
                            // Pick on press, not release: a release that drifts
                            // outside the card used to swallow the click entirely.
                            onPressed: root.pickMode(cardSlot.modelData.id)
                        }
                    }
                }
            }
        }
    }
}
