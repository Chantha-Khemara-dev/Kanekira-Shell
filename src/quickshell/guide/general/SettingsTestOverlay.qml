import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../WindowRegistry.js" as Registry
import "../../reusables/"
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

    readonly property bool isGamepad: SettingsTestController.kind === "gamepad"

    // Click outside the popup to dismiss just the test overlay; Settings stays open.
    Rectangle {
        x: isGamepad ? popupStage.x : (spec ? spec.rx : 0)
        y: isGamepad ? popupStage.y : (spec ? spec.ry : 0)
        width: isGamepad ? popupStage.width : (spec ? spec.w : 0)
        height: isGamepad ? popupStage.height : (spec ? spec.h : 0)
        color: "yellow"
        opacity: 0.35
        z: -3
    }

    // Quick-switch test bar so the new Controller test can be reached from any test popup.
    Rectangle {
        id: testSwitcherBar
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 28
        z: 10
        width: switcherRow.implicitWidth + 16
        height: 44
        radius: 14
        color: ThemeBackend.brutalUi ? ThemeBackend.brutalCream : Qt.alpha(ThemeBackend.base, Math.max(0.82, ThemeBackend.elementOpacity))
        border.width: ThemeBackend.brutalUi ? ThemeBackend.brutalBorderWidth : 1
        border.color: ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.subtleBorder(0.14)
        clip: true

        WallpaperBlur { z: -1; surfaceEnabled: overlay.visible }

        Row {
            id: switcherRow
            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: [
                    { kind: "system",  label: "System",     icon: "󰍜" },
                    { kind: "network", label: "Network",    icon: "󰤨" },
                    { kind: "music",   label: "Music",      icon: "󰎆" },
                    { kind: "gamepad", label: "Controller", icon: "󰊴" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool active: SettingsTestController.kind === modelData.kind
                    width: chipRow.implicitWidth + 20
                    height: 32
                    radius: 10
                    color: ThemeBackend.brutalUi ? (active ? ThemeBackend.mauve : (chipMa.containsMouse ? ThemeBackend.brutalCream : ThemeBackend.brutalCreamAlt))
                        : (active ? Qt.alpha(ThemeBackend.mauve, 0.24)
                        : chipMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.65)
                        : Qt.alpha(ThemeBackend.surface0, 0.5))
                    border.width: ThemeBackend.brutalUi ? ThemeBackend.brutalBorderWidth : 1
                    border.color: ThemeBackend.brutalUi ? ThemeBackend.brutalInk : (active ? ThemeBackend.mauve : ThemeBackend.subtleBorder(0.08))

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 6
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: 14
                            color: ThemeBackend.brutalUi ? (active ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (active ? ThemeBackend.mauve : ThemeBackend.text)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: 12
                            font.bold: active
                            color: ThemeBackend.brutalUi ? (active ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (active ? ThemeBackend.mauve : ThemeBackend.text)
                        }
                    }

                    MouseArea {
                        id: chipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (active) SettingsTestController.close();
                            else SettingsTestController.open(modelData.kind, overlay.screen);
                        }
                    }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        acceptedButtons: Qt.LeftButton
        onClicked: SettingsTestController.close()
    }

    readonly property var spec: {
        if (typeof masterWindow === "undefined" || SettingsTestController.kind === "") return null;
        if (SettingsTestController.kind === "gamepad") return null;
        return masterWindow.getLayout(SettingsTestController.kind);
    }
    readonly property real popupStageScale: {
        let k = SettingsTestController.kind;
        return (k === "network" || k === "music" || k === "gamepad") ? masterWindow.popupScale : 1.0;
    }

    function componentFor(kind) {
        if (kind === "network") return Qt.resolvedUrl("../../network/NetworkPopup.qml");
        if (kind === "music") return Qt.resolvedUrl("../../media/MusicPopup.qml");
        if (kind === "system") return Qt.resolvedUrl("../../syspanel/SystemPanel.qml");
        if (kind === "gamepad") return Qt.resolvedUrl("GamepadTestPopup.qml");
        return "";
    }

    Item {
        id: popupStage
        x: isGamepad ? Math.round((overlay.width - width * popupStageScale) / 2)
            : (spec ? Math.round(spec.rx + (spec.w - width) / 2) : 0)
        y: isGamepad ? Math.round((overlay.height - height * popupStageScale) / 2 - 24)
            : (spec ? Math.round(spec.ry + (spec.h - height) / 2) : 0)
        width: isGamepad ? 440 : (spec ? Math.round(spec.w / popupStageScale) : 0)
        height: isGamepad ? 430 : (spec ? Math.round(spec.h / popupStageScale) : 0)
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
