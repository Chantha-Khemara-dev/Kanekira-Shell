pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../"

Scope {
    id: root

    property Component regionComponent: Component {
        Region {
            required property Item tool
            x: Math.round(tool.hudX)
            y: Math.round(tool.hudY)
            width: Math.round(tool.hudW)
            height: Math.round(tool.hudH)
        }
    }

    property bool _everOpened: false
    property var targetScreen: null

    function resolveFocusedScreen(): var {
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.focusedMonitor) {
                const monName = Hyprland.focusedMonitor.name;
                const screens = Quickshell.screens || [];
                const len = screens.length !== undefined ? screens.length : (screens.count !== undefined ? screens.count : 0);
                for (let i = 0; i < len; i++) {
                    const s = screens[i] !== undefined ? screens[i] : screens.get(i);
                    if (s && s.name === monName) return s;
                }
            }
        } catch (e) {}
        return Quickshell.screens && Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    Component.onCompleted: {
        root.targetScreen = root.resolveFocusedScreen();
        if (OverlayController.isVisible) {
            root._everOpened = true;
        }
    }

    Connections {
        target: OverlayController
        function onIsVisibleChanged(): void {
            if (OverlayController.isVisible) {
                root._everOpened = true;
                root.targetScreen = root.resolveFocusedScreen();
            }
        }
    }

    IpcHandler {
        target: "overlay"

        function toggle(): void {
            OverlayController.toggle();
        }

        function open(): void {
            OverlayController.show();
        }

        function close(): void {
            OverlayController.hide();
        }

        function toggleTool(id: string): void {
            if (!OverlayController.isVisible) OverlayController.show();
            OverlayContext.toggle(id);
        }
    }

    Loader {
        id: overlayLoader
        active: root._everOpened || OverlayContext.hasSavedPins
        sourceComponent: PanelWindow {
            id: overlayWindow
            screen: root.targetScreen ?? (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
            visible: OverlayController.isVisible || OverlayContext.closing || OverlayContext.hasPinnedWidgets || OverlayContext.nativeDialogOpen
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:overlay"
            WlrLayershell.layer: OverlayContext.nativeDialogOpen ? WlrLayer.Bottom : WlrLayer.Overlay
            WlrLayershell.keyboardFocus: OverlayContext.nativeDialogOpen
                ? WlrKeyboardFocus.None
                : OverlayController.isVisible
                    ? WlrKeyboardFocus.Exclusive
                    : (OverlayContext.clickableWidgets.length > 0
                        ? WlrKeyboardFocus.OnDemand
                        : WlrKeyboardFocus.None)
            color: "transparent"

            Item { id: emptyMask; width: 0; height: 0 }

            property var _activeClickableRegions: []
            function _rebuildClickableRegions(): void {
                for (const region of overlayWindow._activeClickableRegions) region.destroy();
                overlayWindow._activeClickableRegions = OverlayContext.clickableWidgets.map(widget => root.regionComponent.createObject(overlayWindow, {
                    tool: widget
                }));
                clickableRegionMask.regions = overlayWindow._activeClickableRegions;
            }
            Component.onCompleted: overlayWindow._rebuildClickableRegions()
            Connections {
                target: OverlayContext
                function onClickableWidgetsChanged(): void {
                    if (overlayWindow) overlayWindow._rebuildClickableRegions();
                }
            }
            mask: Region {
                id: clickableRegionMask
                item: OverlayController.isVisible && !OverlayContext.nativeDialogOpen ? overlayContent : emptyMask
                regions: []
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            OverlayContent {
                id: overlayContent
                anchors.fill: parent
                targetScreen: overlayWindow.screen
            }
        }
    }
}
