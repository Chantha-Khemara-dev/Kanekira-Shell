pragma Singleton
import QtQuick
import "../../"

ScreenToggleController {
    property bool capturing: false
    property real suppressUntilMs: 0

    function beginCapture() {
        capturing = true;
    }

    function endCapture() {
        capturing = false;
        suppressUntilMs = Date.now() + 2000;
    }

    function shouldSuppressScreenshotNotif(n) {
        if (!capturing && Date.now() >= suppressUntilMs) return false;
        if (!n) return false;
        const summary = String(n.summary || "").toLowerCase();
        const app = String(n.appName || "").toLowerCase();
        return summary.indexOf("screenshot") !== -1 || app === "niri";
    }
}
