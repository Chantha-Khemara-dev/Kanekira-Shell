import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"

Item {
    id: root

    readonly property var cornerIds: ["top-right", "bottom-left", "bottom-right"]
    property real lastTriggerMs: 0
    readonly property int cooldownMs: 650

    function fireCorner(cornerId, scr) {
        const now = Date.now();
        if (now - root.lastTriggerMs < root.cooldownMs) return;
        root.lastTriggerMs = now;

        if (cornerId === "top-right") {
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/serp-orbit-toggle.sh"]);
        } else if (cornerId === "bottom-left") {
            LauncherController.toggle(scr);
        } else if (cornerId === "bottom-right") {
            DashboardController.toggle(scr);
        }
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: screenScope
            required property var modelData

            Variants {
                model: root.cornerIds

                PanelWindow {
                    id: cornerWin
                    required property string modelData

                    screen: screenScope.modelData
                    implicitWidth: 10
                    implicitHeight: 10
                    color: "transparent"
                    exclusionMode: ExclusionMode.Ignore
                    WlrLayershell.layer: WlrLayer.Overlay
                    WlrLayershell.namespace: "clavis-hot-corner"
                    focusable: false

                    anchors {
                        top: cornerWin.modelData.startsWith("top-")
                        bottom: cornerWin.modelData.startsWith("bottom-")
                        left: cornerWin.modelData.endsWith("-left")
                        right: cornerWin.modelData.endsWith("-right")
                    }

                    Timer {
                        id: dwellTimer
                        interval: 150
                        repeat: false
                        onTriggered: root.fireCorner(cornerWin.modelData, screenScope.modelData)
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                        onEntered: dwellTimer.restart()
                        onExited: dwellTimer.stop()
                    }
                }
            }
        }
    }
}
