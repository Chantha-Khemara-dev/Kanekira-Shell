import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"

PanelWindow {
    id: settingsOverlay

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { settingsOverlay.brutalCfgRev++; }
        function onSettingsLoaded() { settingsOverlay.brutalCfgRev++; }
        function onRawSettingsChanged() { settingsOverlay.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void settingsOverlay.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalBackdrop: Qt.rgba(0.08, 0.08, 0.09, 0.56)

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

    // Per-region native blur on Niri: without this binding on the host
    // surface, Niri has no region to blur (the layer rule alone only opts
    // the surface in) and Settings renders as a sharp see-through panel
    // with windows behind it bleeding through. Mirrors SettingsWindow/Main.
    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !settingsOverlay.isBrutal && settingsOverlay.visible && guidePopup.width > 0 && guidePopup.height > 0
    property Region nativeBlurRegion: Region {
        item: settingsOverlay.nativeBlurActive ? guidePopup : null
        radius: ThemeBackend.clampedBorderRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && settingsOverlay.nativeBlurActive) ? settingsOverlay.nativeBlurRegion : null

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
        color: settingsOverlay.isBrutal ? settingsOverlay.brutalBackdrop : Qt.rgba(0, 0, 0, 0.45)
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