import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"

PanelWindow {
    id: settingsOverlay

    WlrLayershell.namespace: "serpantinum-settings-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    visible: false

    property string lastTab: ""
    property var windowSwitchHandler: null

    function handleSettings(action, tab) {
        let act = action || "toggle";
        let t = tab || "";

        if (act === "close") {
            settingsOverlay.visible = false;
            return;
        }

        if (!settingsOverlay.visible) {
            settingsOverlay.visible = true;
            if (t !== "") {
                settingsOverlay.lastTab = t;
                guidePopup.gotoTab(t);
            }
            Qt.callLater(function() {
                guidePopup.resetAndPlayIntro();
                guidePopup.forceActiveFocus();
            });
            return;
        }

        if (t !== "" && (act === "open" || t !== settingsOverlay.lastTab)) {
            settingsOverlay.lastTab = t;
            guidePopup.gotoTab(t);
            guidePopup.forceActiveFocus();
        } else if (act === "toggle") {
            settingsOverlay.visible = false;
        } else {
            guidePopup.forceActiveFocus();
        }
    }

    function openAsWindow(tabKey) {
        settingsOverlay.visible = false;
        if (typeof windowSwitchHandler === "function") {
            windowSwitchHandler("open", tabKey || "");
        }
    }

    // Dim backdrop (click outside to close)
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: settingsOverlay.visible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150 } }

        MouseArea {
            anchors.fill: parent
            onClicked: settingsOverlay.visible = false
        }
    }

    Item {
        anchors.centerIn: parent
        width: Math.min(1500, Math.max(820, parent.width - 80))
        height: Math.min(900, Math.max(580, parent.height - 80))

        // Block clicks from passing through to backdrop
        MouseArea {
            anchors.fill: parent
        }

        GuidePopup {
            id: guidePopup
            anchors.fill: parent
            hostWindow: settingsOverlay
            visible: settingsOverlay.visible
        }
    }
}
