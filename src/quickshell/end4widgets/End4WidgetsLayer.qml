import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "services"
import "common"

Scope {
    id: end4Scope

    property bool menuOpen: false

    IpcHandler {
        target: "end4widgets"
        function toggle(): void { end4Scope.menuOpen = !end4Scope.menuOpen; }
        function open(): void { end4Scope.menuOpen = true; }
        function close(): void { end4Scope.menuOpen = false; }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: bgWin
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "serpantinum-end4-widgets"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            function widgetSlotItem(idx) {
                if (!widgetsLoader.repeater || idx >= widgetsLoader.repeater.count) return null;
                let ldr = widgetsLoader.repeater.itemAt(idx);
                return (ldr && ldr.active && ldr.item && ldr.item.visible) ? ldr.item : null;
            }

            // Pass through empty desktop clicks; only catch clicks on active widgets
            mask: Region {
                Region { item: bgWin.widgetSlotItem(0) }
                Region { item: bgWin.widgetSlotItem(1) }
                Region { item: bgWin.widgetSlotItem(2) }
                Region { item: bgWin.widgetSlotItem(3) }
                Region { item: bgWin.widgetSlotItem(4) }
                Region { item: bgWin.widgetSlotItem(5) }
                Region { item: bgWin.widgetSlotItem(6) }
                Region { item: bgWin.widgetSlotItem(7) }
                Region { item: bgWin.widgetSlotItem(8) }
                Region { item: bgWin.widgetSlotItem(9) }
                Region { item: bgWin.widgetSlotItem(10) }
                Region { item: bgWin.widgetSlotItem(11) }
                Region { item: bgWin.widgetSlotItem(12) }
                Region { item: bgWin.widgetSlotItem(13) }
                Region { item: bgWin.widgetSlotItem(14) }
                Region { item: bgWin.widgetSlotItem(15) }
            }

            Item {
                id: dummyWallpaper
                anchors.fill: parent
                visible: false
            }

            WidgetsLoader {
                id: widgetsLoader
                anchors.fill: parent
                screen: bgWin.screen
                wallpaperItem: dummyWallpaper
                wallpaperSafetyTriggered: false
            }
        }
    }

    PanelWindow {
        id: menuWin
        visible: end4Scope.menuOpen
        screen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
        WlrLayershell.namespace: "serpantinum-end4-widgets-menu"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: end4Scope.menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        Item {
            anchors.fill: parent
            focus: end4Scope.menuOpen
            Keys.onEscapePressed: end4Scope.menuOpen = false

            MouseArea {
                anchors.fill: parent
                onClicked: end4Scope.menuOpen = false
            }

            WidgetsSubmenu {
                id: submenu
                anchors.centerIn: parent
                width: 280
                height: Math.min(parent.height - 60, implicitHeight)

                MouseArea {
                    anchors.fill: parent
                    z: -1
                }
            }
        }
    }
}
