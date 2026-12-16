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
        function onSettingsLoaded() { homeTab.cfgRev++; }
        function onRawSettingsChanged() { homeTab.cfgRev++; }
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

    // Global Neo-Brutalism state synced with GuideSidebar & PopupTab
    readonly property bool brutalUi: Boolean(getObj("general", "brutalUi", false))
    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    function cardBg(hovered, elevated) {
        if (brutalUi) {
            return hovered ? "#ffffff" : (elevated ? brutalCreamAlt : brutalCream);
        }
        // macOS mode: shared grouped-card material like every other tab —
        // surface0 @ 0.62 made Home read as dark slabs.
        if (ThemeBackend.macosBlur) {
            const c = elevated ? ThemeBackend.macosInsetColor : ThemeBackend.macosCardColor;
            return hovered ? Qt.rgba(c.r, c.g, c.b, Math.min(0.7, c.a + 0.10)) : c;
        }
        let c = elevated ? ThemeBackend.surface1 : ThemeBackend.surface0;
        if (ThemeBackend.liquidGlass) {
            let a = elevated ? (hovered ? 0.46 : 0.34) : (hovered ? 0.40 : 0.24);
            return Qt.alpha(c, a);
        }
        return Qt.rgba(c.r, c.g, c.b, hovered ? 0.85 : 0.62);
    }

    function cardBorder(active, accent) {
        if (brutalUi) return brutalInk;
        if (active) return Qt.alpha(accent || ThemeBackend.mauve, 0.55);
        if (ThemeBackend.macosBlur) return ThemeBackend.macosCardBorderColor;
        return Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, ThemeBackend.liquidGlass ? 0.13 : 0.08);
    }

    function textOn(col) {
        if (brutalUi) return brutalInk;
        return (typeof ThemeBackend.onColor === "function") ? ThemeBackend.onColor(col) : ThemeBackend.crust;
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
        anchors.leftMargin: s(10)
        anchors.rightMargin: s(10)
        anchors.topMargin: s(6)
        anchors.bottomMargin: s(16)
        clip: true
        contentWidth: width
        contentHeight: mainCol.implicitHeight + s(16)
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: mainCol
            width: parent.width
            spacing: s(16)
            readonly property bool wide: width >= s(640)

            // ── 1. Compact Status Header Bar ──
            RowLayout {
                Layout.fillWidth: true
                spacing: s(10)

                Rectangle {
                    Layout.preferredWidth: s(34)
                    Layout.preferredHeight: s(34)
                    radius: homeTab.brutalUi ? s(8) : s(10)
                    color: homeTab.brutalUi ? homeTab.brutalYellow : Qt.alpha(ThemeBackend.mauve, 0.18)
                    border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                    border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.4)
                    Text {
                        anchors.centerIn: parent
                        text: "󰋜"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(16)
                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.mauve
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(1)
                    Text {
                        text: "Workspace Studio"
                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(14)
                        font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                    }
                    Text {
                        text: "Quickly customize wallpaper, glass surface & shell layout"
                        color: homeTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Live status chips (Mode + Surface)
                RowLayout {
                    visible: mainCol.width >= s(460)
                    spacing: s(6)

                    Rectangle {
                        implicitWidth: modeChipRow.implicitWidth + s(14)
                        implicitHeight: s(24)
                        radius: homeTab.brutalUi ? s(7) : s(12)
                        color: homeTab.brutalUi ? homeTab.brutalPurple : Qt.alpha(ThemeBackend.mauve, 0.16)
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.35)
                        RowLayout {
                            id: modeChipRow
                            anchors.centerIn: parent
                            spacing: s(5)
                            Text {
                                text: homeTab.isDark ? "󰖔" : "󰖙"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(11)
                                color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.mauve
                            }
                            Text {
                                text: homeTab.isDark ? "Dark" : "Light"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(9.5)
                                font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.mauve
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: radChipTxt.implicitWidth + s(14)
                        implicitHeight: s(24)
                        radius: homeTab.brutalUi ? s(7) : s(12)
                        color: homeTab.cardBg(false, false)
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.cardBorder(false)
                        Text {
                            id: radChipTxt
                            anchors.centerIn: parent
                            text: homeTab.cornerRadius + "px radius"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(9.5)
                            font.weight: homeTab.brutalUi ? Font.Black : Font.Normal
                            color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.subtext1
                        }
                    }
                }
            }

            // ── 2. Hero Bento Grid: Live Wallpaper Showcase | Quick Controls ──
            GridLayout {
                Layout.fillWidth: true
                columns: mainCol.wide ? 2 : 1
                columnSpacing: s(10)
                rowSpacing: s(10)

                // Left: Live Wallpaper Showcase Card
                Item {
                    id: wpCard
                    Layout.fillWidth: !mainCol.wide
                    Layout.preferredWidth: mainCol.wide ? Math.round(mainCol.width * 0.46) : -1
                    Layout.preferredHeight: mainCol.wide ? s(222) : s(190)

                    readonly property real wpRadius: homeTab.brutalUi ? s(10) : s(16)

                    Rectangle {
                        id: wallMask
                        anchors.fill: parent
                        visible: false
                        radius: wpCard.wpRadius
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: wpCard.wpRadius
                        color: homeTab.cardBg(false, false)
                    }

                    Item {
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: OpacityMask { maskSource: wallMask }

                        Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            source: homeTab.wallpaperUrl
                            cache: false
                            asynchronous: true
                            scale: wpCardMa.containsMouse ? 1.04 : 1.0
                            Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        }

                        // Top subtle scrim
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: s(52)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.45) }
                                GradientStop { position: 1.0; color: "transparent" }
                            }
                        }

                        // Bottom scrim for readable controls
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: s(96)
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.78) }
                            }
                        }
                    }

                    // Crisp outer border over masked image
                    Rectangle {
                        anchors.fill: parent
                        radius: wpCard.wpRadius
                        color: "transparent"
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.brutalUi
                            ? homeTab.brutalInk
                            : (wpCardMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.65) : Qt.rgba(1, 1, 1, 0.14))
                        Behavior on border.color { ColorAnimation { duration: 150 } }
                    }

                    // Top-left live badge
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.margins: s(12)
                        implicitWidth: liveWpRow.implicitWidth + s(14)
                        implicitHeight: s(22)
                        radius: homeTab.brutalUi ? s(6) : s(11)
                        color: homeTab.brutalUi ? homeTab.brutalCream : Qt.rgba(0, 0, 0, 0.55)
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.rgba(1, 1, 1, 0.16)

                        RowLayout {
                            id: liveWpRow
                            anchors.centerIn: parent
                            spacing: s(5)
                            Rectangle {
                                width: s(6); height: s(6); radius: s(3)
                                color: homeTab.brutalUi ? "#22c55e" : ThemeBackend.green
                                border.width: homeTab.brutalUi ? 1 : 0
                                border.color: homeTab.brutalInk
                            }
                            Text {
                                text: "ACTIVE WALLPAPER"
                                color: homeTab.brutalUi ? homeTab.brutalInk : "#ffffff"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(8)
                                font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                font.letterSpacing: 0.6
                            }
                        }
                    }

                    // Click anywhere on wallpaper preview to open wallpapers page
                    MouseArea {
                        id: wpCardMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: homeTab.openPageByKey("theme_wallpapers")
                    }

                    // Bottom bar: Change Wallpaper Pill + Theme shortcut
                    RowLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: s(12)
                        spacing: s(8)

                        Rectangle {
                            height: s(34)
                            implicitWidth: wpBtnRow.implicitWidth + s(22)
                            radius: homeTab.brutalUi ? s(8) : s(17)
                            color: homeTab.brutalUi
                                ? (wpHov.containsMouse ? Qt.lighter(homeTab.brutalYellow, 1.05) : homeTab.brutalYellow)
                                : (wpHov.containsMouse
                                    ? ThemeBackend.mauve
                                    : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.88))
                            border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                            border.color: homeTab.brutalUi
                                ? homeTab.brutalInk
                                : (wpHov.containsMouse ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.18))
                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                id: wpBtnRow
                                anchors.centerIn: parent
                                spacing: s(6)
                                Text {
                                    text: "󰸉"
                                    color: homeTab.brutalUi
                                        ? homeTab.brutalInk
                                        : (wpHov.containsMouse ? homeTab.textOn(ThemeBackend.mauve) : ThemeBackend.text)
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(14)
                                }
                                Text {
                                    text: "Change wallpaper"
                                    color: homeTab.brutalUi
                                        ? homeTab.brutalInk
                                        : (wpHov.containsMouse ? homeTab.textOn(ThemeBackend.mauve) : ThemeBackend.text)
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                    font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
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

                        Item { Layout.fillWidth: true }

                        Rectangle {
                            width: s(34); height: s(34)
                            radius: homeTab.brutalUi ? s(8) : s(17)
                            color: homeTab.brutalUi
                                ? (palHov.containsMouse ? homeTab.brutalPurple : homeTab.brutalCream)
                                : (palHov.containsMouse
                                    ? ThemeBackend.mauve
                                    : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.85))
                            border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                            border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.rgba(1, 1, 1, 0.16)
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                anchors.centerIn: parent
                                text: "󰏘"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(14)
                                color: homeTab.brutalUi
                                    ? homeTab.brutalInk
                                    : (palHov.containsMouse ? homeTab.textOn(ThemeBackend.mauve) : ThemeBackend.text)
                            }
                            MouseArea {
                                id: palHov
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: homeTab.openPageByKey("theme")
                            }
                        }
                    }
                }

                // Right: 3 Segmented Quick-Config Tiles
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: mainCol.wide ? s(222) : implicitHeight
                    spacing: s(8)

                    // Tile 1: Surface Style (Glass / Solid)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: s(66)
                        radius: homeTab.brutalUi ? s(10) : s(14)
                        color: homeTab.cardBg(false, false)
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.cardBorder(false)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(12)
                            anchors.rightMargin: s(12)
                            spacing: s(10)

                            Rectangle {
                                width: s(34); height: s(34)
                                radius: homeTab.brutalUi ? s(8) : s(10)
                                color: homeTab.brutalUi ? homeTab.brutalTeal : Qt.alpha(ThemeBackend.teal, 0.18)
                                border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.alpha(ThemeBackend.teal, 0.35)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰂵"
                                    color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.teal
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(15)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text {
                                    text: "Surface"
                                    color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                }
                                Text {
                                    text: homeTab.blurEnabled ? ("Liquid Glass · " + homeTab.cornerRadius + "px") : "Material Solid"
                                    color: homeTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Segmented Pill Track
                            Rectangle {
                                implicitWidth: surfRow.implicitWidth + s(6)
                                implicitHeight: s(30)
                                radius: homeTab.brutalUi ? s(8) : s(15)
                                color: homeTab.brutalUi ? "#ede3d7" : Qt.rgba(0, 0, 0, ThemeBackend.isLight ? 0.06 : 0.22)
                                border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.rgba(1, 1, 1, 0.06)

                                Row {
                                    id: surfRow
                                    anchors.centerIn: parent
                                    spacing: s(2)
                                    Repeater {
                                        model: [
                                            { label: "Glass", val: true },
                                            { label: "Solid", val: false }
                                        ]
                                        Rectangle {
                                            required property var modelData
                                            readonly property bool active: homeTab.blurEnabled === modelData.val
                                            height: s(24)
                                            width: stTxt.implicitWidth + s(16)
                                            radius: homeTab.brutalUi ? s(6) : s(12)
                                            color: active
                                                ? (homeTab.brutalUi ? homeTab.brutalTeal : ThemeBackend.mauve)
                                                : (stMa.containsMouse
                                                    ? (homeTab.brutalUi ? "#ffffff" : Qt.rgba(1, 1, 1, 0.08))
                                                    : "transparent")
                                            border.width: (homeTab.brutalUi && active) ? 1.5 : 0
                                            border.color: homeTab.brutalInk
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Text {
                                                id: stTxt
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: active
                                                    ? homeTab.textOn(ThemeBackend.mauve)
                                                    : (homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.subtext1)
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: s(10)
                                                font.weight: (active || homeTab.brutalUi) ? Font.Black : Font.Normal
                                            }
                                            MouseArea {
                                                id: stMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: homeTab.setObj("theme", "blurBackground", modelData.val)
                                            }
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
                        Layout.minimumHeight: s(66)
                        radius: homeTab.brutalUi ? s(10) : s(14)
                        color: homeTab.cardBg(false, false)
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.cardBorder(false)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(12)
                            anchors.rightMargin: s(12)
                            spacing: s(10)

                            Rectangle {
                                width: s(34); height: s(34)
                                radius: homeTab.brutalUi ? s(8) : s(10)
                                color: homeTab.brutalUi ? homeTab.brutalYellow : Qt.alpha(ThemeBackend.green, 0.18)
                                border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.alpha(ThemeBackend.green, 0.35)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰖲"
                                    color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.green
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(15)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text {
                                    text: "Bar Style"
                                    color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                }
                                Text {
                                    text: "Ricelin islands & chrome"
                                    color: homeTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                implicitWidth: barRow.implicitWidth + s(6)
                                implicitHeight: s(30)
                                radius: homeTab.brutalUi ? s(8) : s(15)
                                color: homeTab.brutalUi ? "#ede3d7" : Qt.rgba(0, 0, 0, ThemeBackend.isLight ? 0.06 : 0.22)
                                border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.rgba(1, 1, 1, 0.06)

                                Row {
                                    id: barRow
                                    anchors.centerIn: parent
                                    spacing: s(2)
                                    Repeater {
                                        model: ["modular", "solid", "fill"]
                                        Rectangle {
                                            required property string modelData
                                            readonly property bool active: homeTab.barStyle === modelData
                                            height: s(24)
                                            width: bsTxt.implicitWidth + s(14)
                                            radius: homeTab.brutalUi ? s(6) : s(12)
                                            color: active
                                                ? (homeTab.brutalUi ? homeTab.brutalYellow : ThemeBackend.green)
                                                : (bsMa.containsMouse
                                                    ? (homeTab.brutalUi ? "#ffffff" : Qt.rgba(1, 1, 1, 0.08))
                                                    : "transparent")
                                            border.width: (homeTab.brutalUi && active) ? 1.5 : 0
                                            border.color: homeTab.brutalInk
                                            Behavior on color { ColorAnimation { duration: 140 } }
                                            Text {
                                                id: bsTxt
                                                anchors.centerIn: parent
                                                text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                                                color: active
                                                    ? homeTab.textOn(ThemeBackend.green)
                                                    : (homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.subtext1)
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: s(10)
                                                font.weight: (active || homeTab.brutalUi) ? Font.Black : Font.Normal
                                            }
                                            MouseArea {
                                                id: bsMa
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: homeTab.setObj("bar", "style", modelData)
                                            }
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
                        Layout.minimumHeight: s(66)
                        radius: homeTab.brutalUi ? s(10) : s(14)
                        color: homeTab.cardBg(orbCardMa.containsMouse, false)
                        border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                        border.color: homeTab.cardBorder(orbCardMa.containsMouse, "#89b4fa")
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        MouseArea {
                            id: orbCardMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/serp-orbit-toggle.sh"])
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(12)
                            anchors.rightMargin: s(12)
                            spacing: s(10)

                            Rectangle {
                                width: s(34); height: s(34)
                                radius: homeTab.brutalUi ? s(8) : s(10)
                                color: homeTab.brutalUi ? "#89b4fa" : Qt.rgba(0.54, 0.71, 0.98, 0.18)
                                border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                border.color: homeTab.brutalUi ? homeTab.brutalInk : Qt.rgba(0.54, 0.71, 0.98, 0.38)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰖯"
                                    color: homeTab.brutalUi ? homeTab.brutalInk : "#89b4fa"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(15)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: s(1)
                                Text {
                                    text: "Orbit Overview"
                                    color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                }
                                Text {
                                    text: "Spatial Niri workspace navigator"
                                    color: homeTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                height: s(28)
                                implicitWidth: orbRow.implicitWidth + s(18)
                                radius: homeTab.brutalUi ? s(7) : s(14)
                                color: homeTab.brutalUi ? homeTab.brutalInk : (orbCardMa.containsMouse ? Qt.lighter(ThemeBackend.mauve, 1.08) : ThemeBackend.mauve)
                                border.width: homeTab.brutalUi ? homeTab.brutalBorder : 0
                                border.color: homeTab.brutalInk
                                Behavior on color { ColorAnimation { duration: 130 } }

                                RowLayout {
                                    id: orbRow
                                    anchors.centerIn: parent
                                    spacing: s(5)
                                    Text {
                                        text: "Open Orbit"
                                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.crust
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: s(10)
                                        font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                    }
                                    Text {
                                        text: "󰅂"
                                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.crust
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: s(11)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── 3. Section: Everyday Switches ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(8)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(6)
                    Text {
                        text: "󰔡"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(11)
                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.mauve
                    }
                    Text {
                        text: "QUICK TOGGLES"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(9.5)
                        font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                        font.letterSpacing: 1
                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.subtext0
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: mainCol.width >= s(540) ? 2 : 1
                    columnSpacing: s(10)
                    rowSpacing: s(10)

                    Repeater {
                        model: [
                            { label: "Blurred Backdrop", desc: "Blur wallpaper behind transparent UI", topKey: "theme", subKey: "blurBackground", val: homeTab.blurEnabled, icon: "󰂵", accent: "#94e2d5" },
                            { label: "Smart Dock",       desc: "Application dock at screen edge",      topKey: "dock",  subKey: "enabled",        val: homeTab.dockEnabled, icon: "󰘔", accent: "#74c7ec" },
                            { label: "Floating Bar",     desc: "Detach bar with outer screen margin",  topKey: "bar",   subKey: "floating",       val: homeTab.barFloating, icon: "󰖲", accent: "#cba6f7" },
                            { label: "Distinct Pills",   desc: "Separate rounded island pills",        topKey: "bar",   subKey: "distinctPills",  val: homeTab.barDistinctPills, icon: "󰘷", accent: "#fab387" }
                        ]
                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            height: s(62)
                            radius: homeTab.brutalUi ? s(10) : s(14)
                            color: homeTab.cardBg(swHov.containsMouse, false)
                            border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                            border.color: homeTab.brutalUi
                                ? homeTab.brutalInk
                                : (modelData.val
                                    ? Qt.alpha(modelData.accent, swHov.containsMouse ? 0.65 : 0.35)
                                    : homeTab.cardBorder(swHov.containsMouse, modelData.accent))
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Behavior on border.color { ColorAnimation { duration: 150 } }

                            HoverHandler { id: swHov }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: s(12)
                                anchors.rightMargin: s(14)
                                spacing: s(10)

                                Rectangle {
                                    width: s(34); height: s(34)
                                    radius: homeTab.brutalUi ? s(8) : s(10)
                                    color: homeTab.brutalUi
                                        ? modelData.accent
                                        : Qt.alpha(modelData.accent, modelData.val ? 0.24 : 0.14)
                                    border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                    border.color: homeTab.brutalUi
                                        ? homeTab.brutalInk
                                        : Qt.alpha(modelData.accent, modelData.val ? 0.5 : 0.2)
                                    Behavior on color { ColorAnimation { duration: 150 } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.icon
                                        color: homeTab.brutalUi ? homeTab.brutalInk : modelData.accent
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: s(15)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: s(2)
                                    Text {
                                        text: modelData.label
                                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: s(12)
                                        font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                    }
                                    Text {
                                        text: modelData.desc
                                        color: homeTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: s(10)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Toggle {
                                    checked: modelData.val
                                    accentColor: homeTab.brutalUi ? modelData.accent : ThemeBackend.mauve
                                    baseColor: homeTab.brutalUi ? "#ede3d7" : ThemeBackend.surface1
                                    handleColor: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.crust
                                    handleOffColor: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                                    onToggled: function(v) { homeTab.setObj(modelData.topKey, modelData.subKey, v); }
                                }
                            }
                        }
                    }
                }
            }

            // ── 4. Section: Quick Jump Pages (Symmetrical 3x2 / 2x3 Grid) ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(8)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(6)
                    Text {
                        text: "󰕮"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(11)
                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.subtext0
                    }
                    Text {
                        text: "EXPLORE SETTINGS"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(9.5)
                        font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                        font.letterSpacing: 1
                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.subtext0
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: mainCol.width >= s(720) ? 3 : (mainCol.width >= s(440) ? 2 : 1)
                    columnSpacing: s(10)
                    rowSpacing: s(10)

                    Repeater {
                        model: [
                            { key: "theme",            title: "Themes",     desc: "Colors & palettes",        icon: "󰏘", accent: "#cba6f7" },
                            { key: "theme_wallpapers", title: "Wallpapers", desc: "Gallery & effects",        icon: "󰸉", accent: "#94e2d5" },
                            { key: "ricelin",          title: "Ricelin",    desc: "Bar & island style",       icon: "󰖲", accent: "#a6e3a1" },
                            { key: "orbit",            title: "Orbit",      desc: "Workspace navigator",      icon: "󰖯", accent: "#74c7ec" },
                            { key: "dock",             title: "Dock",       desc: "Pinned apps & auto-hide",  icon: "󰘔", accent: "#fab387" },
                            { key: "shortcuts",        title: "Shortcuts",  desc: "Niri keybind cheat sheet", icon: "󰌌", accent: "#f9e2af" }
                        ]
                        Rectangle {
                            id: jCard
                            required property var modelData
                            Layout.fillWidth: true
                            height: s(66)
                            radius: homeTab.brutalUi ? s(10) : s(14)
                            color: homeTab.cardBg(jHov.containsMouse, jHov.containsMouse)
                            border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                            border.color: homeTab.cardBorder(jHov.containsMouse, jCard.modelData.accent)
                            scale: jHov.pressed ? 0.98 : 1.0
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Behavior on border.color { ColorAnimation { duration: 140 } }
                            Behavior on scale { NumberAnimation { duration: 100 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: s(12)
                                anchors.rightMargin: s(12)
                                spacing: s(10)

                                Rectangle {
                                    width: s(36); height: s(36)
                                    radius: homeTab.brutalUi ? s(8) : s(11)
                                    color: homeTab.brutalUi
                                        ? jCard.modelData.accent
                                        : Qt.alpha(jCard.modelData.accent, jHov.containsMouse ? 0.28 : 0.16)
                                    border.width: homeTab.brutalUi ? homeTab.brutalBorder : 1
                                    border.color: homeTab.brutalUi
                                        ? homeTab.brutalInk
                                        : Qt.alpha(jCard.modelData.accent, jHov.containsMouse ? 0.6 : 0.28)
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: jCard.modelData.icon
                                        color: homeTab.brutalUi ? homeTab.brutalInk : jCard.modelData.accent
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: s(16)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: s(2)
                                    Text {
                                        text: jCard.modelData.title
                                        color: homeTab.brutalUi ? homeTab.brutalInk : ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: s(12)
                                        font.weight: homeTab.brutalUi ? Font.Black : Font.Bold
                                    }
                                    Text {
                                        text: jCard.modelData.desc
                                        color: homeTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: s(10)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Text {
                                    text: "󰅂"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(14)
                                    color: homeTab.brutalUi
                                        ? homeTab.brutalInk
                                        : (jHov.containsMouse ? jCard.modelData.accent : ThemeBackend.overlay0)
                                    opacity: (homeTab.brutalUi || jHov.containsMouse) ? 1.0 : 0.45
                                    transform: Translate {
                                        x: jHov.containsMouse ? s(3) : 0
                                        Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                    }
                                    Behavior on opacity { NumberAnimation { duration: 140 } }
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
}