pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: controller

    property string kind: ""
    property var screen: null

    function open(kind, screen) {
        controller.kind = kind || "";
        if (screen) {
            controller.screen = screen;
        } else if (Quickshell.cursorScreen) {
            controller.screen = Quickshell.cursorScreen;
        } else if (Quickshell.screens && Quickshell.screens.length > 0) {
            controller.screen = Quickshell.screens[0];
        }
    }

    function close() {
        controller.kind = "";
    }

    IpcHandler {
        target: "settingsTest"

        function open(kind: string): void {
            controller.open(kind, null);
        }

        function close(): void {
            controller.close();
        }

        function status(): string {
            return controller.kind;
        }
    }
}
