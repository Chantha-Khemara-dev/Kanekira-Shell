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

        PanelWindow {
            id: cornerWin
            required property var modelData

            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "clavis-hot-corner"
            focusable: false

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            mask: Region {
                regions: [
                    Region { item: topRightCorner },
                    Region { item: bottomLeftCorner },
                    Region { item: bottomRightCorner }
                ]
            }

            Item {
                id: topRightCorner
                width: 10
                height: 10
                anchors.top: parent.top
                anchors.right: parent.right
                Timer {
                    id: trDwell
                    interval: 150
                    repeat: false
                    onTriggered: root.fireCorner("top-right", cornerWin.modelData)
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onEntered: trDwell.restart()
                    onExited: trDwell.stop()
                }
            }

            Item {
                id: bottomLeftCorner
                width: 10
                height: 10
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                Timer {
                    id: blDwell
                    interval: 150
                    repeat: false
                    onTriggered: root.fireCorner("bottom-left", cornerWin.modelData)
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onEntered: blDwell.restart()
                    onExited: blDwell.stop()
                }
            }

            Item {
                id: bottomRightCorner
                width: 10
                height: 10
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                Timer {
                    id: brDwell
                    interval: 150
                    repeat: false
                    onTriggered: root.fireCorner("bottom-right", cornerWin.modelData)
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.NoButton
                    onEntered: brDwell.restart()
                    onExited: brDwell.stop()
                }
            }
        }
    }
}
