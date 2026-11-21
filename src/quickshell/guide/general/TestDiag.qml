import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    anchors { top: true; bottom: true; left: true; right: true }
    WlrLayershell.namespace: "qs-test-diag"
    WlrLayershell.layer: WlrLayer.Overlay
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    Rectangle {
        anchors.fill: parent
        color: "magenta"
        opacity: 0.35
    }
}
