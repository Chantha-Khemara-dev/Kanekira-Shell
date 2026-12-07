import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"

GuideTab {
    id: hubTab

    property string searchText: ""
    property string activeFilter: "all"

    readonly property var catalog: [
        { id: "orbit",     kind: "components", title: "Orbit Overview",  author: "Serpantinum", desc: "Spatial Niri workspace navigator with Orbit Studio & Shelf.", tabKey: "orbit",    icon: "󰖯", accent: "#74c7ec" },
        { id: "dock",      kind: "components", title: "Smart Dock",      author: "Serpantinum", desc: "Auto-hide application dock with pinned apps and hover scale.", tabKey: "dock",     icon: "󰘔", accent: "#fab387" },
        { id: "launcher",  kind: "components", title: "App Launcher",    author: "Serpantinum", desc: "Fast search launcher with clipboard, emoji, and calculator.", tabKey: "launcher", icon: "󰵆", accent: "#89b4fa" },
        { id: "sidebar",   kind: "components", title: "Control Sidebars",author: "Serpantinum", desc: "Left & right sidebars with media, notifications, and quick toggles.", tabKey: "sidebar",  icon: "󰕮", accent: "#cba6f7" },
        { id: "widgets",   kind: "widgets",    title: "Desktop Widgets", author: "Serpantinum", desc: "Clock, weather, music, GitHub, uptime, calendar, and snake widgets.", tabKey: "display_widgets", icon: "󰕰", accent: "#f9e2af" },
        { id: "wallpaper", kind: "themes",     title: "Wallpaper Engine",author: "Serpantinum", desc: "Static & live video wallpapers with automatic Matugen theming.", tabKey: "theme_wallpapers",icon: "󰸉", accent: "#f5c2e7" },
        { id: "overlay",   kind: "components", title: "Game Overlay",    author: "Serpantinum", desc: "Performance HUD, FPS monitor, and quick gaming controls.", tabKey: "overlay",  icon: "󰊗", accent: "#f38ba8" }
    ]

    readonly property var filteredCatalog: {
        const q = hubTab.searchText.trim().toLowerCase();
        return hubTab.catalog.filter(item => {
            const matchFilter = hubTab.activeFilter === "all" || item.kind === hubTab.activeFilter;
            const matchQuery = q.length === 0
                || item.title.toLowerCase().indexOf(q) !== -1
                || item.desc.toLowerCase().indexOf(q) !== -1;
            return matchFilter && matchQuery;
        });
    }

    function openItem(item) {
        if (item.tabKey === "orbit") {
            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/serp-orbit-toggle.sh"]);
        } else if (hubTab.rootObj && typeof hubTab.rootObj.openTabByKey === "function") {
            hubTab.rootObj.openTabByKey(item.tabKey);
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.leftMargin: s(8)
        anchors.rightMargin: s(8)
        anchors.topMargin: s(4)
        anchors.bottomMargin: s(16)
        clip: true
        contentWidth: width
        contentHeight: mainCol.implicitHeight + s(12)
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainCol
            width: parent.width
            spacing: s(12)

        // Search Bar
        Rectangle {
            Layout.fillWidth: true
            height: s(40)
            radius: s(20)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.85)
            border.width: 1
            border.color: searchInput.activeFocus ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.12)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: s(14)
                anchors.rightMargin: s(14)
                spacing: s(8)

                Text {
                    text: "󰍉"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(15)
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(12)
                    clip: true
                    onTextChanged: hubTab.searchText = text

                    Text {
                        visible: searchInput.text.length === 0
                        text: "Search widgets, themes, and components..."
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12)
                    }
                }
            }
        }

        // Filter Chips
        Flow {
            Layout.fillWidth: true
            spacing: s(6)

            Repeater {
                model: [
                    { id: "all",        label: "Everything" },
                    { id: "widgets",    label: "Widgets" },
                    { id: "themes",     label: "Themes" },
                    { id: "components", label: "Components" }
                ]
                Rectangle {
                    id: chip
                    required property var modelData
                    readonly property bool active: hubTab.activeFilter === modelData.id
                    height: s(30)
                    width: chipTxt.implicitWidth + s(22)
                    radius: s(15)
                    color: active ? ThemeBackend.mauve : ThemeBackend.surface0
                    border.width: 1
                    border.color: active ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1)

                    Text {
                        id: chipTxt
                        anchors.centerIn: parent
                        text: chip.modelData.label
                        color: chip.active ? ThemeBackend.crust : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10.5)
                        font.bold: chip.active
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hubTab.activeFilter = chip.modelData.id
                    }
                }
            }
        }

        // Hub Items List
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(8)

            Repeater {
                model: hubTab.filteredCatalog
                Rectangle {
                    id: hubRow
                    required property var modelData
                    Layout.fillWidth: true
                    height: s(68)
                    radius: s(14)
                    color: rowHov.containsMouse
                        ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.75)
                        : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
                    border.width: 1
                    border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: s(12)
                        spacing: s(12)

                        Rectangle {
                            width: s(42); height: s(42); radius: s(12)
                            color: Qt.rgba(hubRow.modelData.accent.r, hubRow.modelData.accent.g, hubRow.modelData.accent.b, 0.2)
                            Text {
                                anchors.centerIn: parent
                                text: hubRow.modelData.icon
                                color: hubRow.modelData.accent
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(18)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: s(2)
                            Text {
                                text: hubRow.modelData.title
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(12.5)
                                font.bold: true
                            }
                            Text {
                                Layout.fillWidth: true
                                text: hubRow.modelData.desc
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10.5)
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            height: s(30)
                            width: openLbl.implicitWidth + s(20)
                            radius: s(15)
                            color: Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.85)
                            border.width: 1
                            border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.14)
                            Text {
                                id: openLbl
                                anchors.centerIn: parent
                                text: hubRow.modelData.tabKey === "orbit" ? "Launch" : "Open"
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10.5)
                                font.bold: true
                            }
                        }
                    }

                    MouseArea {
                        id: rowHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hubTab.openItem(hubRow.modelData)
                    }
                }
            }
        }
        }
    }
}
