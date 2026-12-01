import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "."

Scope {
    id: root

    readonly property bool isOpen: GlobalStates.wallpaperSelectorOpen
        || GlobalStates.coverflowSelectorOpen
        || GlobalStates.wallpaperLauncherOpen

    function closeAll() {
        GlobalStates.wallpaperSelectorOpen = false
        GlobalStates.coverflowSelectorOpen = false
        GlobalStates.wallpaperLauncherOpen = false
    }

    Loader {
        id: wallpaperSelectorLoader
        active: (root.isOpen || _wsClosing || _hasOpened) && Quickshell.screens.length > 0

        property bool _wsClosing: false
        property bool _hasOpened: false

        Timer {
            id: idlePreloadTimer
            interval: 1800
            running: true
            repeat: false
            onTriggered: {
                if (!wallpaperSelectorLoader._hasOpened && Quickshell.screens.length > 0) {
                    wallpaperSelectorLoader._hasOpened = true;
                }
            }
        }

        Connections {
            target: root
            function onIsOpenChanged() {
                if (root.isOpen) {
                    wallpaperSelectorLoader._hasOpened = true
                    _wsCloseTimer.stop()
                    wallpaperSelectorLoader._wsClosing = false
                    if (wallpaperSelectorLoader.item && wallpaperSelectorLoader.item.picker) {
                        wallpaperSelectorLoader.item.picker.isExiting = false
                    }
                } else if (wallpaperSelectorLoader.item) {
                    wallpaperSelectorLoader._wsClosing = true
                    if (wallpaperSelectorLoader.item.picker && typeof wallpaperSelectorLoader.item.picker.startExit === "function") {
                        wallpaperSelectorLoader.item.picker.startExit(() => {
                            wallpaperSelectorLoader._wsClosing = false
                        })
                        _wsCloseTimer.restart()
                    } else {
                        wallpaperSelectorLoader._wsClosing = false
                    }
                }
            }
        }

        Timer {
            id: _wsCloseTimer
            interval: 320
            onTriggered: wallpaperSelectorLoader._wsClosing = false
        }

        sourceComponent: PanelWindow {
            id: masterWindow
            property alias picker: pickerItem
            visible: root.isOpen || wallpaperSelectorLoader._wsClosing

            screen: {
                const targetMon = GlobalStates.wallpaperSelectorTargetMonitor
                if (targetMon) {
                    const s = Quickshell.screens.find(s => s.name === targetMon)
                    if (s) return s
                }
                return GlobalStates.focusedScreen ?? GlobalStates.primaryScreen ?? Quickshell.screens[0]
            }

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:wallpaperSelector"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.isOpen && !GlobalStates.regionSelectorOpen
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None
            color: "transparent"

            anchors {
                top: true
                left: true
                right: true
                bottom: true
            }

            CompositorFocusGrab {
                id: grab
                windows: [ masterWindow ]
                active: CompositorService.isHyprland && wallpaperSelectorLoader.active && root.isOpen
                onCleared: () => {
                    if (!active) root.closeAll()
                }
            }

            WallpaperPicker {
                id: pickerItem
                anchors.fill: parent
                visible: root.isOpen || wallpaperSelectorLoader._wsClosing
                onCloseRequested: root.closeAll()

                Keys.onEscapePressed: (event) => {
                    if (pickerItem.glyphPanelOpen) {
                        pickerItem.glyphPanelOpen = false
                    } else {
                        root.closeAll()
                    }
                    event.accepted = true
                }
            }
        }
    }
}
