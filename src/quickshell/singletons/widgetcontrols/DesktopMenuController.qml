pragma Singleton
import QtQuick
import Quickshell
import "../../"

Item {
    id: controller

    signal menuTriggered()

    property bool isVisible: false
    property real targetX: 0
    property real targetY: 0
    property var screen: null
    property string mode: "desktop"
    property string targetWidgetId: ""
    // Geometry of the widget the menu was opened on (set by Widget.qml when
    // it toggles the widget menu). The menu's drag handle uses it as the
    // drag origin so the widget can be moved without opening the redactor.
    property real targetWidgetX: 0
    property real targetWidgetY: 0
    property real targetWidgetW: 0
    property real targetWidgetH: 0
    // Widget currently being dragged directly from the menu handle.
    // Widget.qml disables its position animation for this widget so it
    // tracks the pointer 1:1 instead of lagging 400ms behind.
    property string draggingWidgetId: ""
    property real menuOriginX: 0.5
    property real menuOriginY: 0.5
    property bool isMenuShuffle: false

    function openAt(scr, posX, posY, menuMode, widgetId, widgetX, widgetY, widgetW, widgetH) {
        controller.screen = scr;
        controller.targetX = posX;
        controller.targetY = posY;
        controller.mode = menuMode !== undefined ? menuMode : "desktop";
        controller.targetWidgetId = widgetId !== undefined ? String(widgetId) : "";
        controller.targetWidgetX = widgetX !== undefined ? widgetX : 0;
        controller.targetWidgetY = widgetY !== undefined ? widgetY : 0;
        controller.targetWidgetW = widgetW !== undefined ? widgetW : 0;
        controller.targetWidgetH = widgetH !== undefined ? widgetH : 0;
        controller.draggingWidgetId = "";
        controller.isVisible = true;
        controller.menuTriggered();
    }

    function show(scr, posX, posY, menuMode, widgetId, widgetX, widgetY, widgetW, widgetH) {
        openAt(scr, posX, posY, menuMode, widgetId, widgetX, widgetY, widgetW, widgetH);
    }

    function hide() {
        controller.isVisible = false;
        controller.draggingWidgetId = "";
    }

    function toggle(scr, posX, posY, menuMode, widgetId, widgetX, widgetY, widgetW, widgetH) {
        let m = menuMode !== undefined ? menuMode : "desktop";
        let wId = widgetId !== undefined ? String(widgetId) : "";
        let sName = (scr && scr.name) ? scr.name : "";
        let curSName = (controller.screen && controller.screen.name) ? controller.screen.name : "";

        if (controller.isVisible) {
            let sameScreen = (!sName || !curSName || sName === curSName);
            let dx = Math.abs(controller.targetX - posX);
            let dy = Math.abs(controller.targetY - posY);
            let isSamePos = sameScreen && (dx < 10 && dy < 10);

            if (m === "widget") {
                // Widget logic: hide if clicked exact same spot, otherwise fall through to move/reopen
                if (controller.mode === "widget" && controller.targetWidgetId === wId && isSamePos) {
                    controller.hide();
                    return;
                }
            } else if (m === "desktop") {
                // Desktop logic: hide whenever clicked on wallpaper again while in desktop mode
                if (controller.mode === "desktop") {
                    controller.hide();
                    return;
                }
            }
        }

        openAt(scr, posX, posY, m, wId, widgetX, widgetY, widgetW, widgetH);
    }
}
