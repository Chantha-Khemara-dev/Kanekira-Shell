import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Qt5Compat.GraphicalEffects
import Quickshell
import "../"
import "../reusables"
import "../reusables/inputs"

GuideTab {
    id: homeTab

    property int cfgRev: 0
    Connections {
        target: Config
        ignoreUnknownSignals: true
        function onSettingsChanged() { homeTab.cfgRev++; }
    }

    function getObj(topKey, subKey, fallback) {
        void homeTab.cfgRev;
        const o = Config.getSetting(topKey, {});
        return (o && o[subKey] !== undefined && o[subKey] !== null) ? o[subKey] : fallback;
    }

    function setObj(topKey, subKey, val) {
        let o = Object.assign({}, Config.getSetting(topKey, {}));
        o[subKey] = val;
        Config.setSetting(topKey, o);
        homeTab.cfgRev++;
    }

    readonly property bool isDark: ThemeBackend.isDarkMode
    readonly property string barStyle: String(getObj("bar", "style", "modular"))
    readonly property bool dockEnabled: Boolean(getObj("dock", "enabled", true))
    readonly property bool blurEnabled: Boolean(getObj("theme", "blurBackground", false))
    readonly property bool barFloating: Boolean(getObj("bar", "floating", true))
    readonly property bool barDistinctPills: Boolean(getObj("bar", "distinctPills", true))
    readonly property int cornerRadius: Number(getObj("theme", "borderRadius", 8))
    readonly property string wallpaperUrl: "file://" + Quickshell.env("HOME") + "/.cache/serpantinum/wallpaper/current_wallpaper.png"

    function openPageByKey(key) {
        if (homeTab.rootObj && typeof homeTab.rootObj.openTabByKey === "function") {
            homeTab.rootObj.openTabByKey(key);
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
            spacing: s(16)
            readonly property bool wide: width >= s(640)

            // ── Hero Segmented Card: Wallpaper Preview | Mode, Style & Orbit ──
            GridLayout {
                Layout.fillWidth: true
                columns: mainCol.wide ? 2 : 1
                columnSpacing: s(6)
                rowSpacing: s(6)

                // Left: Live Wallpaper Preview Tile
                Item {
                    Layout.fillWidth: !mainCol.wide
                    Layout.preferredWidth: mainCol.wide ? Math.round(mainCol.width * 0.45) : -1
                    Layout.preferredHeight: mainCol.wide ? s(210) : s(180)

                    Rectangle {
                        id: wallMask
                        anchors.fill: parent
                        visible: false
                        topLeftRadius: s(14)
                        bottomLeftRadius: s(14)
                        topRightRadius: s(6)
                        bottomRightRadius: s(6)
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7)
                        topLeftRadius: s(14)
                        bottomLeftRadius: s(14)
                        topRightRadius: s(6)
                        bottomRightRadius: s(6)
                    }

                    Image {
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: homeTab.wallpaperUrl
                        cache: false
                        asynchronous: true
                        layer.enabled: true
                        layer.effect: OpacityMask {
                            maskSource: wallMask
                        }
                    }

                    // Soft bottom gradient for readability
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: s(84)
                        bottomLeftRadius: s(24)
                        bottomRightRadius: s(8)
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.65) }
                        }
                    }

                    // Change Wallpaper Pill Button
                    Rectangle {
                        anchors.left: parent.left
                        anchors.bottom: parent.bottom
                        anchors.margins: s(14)
                        height: s(34)
                        width: wpBtnRow.implicitWidth + s(24)
                        radius: s(17)
                        color: wpHov.containsMouse ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.92)
                        border.width: 1
                        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.16)

                        RowLayout {
                            id: wpBtnRow
                            anchors.centerIn: parent
                            spacing: s(6)
                            Text {
                                text: "󰸉"
                                color: wpHov.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(14)
                            }
                            Text {
                                text: "Change wallpaper"
                                color: wpHov.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(11)
                                font.bold: true
                            }
                        }

                        MouseArea {
                            id: wpHov
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: homeTab.openPageByKey("theme_wallpapers")
                        }
                    }
                }

                // Right: 3 Segmented Quick-Config Tiles
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: mainCol.wide ? s(210) : implicitHeight
                    spacing: s(6)

                    // Tile 1: Surface Style (Glass / Solid)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        topLeftRadius: s(6)
                        bottomLeftRadius: s(6)
                        topRightRadius: s(14)
                        bottomRightRadius: s(6)
                        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                        border.width: 1
                        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(14)
                            anchors.rightMargin: s(14)
                            spacing: s(10)

                            Rectangle {
                                width: s(28); height: s(28); radius: s(14)
                                color: Qt.rgba(0.58, 0.89, 0.84, 0.18)
                                Text { anchors.centerIn: parent; text: "󰂵"; color: "#94e2d5"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text { text: "Surface"; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
                                Text { text: homeTab.blurEnabled ? "Liquid Glass · " + homeTab.cornerRadius + "px" : "Material Solid"; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10) }
                            }

                            Row {
                                spacing: s(4)
                                Repeater {
                                    model: [
                                        { label: "Glass", val: true },
                                        { label: "Solid", val: false }
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool active: homeTab.blurEnabled === modelData.val
                                        height: s(28)
                                        width: stTxt.implicitWidth + s(18)
                                        radius: s(14)
                                        color: active ? ThemeBackend.mauve : ThemeBackend.surface1
                                        Text {
                                            id: stTxt
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: active ? ThemeBackend.crust : ThemeBackend.text
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(10.5)
                                            font.bold: active
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: homeTab.setObj("theme", "blurBackground", modelData.val)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Tile 2: Bar Style
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: s(8)
                        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                        border.width: 1
                        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(14)
                            anchors.rightMargin: s(14)
                            spacing: s(10)

                            Rectangle {
                                width: s(28); height: s(28); radius: s(14)
                                color: Qt.rgba(0.65, 0.89, 0.63, 0.18)
                                Text { anchors.centerIn: parent; text: "󰖲"; color: "#a6e3a1"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text { text: "Bar Style"; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
                                Text { text: "Ricelin islands & chrome"; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10) }
                            }

                            Row {
                                spacing: s(4)
                                Repeater {
                                    model: ["modular", "solid", "fill"]
                                    Rectangle {
                                        required property string modelData
                                        readonly property bool active: homeTab.barStyle === modelData
                                        height: s(28)
                                        width: bsTxt.implicitWidth + s(16)
                                        radius: s(14)
                                        color: active ? "#a6e3a1" : ThemeBackend.surface1
                                        Text {
                                            id: bsTxt
                                            anchors.centerIn: parent
                                            text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                            color: active ? ThemeBackend.crust : ThemeBackend.text
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(10.5)
                                            font.bold: active
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: homeTab.setObj("bar", "style", modelData)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Tile 3: Orbit Overview Quick Launch
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        topLeftRadius: s(6)
                        bottomLeftRadius: s(6)
                        topRightRadius: s(6)
                        bottomRightRadius: s(14)
                        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                        border.width: 1
                        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(14)
                            anchors.rightMargin: s(14)
                            spacing: s(10)

                            Rectangle {
                                width: s(28); height: s(28); radius: s(14)
                                color: Qt.rgba(0.54, 0.71, 0.98, 0.18)
                                Text { anchors.centerIn: parent; text: "󰖯"; color: "#89b4fa"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text { text: "Orbit Overview"; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
                                Text { text: "Spatial Niri workspace navigator"; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10) }
                            }

                            Rectangle {
                                height: s(28)
                                width: orbTxt.implicitWidth + s(18)
                                radius: s(14)
                                color: "#89b4fa"
                                Text {
                                    id: orbTxt
                                    anchors.centerIn: parent
                                    text: "Open Orbit"
                                    color: ThemeBackend.crust
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10.5)
                                    font.bold: true
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/serp-orbit-toggle.sh"])
                                }
                            }
                        }
                    }
                }
            }

            // ── Everyday Switches (Responsive Grid) ──
            GridLayout {
                Layout.fillWidth: true
                columns: mainCol.width >= s(560) ? 2 : 1
                columnSpacing: s(8)
                rowSpacing: s(8)

                Repeater {
                    model: [
                        { label: "Blurred Backdrop", desc: "Blur wallpaper behind transparent UI", topKey: "theme", subKey: "blurBackground", val: homeTab.blurEnabled, icon: "󰂵", accent: "#94e2d5" },
                        { label: "Smart Dock",       desc: "Application dock at screen edge",    topKey: "dock",  subKey: "enabled",        val: homeTab.dockEnabled, icon: "󰘔", accent: "#74c7ec" },
                        { label: "Floating Bar",     desc: "Detach bar with outer screen margin",topKey: "bar",   subKey: "floating",       val: homeTab.barFloating, icon: "󰖲", accent: "#cba6f7" },
                        { label: "Distinct Pills",   desc: "Separate rounded island pills",      topKey: "bar",   subKey: "distinctPills",  val: homeTab.barDistinctPills, icon: "󰘷", accent: "#fab387" }
                    ]
                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: s(58)
                        radius: s(14)
                        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
                        border.width: 1
                        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.07)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(14)
                            anchors.rightMargin: s(14)
                            spacing: s(10)

                            Rectangle {
                                width: s(28); height: s(28); radius: s(14)
                                color: Qt.alpha(modelData.accent, 0.18)
                                Text { anchors.centerIn: parent; text: modelData.icon; color: modelData.accent; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text { text: modelData.label; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
                                Text { text: modelData.desc; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); elide: Text.ElideRight; Layout.fillWidth: true }
                            }

                            Toggle {
                                checked: modelData.val
                                accentColor: ThemeBackend.mauve
                                baseColor: ThemeBackend.surface1
                                handleColor: ThemeBackend.crust
                                handleOffColor: ThemeBackend.text
                                onToggled: function(v) { homeTab.setObj(modelData.topKey, modelData.subKey, v); }
                            }
                        }
                    }
                }
            }

            // ── Quick Jump Pages (Responsive Grid) ──
            GridLayout {
                Layout.fillWidth: true
                columns: mainCol.width >= s(760) ? 3 : (mainCol.width >= s(480) ? 2 : 1)
                columnSpacing: s(8)
                rowSpacing: s(8)

                Repeater {
                    model: [
                        { key: "theme",   title: "Themes",  desc: "Colors & palettes",   icon: "󰏘", accent: "#cba6f7" },
                        { key: "effects", title: "Effects", desc: "Glass & blur presets",icon: "󰂵", accent: "#94e2d5" },
                        { key: "ricelin", title: "Ricelin", desc: "Bar & island style",  icon: "󰖲", accent: "#a6e3a1" },
                        { key: "orbit",   title: "Orbit",   desc: "Workspace navigator", icon: "󰖯", accent: "#74c7ec" },
                        { key: "dock",    title: "Dock",    desc: "Pinned apps & hide",  icon: "󰘔", accent: "#fab387" },
                        { key: "shortcuts", title: "Shortcuts", desc: "Niri keybind cheat sheet", icon: "󰌌", accent: "#f9e2af" }
                    ]
                    Rectangle {
                        id: jCard
                        required property var modelData
                        Layout.fillWidth: true
                        height: s(64)
                        radius: s(16)
                        color: jHov.containsMouse
                            ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.8)
                            : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.5)
                        border.width: 1
                        border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.07)

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: s(12)
                            spacing: s(10)

                            Rectangle {
                                width: s(32); height: s(32); radius: s(16)
                                color: jCard.modelData.accent
                                Text {
                                    anchors.centerIn: parent
                                    text: jCard.modelData.icon
                                    color: ThemeBackend.crust
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(15)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text { text: jCard.modelData.title; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
                                Text { text: jCard.modelData.desc; color: ThemeBackend.subtext0; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                        }

                        MouseArea {
                            id: jHov
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: homeTab.openPageByKey(jCard.modelData.key)
                        }
                    }
                }
            }
        }
    }
}
