pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.waffle.state

Scope {
    id: root

    property var targetScreen: null
    property bool menuOpen: false
    property real anchorX: 0
    property real anchorY: 0

    function openAt(screenObj, xPos, yPos) {
        targetScreen = screenObj
        anchorX = xPos
        anchorY = yPos
        if (menuOpen && menuLoader.item) {
            menuLoader.item.resetSubmenu()
            menuLoader.item.reposition(xPos, yPos)
        } else {
            menuOpen = true
        }
    }

    function close() {
        menuOpen = false
    }

    FontLoader {
        id: nerdFont
        source: "file://" + Quickshell.env("HOME") + "/.config/quickshell/serpantinum/src/assets/fonts/SymbolsNerdFontMono-Regular.ttf"
    }

    readonly property string iconFontFamily: nerdFont.status === FontLoader.Ready && nerdFont.name !== ""
        ? nerdFont.name
        : "Symbols Nerd Font Mono"
    readonly property string uiFontFamily: "Segoe UI"

    Loader {
        id: menuLoader
        active: root.menuOpen && root.targetScreen !== null
        onActiveChanged: {
            if (!active) Qt.callLater(gc)
        }

        sourceComponent: PanelWindow {
            id: overlayWin
            screen: root.targetScreen

            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:wDesktopMenu"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"

            anchors {
                top: true
                left: true
                right: true
                bottom: true
            }

            property real posX: root.anchorX
            property real posY: root.anchorY
            property string activeSubId: ""
            property real activeSubY: 0
            property var activeSubItems: []
            property bool _shown: false

            function resetSubmenu() {
                activeSubId = ""
                activeSubItems = []
            }

            function reposition(nx, ny) {
                posX = nx
                posY = ny
            }

            Component.onCompleted: {
                Qt.callLater(() => { _shown = true })
            }

            CompositorFocusGrab {
                windows: [ overlayWin ]
                active: CompositorService.isHyprland && root.menuOpen
                onCleared: root.close()
            }

            function runAction(actionId) {
                root.close()
                const home = Quickshell.env("HOME")
                const wpDir = (Config.options?.wallpaperDir || (home + "/Pictures/Wallpapers")).replace(/^file:\/\//, "")
                switch (actionId) {
                case "wp_picker":
                    GlobalStates.wallpaperSelectorTargetMonitor = overlayWin.screen ? overlayWin.screen.name : ""
                    GlobalStates.wallpaperSelectorOpen = true
                    break
                case "wp_next":
                    Wallpapers.randomFromCurrentFolder()
                    break
                case "wp_glyphs":
                    Config.setNestedValue("background.effects.glyphs.enable", !Wallpapers.glyphs)
                    break
                case "wp_folder":
                    Quickshell.execDetached(["nautilus", wpDir])
                    break
                case "view_bar_pos":
                    Config.setNestedValue("waffles.bar.bottom", !(Config.options?.waffles?.bar?.bottom ?? true))
                    break
                case "view_bar_toggle":
                    GlobalStates.barOpen = !GlobalStates.barOpen
                    break
                case "view_widgets":
                    WaffleState.widgetsOpen = !WaffleState.widgetsOpen
                    break
                case "view_edit_layout":
                    GlobalStates.shellLayoutEditMode = !GlobalStates.shellLayoutEditMode
                    break
                case "refresh":
                    Wallpapers.refresh()
                    Quickshell.execDetached(["hyprctl", "reload"])
                    Qt.callLater(gc)
                    break
                case "terminal":
                    Quickshell.execDetached(["kitty", "--single-instance"])
                    break
                case "files":
                    Quickshell.execDetached(["nautilus"])
                    break
                case "vscode":
                    Quickshell.execDetached(["code"])
                    break
                case "shot_region":
                    Quickshell.execDetached(["serpantinum", "screenshot"])
                    break
                case "shot_full":
                    Quickshell.execDetached(["serpantinum", "screenshot", "--full"])
                    break
                case "shot_record":
                    Quickshell.execDetached(["serpantinum", "screenshot", "--record"])
                    break
                case "lock":
                    Quickshell.execDetached(["serpantinum", "lock"])
                    break
                case "display":
                    Quickshell.execDetached([home + "/.local/bin/display-switcher"])
                    break
                case "personalize":
                    Quickshell.execDetached([Quickshell.shellPath("scripts/inir"), "settings"])
                    break
                case "switch_serp":
                    Quickshell.execDetached([home + "/.local/bin/hypr-mode-toggle.sh", "serpantinum"])
                    break
                case "switch_caelestia":
                    Quickshell.execDetached([home + "/.local/bin/hypr-mode-toggle.sh", "caelestia"])
                    break
                }
            }

            readonly property var menuModel: [
                {
                    type: "item", id: "wallpaper", label: "Wallpaper", icon: "󰋩", iconColor: "#89dceb",
                    submenu: [
                        { label: "Change wallpaper...", icon: "󰸉", iconColor: "#89b4fa", action: "wp_picker" },
                        { label: "Next random wallpaper", icon: "󰒝", iconColor: "#a6e3a1", action: "wp_next" },
                        { label: Wallpapers.glyphs ? "Glyph Art: On" : "Glyph Art: Off", icon: "󰝘", iconColor: "#cba6f7", action: "wp_glyphs" },
                        { label: "Open Wallpapers folder", icon: "󰉋", iconColor: "#f9e2af", action: "wp_folder" }
                    ]
                },
                {
                    type: "item", id: "view", label: "View", icon: "󰕰", iconColor: "#cdd6f4",
                    submenu: [
                        { label: (Config.options?.waffles?.bar?.bottom ?? true) ? "Move Taskbar to Top" : "Move Taskbar to Bottom", icon: "󰕮", iconColor: "#89b4fa", action: "view_bar_pos" },
                        { label: GlobalStates.barOpen ? "Hide Taskbar" : "Show Taskbar", icon: "󰍹", iconColor: "#cdd6f4", action: "view_bar_toggle" },
                        { label: "Widgets Panel", icon: "󰀻", iconColor: "#74c7ec", action: "view_widgets" },
                        { label: "Edit Desktop Layout", icon: "󰏫", iconColor: "#fab387", action: "view_edit_layout" }
                    ]
                },
                { type: "item", id: "refresh", label: "Refresh", icon: "󰑐", iconColor: "#cdd6f4", action: "refresh" },
                { type: "sep" },
                { type: "item", id: "terminal", label: "Open in Terminal", icon: "󰆍", iconColor: "#a6e3a1", action: "terminal" },
                { type: "item", id: "files", label: "Open File Manager", icon: "󰉋", iconColor: "#f9e2af", action: "files" },
                { type: "item", id: "vscode", label: "Open with VS Code", icon: "󰨞", iconColor: "#60a5fa", action: "vscode" },
                { type: "sep" },
                {
                    type: "item", id: "new", label: "Capture & Power", icon: "󰐕", iconColor: "#cdd6f4",
                    submenu: [
                        { label: "Screenshot (Region)", icon: "󰄀", iconColor: "#89dceb", action: "shot_region" },
                        { label: "Screenshot (Full)", icon: "󰄄", iconColor: "#89b4fa", action: "shot_full" },
                        { label: "Screen Record", icon: "󰕧", iconColor: "#f38ba8", action: "shot_record" },
                        { label: "Lock Screen", icon: "󰌾", iconColor: "#f9e2af", action: "lock" }
                    ]
                },
                { type: "sep" },
                { type: "item", id: "display", label: "Display settings", icon: "󰍹", iconColor: "#60cdff", action: "display" },
                { type: "item", id: "personalize", label: "Personalize", icon: "󰏘", iconColor: "#cba6f7", action: "personalize" },
                { type: "item", id: "switch_serp", label: "Switch to Serpantinum", icon: "󰔡", iconColor: "#f5c2e7", action: "switch_serp" },
                { type: "item", id: "switch_caelestia", label: "Switch to Caelestia", icon: "󰔉", iconColor: "#b4befe", action: "switch_caelestia" }
            ]

            // Click anywhere outside closes (right-click repositions like real Windows)
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onPressed: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        overlayWin.resetSubmenu()
                        overlayWin.reposition(mouse.x, mouse.y)
                    } else {
                        root.close()
                    }
                }
            }

            // Escape closes
            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: root.close()
            }

            Timer {
                id: subCloseTimer
                interval: 160
                repeat: false
                onTriggered: {
                    if (!subBoxHover.hovered) {
                        overlayWin.resetSubmenu()
                    }
                }
            }

            // Main Windows-style Context Menu Box
            Rectangle {
                id: mainMenu
                width: 242
                height: mainCol.implicitHeight + 10
                x: Math.max(8, Math.min(overlayWin.width - width - 8, overlayWin.posX))
                y: Math.max(8, Math.min(overlayWin.height - height - 8, overlayWin.posY))
                radius: 4
                color: Qt.rgba(0.145, 0.145, 0.145, 0.96)
                border.width: 1
                border.color: "#4d4d4d"

                opacity: overlayWin._shown ? 1.0 : 0.0
                scale: overlayWin._shown ? 1.0 : 0.96
                transformOrigin: Item.TopLeft
                Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: (mouse) => { mouse.accepted = true }
                }

                Column {
                    id: mainCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    spacing: 1

                    Repeater {
                        model: overlayWin.menuModel
                        delegate: Item {
                            id: rowWrap
                            required property var modelData
                            readonly property bool isSep: modelData.type === "sep"
                            readonly property bool hasSub: !isSep && !!modelData.submenu
                            readonly property bool isSubActive: hasSub && overlayWin.activeSubId === modelData.id

                            width: mainCol.width
                            height: isSep ? 9 : 30

                            // Thin Windows separator
                            Rectangle {
                                visible: rowWrap.isSep
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                height: 1
                                color: "#3f3f3f"
                            }

                            // Interactive menu item
                            Rectangle {
                                visible: !rowWrap.isSep
                                anchors.fill: parent
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                radius: 2
                                color: (rowMa.containsMouse || rowWrap.isSubActive) ? "#3a3a3a" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        Layout.preferredWidth: 20
                                        horizontalAlignment: Text.AlignHCenter
                                        text: rowWrap.modelData.icon || ""
                                        color: rowWrap.modelData.iconColor || "#e6e6e6"
                                        font.family: root.iconFontFamily
                                        font.pixelSize: 14
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: rowWrap.modelData.label || ""
                                        color: "#f2f2f2"
                                        font.family: root.uiFontFamily
                                        font.pixelSize: 13
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: rowWrap.hasSub
                                        text: "›"
                                        color: "#cccccc"
                                        font.family: root.uiFontFamily
                                        font.pixelSize: 16
                                        Layout.alignment: Qt.AlignVCenter
                                    }
                                }

                                MouseArea {
                                    id: rowMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        if (rowWrap.hasSub) {
                                            subCloseTimer.stop()
                                            overlayWin.activeSubId = rowWrap.modelData.id
                                            overlayWin.activeSubItems = rowWrap.modelData.submenu
                                            overlayWin.activeSubY = mainMenu.y + 5 + rowWrap.y
                                        } else {
                                            subCloseTimer.restart()
                                        }
                                    }
                                    onClicked: {
                                        if (!rowWrap.hasSub && rowWrap.modelData.action) {
                                            overlayWin.runAction(rowWrap.modelData.action)
                                        } else if (rowWrap.hasSub) {
                                            overlayWin.activeSubId = rowWrap.modelData.id
                                            overlayWin.activeSubItems = rowWrap.modelData.submenu
                                            overlayWin.activeSubY = mainMenu.y + 5 + rowWrap.y
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Cascading Submenu Box (auto-flips left if near right screen edge)
            Rectangle {
                id: subMenu
                visible: overlayWin.activeSubId !== "" && overlayWin.activeSubItems.length > 0
                width: 224
                height: subCol.implicitHeight + 10
                x: {
                    const rightPos = mainMenu.x + mainMenu.width - 2
                    if (rightPos + width + 8 <= overlayWin.width) return rightPos
                    return Math.max(8, mainMenu.x - width + 2)
                }
                y: Math.max(8, Math.min(overlayWin.height - height - 8, overlayWin.activeSubY - 4))
                radius: 4
                color: Qt.rgba(0.145, 0.145, 0.145, 0.97)
                border.width: 1
                border.color: "#4d4d4d"
                z: 10

                HoverHandler {
                    id: subBoxHover
                    onHoveredChanged: {
                        if (hovered) subCloseTimer.stop()
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPressed: (mouse) => { mouse.accepted = true }
                }

                Column {
                    id: subCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.topMargin: 5
                    spacing: 1

                    Repeater {
                        model: overlayWin.activeSubItems
                        delegate: Rectangle {
                            id: subRow
                            required property var modelData
                            width: subCol.width - 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: 30
                            radius: 2
                            color: subMa.containsMouse ? "#3a3a3a" : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 10
                                spacing: 10

                                Text {
                                    Layout.preferredWidth: 20
                                    horizontalAlignment: Text.AlignHCenter
                                    text: subRow.modelData.icon || ""
                                    color: subRow.modelData.iconColor || "#e6e6e6"
                                    font.family: root.iconFontFamily
                                    font.pixelSize: 14
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: subRow.modelData.label || ""
                                    color: "#f2f2f2"
                                    font.family: root.uiFontFamily
                                    font.pixelSize: 13
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: subMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (subRow.modelData.action) {
                                        overlayWin.runAction(subRow.modelData.action)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
