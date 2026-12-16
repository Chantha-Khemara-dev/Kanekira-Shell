import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"

GuideTab {
    id: hubTab

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { hubTab.cfgRev++; }
        function onSettingsLoaded() { hubTab.cfgRev++; }
        function onRawSettingsChanged() { hubTab.cfgRev++; }
    }

    readonly property bool brutalUi: {
        void hubTab.cfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        return Boolean(gen.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    property string searchText: ""
    property string activeFilter: "all"

    function cardBg(hovered, elevated) {
        if (brutalUi) {
            return hovered ? "#ffffff" : (elevated ? brutalCreamAlt : brutalCream);
        }
        // macOS mode: shared grouped-card material like every other tab —
        // surface0 @ 0.62 made Hub read as dark slabs.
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
        if (active) return Qt.alpha(accent || ThemeBackend.mauve, 0.58);
        if (ThemeBackend.macosBlur) return ThemeBackend.macosCardBorderColor;
        return Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, ThemeBackend.liquidGlass ? 0.13 : 0.08);
    }

    function textOn(col) {
        if (brutalUi) return brutalInk;
        return (typeof ThemeBackend.onColor === "function") ? ThemeBackend.onColor(col) : ThemeBackend.crust;
    }

    function kindLabel(kind) {
        if (kind === "widgets") return "WIDGET";
        if (kind === "themes") return "THEME";
        return "COMPONENT";
    }

    function countForKind(kind) {
        if (kind === "all") return hubTab.catalog.length;
        let c = 0;
        for (let i = 0; i < hubTab.catalog.length; i++) {
            if (hubTab.catalog[i].kind === kind) c++;
        }
        return c;
    }

    readonly property var catalog: [
        { id: "orbit",     kind: "components", title: "Orbit Overview",      author: "Serpantinum", desc: "Spatial Niri workspace navigator with Orbit Studio & Shelf.",     tabKey: "orbit",            icon: "󰖯", accent: "#74c7ec" },
        { id: "dock",      kind: "components", title: "Smart Dock",          author: "Serpantinum", desc: "Auto-hide application dock with pinned apps and hover scale.",    tabKey: "dock",             icon: "󰘔", accent: "#fab387" },
        { id: "launcher",  kind: "components", title: "App Launcher",        author: "Serpantinum", desc: "Fast search launcher with clipboard, emoji, and calculator.",     tabKey: "launcher",         icon: "󰵆", accent: "#89b4fa" },
        { id: "sidebar",   kind: "components", title: "Control Sidebars",    author: "Serpantinum", desc: "Left & right sidebars with media, notifications & quick tools.",  tabKey: "sidebar",          icon: "󰕮", accent: "#cba6f7" },
        { id: "ricelin",   kind: "components", title: "Ricelin Bar",         author: "Serpantinum", desc: "Modular top/side bar islands, chrome & floating pill layouts.",   tabKey: "ricelin",          icon: "󰖲", accent: "#a6e3a1" },
        { id: "widgets",   kind: "widgets",    title: "Desktop Widgets",     author: "Serpantinum", desc: "Clock, weather, music, GitHub, uptime, calendar & snake widgets.",tabKey: "display_widgets",  icon: "󰕰", accent: "#f9e2af" },
        { id: "wallpaper", kind: "themes",     title: "Wallpaper Engine",    author: "Serpantinum", desc: "Static & live video wallpapers with automatic Matugen theming.",  tabKey: "theme_wallpapers", icon: "󰸉", accent: "#f5c2e7" },
        { id: "theme",     kind: "themes",     title: "Themes & Colors",     author: "Serpantinum", desc: "Color palettes, Liquid Glass blur, opacity & corner radius.",     tabKey: "theme",            icon: "󰏘", accent: "#94e2d5" },
        { id: "overlay",   kind: "components", title: "Game Overlay",        author: "Serpantinum", desc: "Performance HUD, FPS monitor, and quick gaming controls.",        tabKey: "overlay",          icon: "󰊗", accent: "#f38ba8" },
        { id: "shortcuts", kind: "widgets",    title: "Keybind Cheat Sheet", author: "Serpantinum", desc: "Browse and search Niri & shell keyboard shortcuts.",           tabKey: "shortcuts",        icon: "󰌌", accent: "#eba0ac" }
    ]

    readonly property var filteredCatalog: {
        const q = hubTab.searchText.trim().toLowerCase();
        return hubTab.catalog.filter(item => {
            const matchFilter = hubTab.activeFilter === "all" || item.kind === hubTab.activeFilter;
            const matchQuery = q.length === 0
                || item.title.toLowerCase().indexOf(q) !== -1
                || item.desc.toLowerCase().indexOf(q) !== -1
                || item.kind.toLowerCase().indexOf(q) !== -1;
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
            spacing: s(14)

            // ── 1. Header ──
            RowLayout {
                Layout.fillWidth: true
                spacing: s(10)

                Rectangle {
                    Layout.preferredWidth: s(34)
                    Layout.preferredHeight: s(34)
                    radius: hubTab.brutalUi ? s(8) : s(10)
                    color: hubTab.brutalUi ? hubTab.brutalYellow : Qt.alpha(ThemeBackend.mauve, 0.18)
                    border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                    border.color: hubTab.brutalUi ? hubTab.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.4)
                    Text {
                        anchors.centerIn: parent
                        text: "󰕮"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(16)
                        color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.mauve
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(1)
                    Text {
                        text: "Module Hub"
                        color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(14)
                        font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                    }
                    Text {
                        text: "Explore & launch built-in Serpantinum components"
                        color: hubTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    implicitWidth: cntTxt.implicitWidth + s(14)
                    implicitHeight: s(24)
                    radius: hubTab.brutalUi ? s(7) : s(12)
                    color: hubTab.brutalUi ? hubTab.brutalTeal : hubTab.cardBg(false, false)
                    border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                    border.color: hubTab.cardBorder(false)
                    Text {
                        id: cntTxt
                        anchors.centerIn: parent
                        text: hubTab.filteredCatalog.length + " / " + hubTab.catalog.length
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(9.5)
                        font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                        color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.subtext1
                    }
                }
            }

            // ── 2. Search Bar ──
            Rectangle {
                Layout.fillWidth: true
                height: s(40)
                radius: hubTab.brutalUi ? s(9) : s(12)
                color: hubTab.cardBg(searchInput.activeFocus, searchInput.activeFocus)
                border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                border.color: hubTab.cardBorder(searchInput.activeFocus || searchInput.text.length > 0, ThemeBackend.mauve)
                Behavior on border.color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: s(12)
                    anchors.rightMargin: s(8)
                    spacing: s(8)

                    Text {
                        text: "󰍉"
                        color: hubTab.brutalUi
                            ? hubTab.brutalInk
                            : (searchInput.activeFocus ? ThemeBackend.mauve : ThemeBackend.subtext0)
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(15)
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        verticalAlignment: TextInput.AlignVCenter
                        color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12)
                        font.weight: hubTab.brutalUi ? Font.DemiBold : Font.Normal
                        selectionColor: hubTab.brutalUi ? hubTab.brutalYellow : Qt.alpha(ThemeBackend.mauve, 0.35)
                        selectedTextColor: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.text
                        selectByMouse: true
                        clip: true
                        onTextChanged: hubTab.searchText = text

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: searchInput.text.length === 0
                            text: "Search widgets, themes, and components…"
                            color: hubTab.brutalUi ? "#6e6257" : ThemeBackend.overlay0
                            font: searchInput.font
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: searchInput.text.length > 0
                        Layout.preferredWidth: s(24)
                        Layout.preferredHeight: s(24)
                        radius: hubTab.brutalUi ? s(6) : s(7)
                        color: hubTab.brutalUi
                            ? (clrMa.containsMouse ? "#ff6b6b" : hubTab.brutalCreamAlt)
                            : (clrMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.24) : Qt.rgba(1, 1, 1, 0.06))
                        border.width: hubTab.brutalUi ? 1.5 : 0
                        border.color: hubTab.brutalInk
                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(11)
                            color: hubTab.brutalUi
                                ? hubTab.brutalInk
                                : (clrMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0)
                        }
                        MouseArea {
                            id: clrMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { searchInput.text = ""; searchInput.forceActiveFocus(); }
                        }
                    }
                }
            }

            // ── 3. Filter Chips with Icons & Counts ──
            Flow {
                Layout.fillWidth: true
                spacing: s(6)

                Repeater {
                    model: [
                        { id: "all",        icon: "󰕮", label: "Everything" },
                        { id: "components", icon: "󰆧", label: "Components" },
                        { id: "widgets",    icon: "󰕰", label: "Widgets" },
                        { id: "themes",     icon: "󰏘", label: "Themes" }
                    ]
                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool active: hubTab.activeFilter === modelData.id
                        height: s(30)
                        width: chipRow.implicitWidth + s(20)
                        radius: hubTab.brutalUi ? s(8) : s(15)
                        color: active
                            ? (hubTab.brutalUi ? hubTab.brutalPurple : ThemeBackend.mauve)
                            : hubTab.cardBg(chipMa.containsMouse, false)
                        border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                        border.color: active
                            ? (hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.mauve)
                            : hubTab.cardBorder(chipMa.containsMouse, ThemeBackend.mauve)
                        Behavior on color { ColorAnimation { duration: 130 } }

                        RowLayout {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: s(5)

                            Text {
                                text: chip.modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(11.5)
                                color: chip.active
                                    ? hubTab.textOn(ThemeBackend.mauve)
                                    : (hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.subtext0)
                            }
                            Text {
                                text: chip.modelData.label
                                color: chip.active
                                    ? hubTab.textOn(ThemeBackend.mauve)
                                    : (hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.text)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10.5)
                                font.weight: (chip.active || hubTab.brutalUi) ? Font.Black : Font.Normal
                            }
                            Rectangle {
                                implicitWidth: cNum.implicitWidth + s(8)
                                implicitHeight: s(16)
                                radius: hubTab.brutalUi ? s(5) : s(8)
                                color: hubTab.brutalUi
                                    ? (chip.active ? hubTab.brutalYellow : "#ede3d7")
                                    : (chip.active
                                        ? Qt.rgba(0, 0, 0, 0.18)
                                        : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))
                                border.width: hubTab.brutalUi ? 1.5 : 0
                                border.color: hubTab.brutalInk
                                Text {
                                    id: cNum
                                    anchors.centerIn: parent
                                    text: hubTab.countForKind(chip.modelData.id)
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(8.5)
                                    font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                                    color: chip.active
                                        ? hubTab.textOn(ThemeBackend.mauve)
                                        : (hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.subtext0)
                                }
                            }
                        }

                        MouseArea {
                            id: chipMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hubTab.activeFilter = chip.modelData.id
                        }
                    }
                }
            }

            // ── 4. Empty State ──
            Rectangle {
                visible: hubTab.filteredCatalog.length === 0
                Layout.fillWidth: true
                implicitHeight: s(130)
                radius: hubTab.brutalUi ? s(10) : s(14)
                color: hubTab.cardBg(false, false)
                border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                border.color: hubTab.cardBorder(false)

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: s(8)
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "󰍉"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(24)
                        color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.overlay0
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: "No matching modules found"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(11.5)
                        font.weight: hubTab.brutalUi ? Font.Black : Font.Normal
                        color: hubTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                    }
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: rstTxt.implicitWidth + s(18)
                        implicitHeight: s(26)
                        radius: hubTab.brutalUi ? s(7) : s(13)
                        color: hubTab.brutalUi ? hubTab.brutalYellow : Qt.alpha(ThemeBackend.mauve, 0.22)
                        border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                        border.color: hubTab.brutalUi ? hubTab.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.5)
                        Text {
                            id: rstTxt
                            anchors.centerIn: parent
                            text: "Reset filters"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(10)
                            font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                            color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.mauve
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                hubTab.activeFilter = "all";
                            }
                        }
                    }
                }
            }

            // ── 5. Responsive Bento Catalog Grid ──
            GridLayout {
                visible: hubTab.filteredCatalog.length > 0
                Layout.fillWidth: true
                columns: mainCol.width >= s(560) ? 2 : 1
                columnSpacing: s(10)
                rowSpacing: s(10)

                Repeater {
                    model: hubTab.filteredCatalog
                    delegate: Rectangle {
                        id: hubCard
                        required property var modelData
                        readonly property bool isLaunch: modelData.tabKey === "orbit"
                        // Rainbow per-card accents (cyan/blue/green…) broke the
                        // shared accent in Settings — use the theme accent like
                        // every other tab; brutal mode keeps the catalog colors.
                        readonly property color accent: hubTab.brutalUi ? modelData.accent : ThemeBackend.mauve

                        Layout.fillWidth: true
                        implicitHeight: cardCol.implicitHeight + s(24)
                        radius: hubTab.brutalUi ? s(10) : s(14)
                        color: hubTab.cardBg(rowHov.containsMouse, rowHov.containsMouse)
                        border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                        border.color: hubTab.cardBorder(rowHov.containsMouse, hubCard.accent)
                        scale: rowHov.pressed ? 0.985 : 1.0
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }
                        Behavior on scale { NumberAnimation { duration: 100 } }

                        ColumnLayout {
                            id: cardCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: s(12)
                            spacing: s(10)

                            // Top Row: Icon + Title + Category Badge
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: s(10)

                                Rectangle {
                                    Layout.preferredWidth: s(40)
                                    Layout.preferredHeight: s(40)
                                    radius: hubTab.brutalUi ? s(8) : s(11)
                                    color: hubTab.brutalUi
                                        ? hubCard.accent
                                        : Qt.alpha(hubCard.accent, rowHov.containsMouse ? 0.28 : 0.16)
                                    border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                                    border.color: hubTab.brutalUi
                                        ? hubTab.brutalInk
                                        : Qt.alpha(hubCard.accent, rowHov.containsMouse ? 0.6 : 0.3)
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: hubCard.modelData.icon
                                        color: hubTab.brutalUi ? hubTab.brutalInk : hubCard.accent
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: s(18)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: s(2)

                                    Text {
                                        Layout.fillWidth: true
                                        text: hubCard.modelData.title
                                        color: hubTab.brutalUi ? hubTab.brutalInk : ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: s(12.5)
                                        font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                                        elide: Text.ElideRight
                                    }

                                    RowLayout {
                                        spacing: s(6)

                                        Rectangle {
                                            implicitWidth: kTag.implicitWidth + s(10)
                                            implicitHeight: s(16)
                                            radius: s(5)
                                            color: hubTab.brutalUi
                                                ? hubCard.accent
                                                : Qt.alpha(hubCard.accent, 0.15)
                                            border.width: hubTab.brutalUi ? 1.5 : 0
                                            border.color: hubTab.brutalInk
                                            Text {
                                                id: kTag
                                                anchors.centerIn: parent
                                                text: hubTab.kindLabel(hubCard.modelData.kind)
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: s(7.5)
                                                font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                                                color: hubTab.brutalUi ? hubTab.brutalInk : hubCard.accent
                                            }
                                        }

                                        Text {
                                            text: "by " + hubCard.modelData.author
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(9)
                                            color: hubTab.brutalUi ? "#6e6257" : ThemeBackend.overlay0
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }

                            // Description
                            Text {
                                Layout.fillWidth: true
                                text: hubCard.modelData.desc
                                color: hubTab.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10.5)
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            // Bottom Action Footer
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: s(6)

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: hubTab.brutalUi ? 1.5 : 1
                                    color: hubTab.brutalUi
                                        ? Qt.alpha(hubTab.brutalInk, 0.25)
                                        : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.06)
                                }

                                Rectangle {
                                    height: s(26)
                                    implicitWidth: actRow.implicitWidth + s(16)
                                    radius: hubTab.brutalUi ? s(7) : s(13)
                                    color: hubTab.brutalUi
                                        ? (rowHov.containsMouse ? hubCard.accent : hubTab.brutalCreamAlt)
                                        : (rowHov.containsMouse
                                            ? hubCard.accent
                                            : Qt.alpha(hubCard.accent, 0.15))
                                    border.width: hubTab.brutalUi ? hubTab.brutalBorder : 1
                                    border.color: hubTab.brutalUi
                                        ? hubTab.brutalInk
                                        : Qt.alpha(hubCard.accent, rowHov.containsMouse ? 0.9 : 0.35)
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    RowLayout {
                                        id: actRow
                                        anchors.centerIn: parent
                                        spacing: s(4)
                                        Text {
                                            text: hubCard.isLaunch ? "Launch" : "Open"
                                            color: hubTab.brutalUi
                                                ? hubTab.brutalInk
                                                : (rowHov.containsMouse ? hubTab.textOn(hubCard.accent) : hubCard.accent)
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(9.5)
                                            font.weight: hubTab.brutalUi ? Font.Black : Font.Bold
                                        }
                                        Text {
                                            text: hubCard.isLaunch ? "󰐊" : "󰅂"
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: s(11)
                                            color: hubTab.brutalUi
                                                ? hubTab.brutalInk
                                                : (rowHov.containsMouse ? hubTab.textOn(hubCard.accent) : hubCard.accent)
                                            transform: Translate {
                                                x: rowHov.containsMouse ? s(2) : 0
                                                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: rowHov
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: hubTab.openItem(hubCard.modelData)
                        }
                    }
                }
            }
        }
    }
}