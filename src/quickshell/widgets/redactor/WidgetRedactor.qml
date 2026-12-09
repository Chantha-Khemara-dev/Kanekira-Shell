import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../../"
import ".."

Scope {
    id: root

    property bool isActive: false
    property bool _loadedOnce: false
    property string targetMonitorName: ""
    property string targetSelectedWidgetId: ""
    property int savedWorkspaceId: -1
    readonly property var activeWidgetsModel: (redactorWindowLoader.item && redactorWindowLoader.item.activeWidgetsModel) ? redactorWindowLoader.item.activeWidgetsModel : null

    // Pre-warm RedactorWindow asynchronously after shell startup so first open has zero cold-compile freeze
    Timer {
        id: idlePreloadTimer
        interval: 2200
        running: !root._loadedOnce
        repeat: false
        onTriggered: root._loadedOnce = true
    }

    // Defer post-close cleanup & GC until well after the close animation finishes
    Timer {
        id: postCloseCleanupTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (root.isActive) return;
            if (Caching.runDir) {
                Quickshell.execDetached(["bash", "-c", "rm -f '" + Caching.runDir + "/redactor_selected_widget' '" + Caching.runDir + "/redactor_target_monitor'"]);
            }
            Qt.callLater(gc);
        }
    }

    function open(mon, widgetId) {
        postCloseCleanupTimer.stop();
        if (!root.isActive && (typeof Compositor === "undefined" || Compositor.name !== "niri")) {
            Quickshell.execDetached([
                "bash", "-c",
                "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
                "cur=$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.id // empty'); " +
                "if [ -n \"$cur\" ] && [ \"$cur\" != \"99\" ]; then " +
                "echo \"$cur\" > /tmp/serpantinum_redactor_ws; " +
                "hyprctl dispatch 'hl.dsp.focus({ workspace = 99 })' >/dev/null 2>&1 || hyprctl dispatch workspace 99 >/dev/null 2>&1; fi"
            ]);
        }

        root.targetMonitorName = (mon && typeof mon === "string") ? mon.trim() : "";
        root.targetSelectedWidgetId = (widgetId && typeof widgetId === "string") ? widgetId.trim() : "";
        root._loadedOnce = true;
        root.isActive = true;

        if (redactorWindowLoader.item) {
            let win = redactorWindowLoader.item;
            if (root.targetMonitorName !== "" && win.monitorName !== root.targetMonitorName) {
                win.monitorName = root.targetMonitorName;
            }
            if (win.redactorMode) {
                win.redactorMode.selectedId = root.targetSelectedWidgetId;
            }
            if (typeof win.enterRedactor === "function") {
                win.enterRedactor();
            }
        }
    }

    function close() {
        if (redactorWindowLoader.item && redactorWindowLoader.item.redactorMode) {
            redactorWindowLoader.item.redactorMode.selectedId = "";
        }
        root.targetSelectedWidgetId = "";
        root.targetMonitorName = "";
        root.isActive = false;

        if (typeof Compositor === "undefined" || Compositor.name !== "niri") {
            Quickshell.execDetached([
                "bash", "-c",
                "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
                "if [ -f /tmp/serpantinum_redactor_ws ]; then ws=$(cat /tmp/serpantinum_redactor_ws); rm -f /tmp/serpantinum_redactor_ws; " +
                "[ -n \"$ws\" ] && (hyprctl dispatch \"hl.dsp.focus({ workspace = $ws })\" >/dev/null 2>&1 || hyprctl dispatch workspace \"$ws\" >/dev/null 2>&1); fi"
            ]);
        }

        postCloseCleanupTimer.restart();
    }

    function toggle(mon, widgetId) {
        if (root.isActive) {
            if (redactorWindowLoader.item && typeof redactorWindowLoader.item.exitRedactor === "function") {
                redactorWindowLoader.item.exitRedactor();
            } else {
                root.close();
            }
        } else {
            root.open(mon, widgetId);
        }
    }

    IpcHandler {
        target: "redactor"

        function activate(): void {
            root.open("", "");
        }

        function open(mon: string, widgetId: string): void {
            root.open(mon, widgetId);
        }

        function toggle(): void {
            root.toggle("", "");
        }

        function close(): void {
            root.close();
        }
    }

    IpcHandler {
        target: "widget-redactor"

        function activate(): void {
            root.open("", "");
        }

        function open(mon: string, widgetId: string): void {
            root.open(mon, widgetId);
        }

        function toggle(): void {
            root.toggle("", "");
        }

        function close(): void {
            root.close();
        }
    }

    Loader {
        id: redactorWindowLoader
        active: root._loadedOnce || root.isActive
        asynchronous: true

        onLoaded: {
            if (item && root.isActive && typeof item.enterRedactor === "function") {
                if (root.targetMonitorName !== "" && item.monitorName !== root.targetMonitorName) {
                    item.monitorName = root.targetMonitorName;
                }
                if (item.redactorMode) {
                    item.redactorMode.selectedId = root.targetSelectedWidgetId;
                }
                item.enterRedactor();
            }
        }

        sourceComponent: Component {
            RedactorWindow {
                host: root
            }
        }
    }
}
