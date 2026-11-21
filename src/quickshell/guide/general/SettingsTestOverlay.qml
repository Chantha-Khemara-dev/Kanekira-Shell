import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../WindowRegistry.js" as Registry
import "../../"

PanelWindow {
    id: overlay

    screen: SettingsTestController.screen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    WlrLayershell.namespace: "qs-settings-test-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: SettingsTestController.kind !== ""

    onVisibleChanged: {
        if (typeof masterWindow === "undefined") return;
        if (visible) {
            masterWindow.settingsTestOverlayActive = true;
        } else {
            masterWindow.settingsTestOverlayActive = false;
            if (popupLoader.item) popupLoader.item.visible = false;
        }
    }

    // Click outside the popup to dismiss just the test overlay; Settings stays open.
    Rectangle {
        x: spec ? spec.rx : 0
        y: spec ? spec.ry : 0
        width: spec ? spec.w : 0
        height: spec ? spec.h : 0
        color: "yellow"
        opacity: 0.35
        z: -3
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton
        onClicked: SettingsTestController.close()
    }

    readonly property var spec: {
        if (typeof masterWindow === "undefined" || SettingsTestController.kind === "") return null;
        return masterWindow.getLayout(SettingsTestController.kind);
    }
    readonly property real popupStageScale: {
        let k = SettingsTestController.kind;
        return (k === "network" || k === "music") ? masterWindow.popupScale : 1.0;
    }

    function componentFor(kind) {
        if (kind === "network") return Qt.resolvedUrl("../../network/NetworkPopup.qml");
        if (kind === "music") return Qt.resolvedUrl("../../media/MusicPopup.qml");
        if (kind === "system") return Qt.resolvedUrl("../../syspanel/SystemPanel.qml");
        return "";
    }

    Item {
        id: popupStage
        x: spec ? Math.round(spec.rx + (spec.w - width) / 2) : 0
        y: spec ? Math.round(spec.ry + (spec.h - height) / 2) : 0
        width: spec ? Math.round(spec.w / popupStageScale) : 0
        height: spec ? Math.round(spec.h / popupStageScale) : 0
        scale: popupStageScale
        transformOrigin: Item.TopLeft

        Loader {
            id: popupLoader
            anchors.fill: parent
            source: overlay.componentFor(SettingsTestController.kind)
            onLoaded: {
                if (item) item.visible = true;
            }
        }
    }
}
