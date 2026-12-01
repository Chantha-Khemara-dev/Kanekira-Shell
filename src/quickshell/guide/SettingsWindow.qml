import QtQuick
import QtQuick.Window
import Quickshell
import "../"

FloatingWindow {
    id: settingsWin

    title: "Serpantinum Settings"
    implicitWidth: Scaler.s(1120)
    implicitHeight: Scaler.s(740)
    minimumSize: Qt.size(Scaler.s(720), Scaler.s(520))
    surfaceFormat: ({ opaque: false })
    color: "transparent"
    visible: false

    property string lastTab: ""

    onClosed: settingsWin.visible = false

    function focusNativeWindow() {
        if (typeof Compositor !== "undefined" && Compositor.name === "niri") {
            Quickshell.execDetached([
                "bash", "-c",
                "id=$(niri msg -j windows 2>/dev/null | python3 -c 'import sys,json; ws=json.load(sys.stdin); print(next((str(w[\"id\"]) for w in ws if w.get(\"title\")==\"Serpantinum Settings\"), \"\"))'); [ -n \"$id\" ] && niri msg action focus-window --id \"$id\" >/dev/null 2>&1 || true"
            ]);
        } else if (typeof Compositor !== "undefined" && Compositor.name === "hyprland") {
            Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "title:^Serpantinum Settings$"]);
        }
    }

    function handleSettings(action, tab) {
        let act = action || "toggle";
        let t = tab || "";

        if (act === "close") {
            settingsWin.visible = false;
            return;
        }

        if (!settingsWin.visible) {
            settingsWin.visible = true;
            if (t !== "") {
                settingsWin.lastTab = t;
                guidePopup.gotoTab(t);
            }
            Qt.callLater(function() {
                guidePopup.resetAndPlayIntro();
                settingsWin.focusNativeWindow();
            });
            return;
        }

        if (t !== "" && (act === "open" || t !== settingsWin.lastTab)) {
            settingsWin.lastTab = t;
            guidePopup.gotoTab(t);
            settingsWin.focusNativeWindow();
        } else if (act === "toggle") {
            settingsWin.visible = false;
        } else {
            settingsWin.focusNativeWindow();
        }
    }

    GuidePopup {
        id: guidePopup
        x: 0
        y: 0
        width: settingsWin.width
        height: settingsWin.height
        hostWindow: settingsWin
        visible: settingsWin.visible
    }
}
