import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"
import "../reusables/guide"

GuideTab {
    id: popupTabRoot

    readonly property bool isBrutal: ThemeBackend.brutalUi

    property var defaultPopupSettings: ({
        "popupScale": 1.0,
        "panelBelowBar": true,
        "detachPopups": true,
        "panelGapPx": 10,
        "wifiPopupStyle": "native",
        "volumePopupStyle": "native",
        "brightnessPopupStyle": "native",
        "musicPopupStyle": "native",
        "calendarPopupStyle": "native",
        "airpodsPopupStyle": "native",
        "christmasCalendar": true,
        "christmasVolume": true,
        "christmasBrightness": true,
        "christmasNetwork": true,
        "christmasMusic": true,
        "christmasAirpods": true,
        "christmasOsd": true,
        "christmasDock": true,
        "christmasClipboard": true,
        "christmasLauncher": true,
        "christmasWidgets": true,
        "christmasSidebar": true,
        "christmasSyspanel": true,
        "christmasQuickactions": true,
        "christmasLock": true,
        "christmasNotifications": true,
        "christmasWallpaper": true
    })

    property real popupScale: {
        let v = generalSettings.popupScale !== undefined ? Number(generalSettings.popupScale) : 1.0;
        return (isNaN(v) || v <= 0) ? 1.0 : Math.max(0.6, Math.min(1.3, v));
    }
    property bool panelBelowBar: generalSettings.panelBelowBar !== undefined ? Boolean(generalSettings.panelBelowBar) : true
    property bool detachPopups: generalSettings.detachPopups !== undefined ? Boolean(generalSettings.detachPopups) : true
    property int panelGapPx: {
        let v = generalSettings.panelGapPx !== undefined ? Number(generalSettings.panelGapPx) : 10;
        if (isNaN(v) || v < 0 || v > 36) return 10;
        return Math.round(v);
    }

    property string wifiPopupStyle: String(generalSettings.wifiPopupStyle || "native")
    property string volumePopupStyle: String(generalSettings.volumePopupStyle || "native")
    property string brightnessPopupStyle: String(generalSettings.brightnessPopupStyle || "native")
    property string musicPopupStyle: String(generalSettings.musicPopupStyle || "native")
    property string calendarPopupStyle: String(generalSettings.calendarPopupStyle || "native")
    property string airpodsPopupStyle: String(generalSettings.airpodsPopupStyle || "native")

    property int cfgRev: 0

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { popupTabRoot.cfgRev++; }
        function onSettingsLoaded() { popupTabRoot.cfgRev++; }
        function onRawSettingsChanged() { popupTabRoot.cfgRev++; }
    }

    readonly property bool christmasMasterOn: {
        let _ = popupTabRoot.cfgRev;
        if (typeof Config === "undefined" || !Config) return false;
        let theme = Config.getSetting("theme", {}) || {};
        return theme.christmasDecorations === true;
    }

    property bool christmasCalendar: generalSettings.christmasCalendar !== undefined ? Boolean(generalSettings.christmasCalendar) : true
    property bool christmasVolume: generalSettings.christmasVolume !== undefined ? Boolean(generalSettings.christmasVolume) : true
    property bool christmasBrightness: generalSettings.christmasBrightness !== undefined ? Boolean(generalSettings.christmasBrightness) : true
    property bool christmasNetwork: generalSettings.christmasNetwork !== undefined ? Boolean(generalSettings.christmasNetwork) : true
    property bool christmasMusic: generalSettings.christmasMusic !== undefined ? Boolean(generalSettings.christmasMusic) : true
    property bool christmasAirpods: generalSettings.christmasAirpods !== undefined ? Boolean(generalSettings.christmasAirpods) : true
    property bool christmasOsd: generalSettings.christmasOsd !== undefined ? Boolean(generalSettings.christmasOsd) : true
    property bool christmasDock: generalSettings.christmasDock !== undefined ? Boolean(generalSettings.christmasDock) : true
    property bool christmasClipboard: generalSettings.christmasClipboard !== undefined ? Boolean(generalSettings.christmasClipboard) : true
    property bool christmasLauncher: generalSettings.christmasLauncher !== undefined ? Boolean(generalSettings.christmasLauncher) : true
    property bool christmasWidgets: generalSettings.christmasWidgets !== undefined ? Boolean(generalSettings.christmasWidgets) : true
    property bool christmasSidebar: generalSettings.christmasSidebar !== undefined ? Boolean(generalSettings.christmasSidebar) : true
    property bool christmasSyspanel: generalSettings.christmasSyspanel !== undefined ? Boolean(generalSettings.christmasSyspanel) : true
    property bool christmasQuickactions: generalSettings.christmasQuickactions !== undefined ? Boolean(generalSettings.christmasQuickactions) : true
    property bool christmasLock: generalSettings.christmasLock !== undefined ? Boolean(generalSettings.christmasLock) : true
    property bool christmasNotifications: generalSettings.christmasNotifications !== undefined ? Boolean(generalSettings.christmasNotifications) : true
    property bool christmasWallpaper: generalSettings.christmasWallpaper !== undefined ? Boolean(generalSettings.christmasWallpaper) : true

    readonly property var christmasAreas: [
        { area: "calendar", key: "christmasCalendar", icon: "󰃭", title: "Calendar", description: "Christmas decorations on the Calendar popup", keywords: "christmas decor festive calendar popup" },
        { area: "volume", key: "christmasVolume", icon: "󰕾", title: "Volume", description: "Christmas decorations on the Volume popup", keywords: "christmas decor festive volume audio popup" },
        { area: "brightness", key: "christmasBrightness", icon: "󰃠", title: "Brightness", description: "Christmas decorations on the Brightness popup", keywords: "christmas decor festive brightness display popup" },
        { area: "network", key: "christmasNetwork", icon: "󰤨", title: "Wi-Fi / Network", description: "Christmas decorations on the Wi-Fi / Network popup", keywords: "christmas decor festive wifi network bluetooth popup" },
        { area: "music", key: "christmasMusic", icon: "󰎈", title: "Music", description: "Christmas decorations on the Music popup", keywords: "christmas decor festive music media player popup" },
        { area: "airpods", key: "christmasAirpods", icon: "󱡏", title: "AirPods", description: "Christmas decorations on the AirPods popup", keywords: "christmas decor festive airpods headphones popup" },
        { area: "osd", key: "christmasOsd", icon: "󰂹", title: "On-Screen Display", description: "Christmas decorations on the On-Screen Display", keywords: "christmas decor festive osd overlay" },
        { area: "dock", key: "christmasDock", icon: "󰘔", title: "Dock", description: "Christmas decorations on the Dock", keywords: "christmas decor festive dock" },
        { area: "clipboard", key: "christmasClipboard", icon: "󰅌", title: "Clipboard", description: "Christmas decorations on the Clipboard", keywords: "christmas decor festive clipboard" },
        { area: "launcher", key: "christmasLauncher", icon: "󰵆", title: "Launcher", description: "Christmas decorations on the Launcher", keywords: "christmas decor festive launcher app menu" },
        { area: "widgets", key: "christmasWidgets", icon: "󰧑", title: "Sidebar Widgets", description: "Christmas decorations on the Sidebar Widgets", keywords: "christmas decor festive sidebar widgets" },
        { area: "sidebar", key: "christmasSidebar", icon: "󰕮", title: "Left Sidebar", description: "Christmas decorations on the Left Sidebar", keywords: "christmas decor festive left sidebar" },
        { area: "syspanel", key: "christmasSyspanel", icon: "󰒓", title: "System Panel", description: "Christmas decorations on the System Panel", keywords: "christmas decor festive system panel syspanel" },
        { area: "quickactions", key: "christmasQuickactions", icon: "󰡙", title: "Quick Actions", description: "Christmas decorations on the Quick Actions", keywords: "christmas decor festive quick actions" },
        { area: "lock", key: "christmasLock", icon: "󰌾", title: "Lock Screen", description: "Christmas decorations on the Lock Screen", keywords: "christmas decor festive lock screen" },
        { area: "notifications", key: "christmasNotifications", icon: "󰂚", title: "Notifications", description: "Christmas decorations on Notifications", keywords: "christmas decor festive notifications" },
        { area: "wallpaper", key: "christmasWallpaper", icon: "󰸉", title: "Wallpaper Picker", description: "Christmas decorations on the Wallpaper Picker", keywords: "christmas decor festive wallpaper picker" }
    ]

    property string christmasTab: "popups"
    readonly property var christmasPopupAreas: christmasAreas.filter(function(a) { return ["calendar", "volume", "brightness", "network", "music", "airpods", "osd", "notifications"].indexOf(a.area) >= 0; })
    readonly property var christmasPanelAreas: christmasAreas.filter(function(a) { return ["dock", "clipboard", "launcher", "wallpaper"].indexOf(a.area) >= 0; })
    readonly property var christmasSystemAreas: christmasAreas.filter(function(a) { return ["widgets", "sidebar", "syspanel", "quickactions", "lock"].indexOf(a.area) >= 0; })

    property var generalSettings: Config.getSetting("general", defaultPopupSettings)

    readonly property var styleOptions: [
        { id: "native",  label: "Native",  accent: "mauve" },
        { id: "glass",   label: "Glass",   accent: "teal" },
        { id: "solid",   label: "Solid",   accent: "purple" },
        { id: "brutal",  label: "Brutal",  accent: "yellow" },
        { id: "minimal", label: "Minimal", accent: "coral" }
    ]

    function updateGeneralSettings() {
        if (typeof Config !== "undefined" && !Config.dataReady) return;
        let current = Object.assign({}, Config.getSetting("general", defaultPopupSettings));
        current.popupScale = popupTabRoot.popupScale;
        current.panelBelowBar = popupTabRoot.panelBelowBar;
        current.detachPopups = popupTabRoot.detachPopups;
        current.panelGapPx = popupTabRoot.panelGapPx;
        current.wifiPopupStyle = popupTabRoot.wifiPopupStyle;
        current.volumePopupStyle = popupTabRoot.volumePopupStyle;
        current.brightnessPopupStyle = popupTabRoot.brightnessPopupStyle;
        current.musicPopupStyle = popupTabRoot.musicPopupStyle;
        current.calendarPopupStyle = popupTabRoot.calendarPopupStyle;
        current.airpodsPopupStyle = popupTabRoot.airpodsPopupStyle;
        for (let i = 0; i < popupTabRoot.christmasAreas.length; i++) {
            let k = popupTabRoot.christmasAreas[i].key;
            current[k] = popupTabRoot[k];
        }
        Config.setSetting("general", current);
    }

    function ensureChristmasMaster() {
        if (popupTabRoot.christmasMasterOn) return;
        if (typeof Config === "undefined" || !Config || !Config.dataReady) return;
        let t = Object.assign({}, Config.getSetting("theme", {}) || {});
        t.christmasDecorations = true;
        Config.setSetting("theme", t);
    }

    function accentForKey(name) {
        if (name === "yellow") return ThemeBackend.brutalYellow;
        if (name === "teal") return ThemeBackend.brutalTeal;
        if (name === "coral") return ThemeBackend.brutalCoral;
        if (name === "purple") return ThemeBackend.brutalPurple;
        return ThemeBackend.mauve;
    }

    component PopupMiniPreview: Item {
        id: previewRoot
        property string previewStyle: "native"
        property string popupKind: "wifi"
        property color accentColor: ThemeBackend.mauve

        readonly property bool isBrutalPrev: previewStyle === "brutal" || (previewStyle === "native" && popupTabRoot.isBrutal)
        readonly property bool isGlassPrev: previewStyle === "glass"
        readonly property bool isSolidPrev: previewStyle === "solid"
        readonly property bool isMinimalPrev: previewStyle === "minimal"

        implicitWidth: rootObj.s(64)
        implicitHeight: rootObj.s(40)

        Rectangle {
            visible: previewRoot.isBrutalPrev
            x: rootObj.s(3)
            y: rootObj.s(3)
            width: parent.width - rootObj.s(4)
            height: parent.height - rootObj.s(4)
            radius: rootObj.s(6)
            color: ThemeBackend.brutalInk
        }

        Rectangle {
            id: shellRect
            x: previewRoot.isBrutalPrev ? 0 : rootObj.s(1)
            y: previewRoot.isBrutalPrev ? 0 : rootObj.s(1)
            width: parent.width - (previewRoot.isBrutalPrev ? rootObj.s(4) : rootObj.s(2))
            height: parent.height - (previewRoot.isBrutalPrev ? rootObj.s(4) : rootObj.s(2))
            radius: previewRoot.isMinimalPrev ? rootObj.s(4) : (previewRoot.isBrutalPrev ? rootObj.s(6) : rootObj.s(8))
            color: previewRoot.isBrutalPrev
                ? ThemeBackend.brutalCream
                : (previewRoot.isGlassPrev
                    ? Qt.alpha(ThemeBackend.surface0, 0.45)
                    : (previewRoot.isSolidPrev
                        ? ThemeBackend.mantle
                        : (previewRoot.isMinimalPrev
                            ? Qt.alpha(ThemeBackend.base, 0.92)
                            : Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity))))
            border.width: previewRoot.isBrutalPrev
                ? ThemeBackend.brutalBorderWidth
                : (previewRoot.isGlassPrev ? 1 : (previewRoot.isMinimalPrev ? 1 : 1))
            border.color: previewRoot.isBrutalPrev
                ? ThemeBackend.brutalInk
                : (previewRoot.isGlassPrev
                    ? Qt.alpha(ThemeBackend.text, 0.25)
                    : (previewRoot.isMinimalPrev
                        ? Qt.alpha(ThemeBackend.surface2, 0.5)
                        : Qt.alpha(ThemeBackend.surface2, 0.8)))

            Column {
                anchors.fill: parent
                anchors.margins: rootObj.s(5)
                spacing: rootObj.s(3)

                Row {
                    width: parent.width
                    spacing: rootObj.s(3)

                    Rectangle {
                        width: rootObj.s(8)
                        height: rootObj.s(8)
                        radius: previewRoot.isBrutalPrev ? rootObj.s(2) : width / 2
                        color: previewRoot.isBrutalPrev ? previewRoot.accentColor : ThemeBackend.mauve
                        border.width: previewRoot.isBrutalPrev ? 1 : 0
                        border.color: ThemeBackend.brutalInk
                    }

                    Rectangle {
                        width: parent.width - rootObj.s(11)
                        height: rootObj.s(4)
                        anchors.verticalCenter: parent.verticalCenter
                        radius: rootObj.s(2)
                        color: previewRoot.isBrutalPrev ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.text, 0.75)
                    }
                }

                Rectangle {
                    width: parent.width
                    height: rootObj.s(6)
                    radius: rootObj.s(3)
                    color: previewRoot.isBrutalPrev ? ThemeBackend.brutalYellow : Qt.alpha(ThemeBackend.surface1, 0.9)
                    border.width: previewRoot.isBrutalPrev ? 1 : 0
                    border.color: ThemeBackend.brutalInk

                    Rectangle {
                        width: parent.width * 0.62
                        height: parent.height
                        radius: parent.radius
                        color: previewRoot.isBrutalPrev ? previewRoot.accentColor : ThemeBackend.mauve
                    }
                }

                Row {
                    width: parent.width
                    spacing: rootObj.s(3)

                    Rectangle {
                        width: parent.width * 0.45
                        height: rootObj.s(5)
                        radius: rootObj.s(2)
                        color: previewRoot.isBrutalPrev ? ThemeBackend.brutalTeal : Qt.alpha(ThemeBackend.surface2, 0.7)
                    }
                    Rectangle {
                        width: parent.width * 0.45
                        height: rootObj.s(5)
                        radius: rootObj.s(2)
                        color: previewRoot.isBrutalPrev ? ThemeBackend.brutalCoral : Qt.alpha(ThemeBackend.surface2, 0.45)
                    }
                }
            }
        }
    }

    component PopupStylePickerRow: SettingsRow {
        id: pickerRow
        property string currentStyle: "native"
        property string popupKind: "wifi"
        property color badgeAccent: ThemeBackend.brutalYellow
        signal stylePicked(string newStyle)

        rootObj: popupTabRoot.rootObj

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: rootObj.s(8)

            PopupMiniPreview {
                previewStyle: pickerRow.currentStyle
                popupKind: pickerRow.popupKind
                accentColor: pickerRow.badgeAccent
            }

            Row {
                spacing: rootObj.s(5)

                Repeater {
                    model: popupTabRoot.styleOptions

                    delegate: Item {
                        id: tileWrap
                        required property var modelData
                        readonly property bool selected: pickerRow.currentStyle === modelData.id
                        readonly property color tileAccent: popupTabRoot.accentForKey(modelData.accent)

                        width: tileLabel.implicitWidth + rootObj.s(16) + (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                        height: rootObj.s(26) + (popupTabRoot.isBrutal ? rootObj.s(3) : 0)

                        Rectangle {
                            visible: popupTabRoot.isBrutal
                            x: rootObj.s(2)
                            y: rootObj.s(2)
                            width: tileBody.width
                            height: tileBody.height
                            radius: tileBody.radius
                            color: ThemeBackend.brutalInk
                        }

                        Rectangle {
                            id: tileBody
                            x: popupTabRoot.isBrutal ? (tileMouse.pressed ? rootObj.s(2) : 0) : 0
                            y: popupTabRoot.isBrutal ? (tileMouse.pressed ? rootObj.s(2) : 0) : 0
                            width: tileWrap.width - (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                            height: tileWrap.height - (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                            radius: popupTabRoot.isBrutal ? rootObj.s(6) : rootObj.s(7)
                            color: popupTabRoot.isBrutal
                                ? (tileWrap.selected ? tileWrap.tileAccent : (tileMouse.containsMouse ? ThemeBackend.brutalYellow : ThemeBackend.brutalCream))
                                : (tileWrap.selected ? ThemeBackend.mauve : (tileMouse.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0))
                            border.width: popupTabRoot.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                            border.color: popupTabRoot.isBrutal
                                ? ThemeBackend.brutalInk
                                : (tileWrap.selected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface2, 0.7))

                            Behavior on x { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
                            Behavior on y { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: tileLabel
                                anchors.centerIn: parent
                                text: tileWrap.modelData.label
                                font.pixelSize: rootObj.s(11)
                                font.weight: tileWrap.selected || popupTabRoot.isBrutal ? Font.Bold : Font.Medium
                                color: popupTabRoot.isBrutal
                                    ? ThemeBackend.brutalInk
                                    : (tileWrap.selected ? ThemeBackend.crust : ThemeBackend.text)
                            }
                        }

                        MouseArea {
                            id: tileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (pickerRow.currentStyle !== tileWrap.modelData.id) {
                                    pickerRow.stylePicked(tileWrap.modelData.id);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    component ChristmasMiniDemo: Item {
        id: demoRoot
        property bool decorOn: false
        property string iconGlyph: ""

        implicitWidth: rootObj.s(72)
        implicitHeight: rootObj.s(44)

        Rectangle {
            visible: popupTabRoot.isBrutal
            x: rootObj.s(3)
            y: rootObj.s(3)
            width: parent.width - rootObj.s(4)
            height: parent.height - rootObj.s(4)
            radius: rootObj.s(6)
            color: ThemeBackend.brutalInk
            opacity: demoRoot.decorOn ? 1.0 : 0.55
            Behavior on opacity { NumberAnimation { duration: 140 } }
        }

        Rectangle {
            id: demoShell
            x: popupTabRoot.isBrutal ? 0 : rootObj.s(1)
            y: popupTabRoot.isBrutal ? 0 : rootObj.s(1)
            width: parent.width - (popupTabRoot.isBrutal ? rootObj.s(4) : rootObj.s(2))
            height: parent.height - (popupTabRoot.isBrutal ? rootObj.s(4) : rootObj.s(2))
            radius: popupTabRoot.isBrutal ? rootObj.s(6) : rootObj.s(8)
            color: popupTabRoot.isBrutal ? ThemeBackend.brutalCream : Qt.alpha(ThemeBackend.surface0, 0.9)
            border.width: popupTabRoot.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.8)
            opacity: demoRoot.decorOn ? 1.0 : 0.55
            clip: true

            Behavior on opacity { NumberAnimation { duration: 140 } }

            Text {
                anchors.centerIn: parent
                text: demoRoot.iconGlyph
                font.pixelSize: rootObj.s(15)
                color: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
            }

            Item {
                anchors.fill: parent
                visible: demoRoot.decorOn

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: rootObj.s(4)
                    anchors.rightMargin: rootObj.s(4)
                    anchors.topMargin: rootObj.s(4)
                    height: rootObj.s(1.5)
                    radius: height / 2
                    color: Festive.green
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: rootObj.s(5.5)
                    spacing: rootObj.s(5)

                    Repeater {
                        model: 6
                        delegate: Rectangle {
                            required property int index
                            width: rootObj.s(5)
                            height: rootObj.s(5)
                            radius: width / 2
                            color: {
                                let m = index % 4;
                                if (m === 0) return Festive.red;
                                if (m === 1) return Festive.gold;
                                if (m === 2) return Festive.green;
                                return Festive.blue;
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: rootObj.s(6)
                    anchors.bottomMargin: rootObj.s(4)
                    width: rootObj.s(4)
                    height: rootObj.s(4)
                    radius: width / 2
                    color: Festive.snow
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.blue, 0.35)
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: rootObj.s(3)
                    width: rootObj.s(4)
                    height: rootObj.s(4)
                    radius: width / 2
                    color: Festive.snow
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.blue, 0.35)
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: rootObj.s(6)
                    anchors.bottomMargin: rootObj.s(4)
                    width: rootObj.s(4)
                    height: rootObj.s(4)
                    radius: width / 2
                    color: Festive.snow
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.blue, 0.35)
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: rootObj.s(6)
                    anchors.topMargin: rootObj.s(4)
                    width: rootObj.s(4)
                    height: rootObj.s(4)
                    radius: width / 2
                    color: Festive.green
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.rightMargin: rootObj.s(3)
                    anchors.topMargin: rootObj.s(3)
                    width: rootObj.s(5)
                    height: rootObj.s(5)
                    radius: width / 2
                    color: Festive.red
                }
            }
        }
    }

    component ChristmasAreaRow: SettingsRow {
        id: christmasPickerRow
        property var areaData: ({})
        readonly property bool areaOn: Boolean(popupTabRoot[areaData.key])
        readonly property bool decorShown: popupTabRoot.christmasMasterOn && areaOn

        rootObj: popupTabRoot.rootObj
        settingId: "general_" + areaData.key
        searchKeywords: areaData.keywords
        icon: areaData.icon
        title: areaData.title
        description: areaData.description

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: rootObj.s(10)

            ChristmasMiniDemo {
                decorOn: christmasPickerRow.decorShown
                iconGlyph: christmasPickerRow.areaData.icon || ""
            }

            Row {
                spacing: rootObj.s(5)

                Repeater {
                    model: [
                        { id: false, label: "Off" },
                        { id: true,  label: "On" }
                    ]

                    delegate: Item {
                        id: xTileWrap
                        required property var modelData
                        readonly property bool isOnTile: modelData.id === true
                        readonly property bool selected: isOnTile ? christmasPickerRow.areaOn : !christmasPickerRow.areaOn
                        readonly property color selectedFill: isOnTile
                            ? (popupTabRoot.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.mauve)
                            : (popupTabRoot.isBrutal ? ThemeBackend.brutalCoral : ThemeBackend.surface2)

                        width: xTileLabel.implicitWidth + rootObj.s(16) + (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                        height: rootObj.s(26) + (popupTabRoot.isBrutal ? rootObj.s(3) : 0)

                        Rectangle {
                            visible: popupTabRoot.isBrutal
                            x: rootObj.s(2)
                            y: rootObj.s(2)
                            width: xTileBody.width
                            height: xTileBody.height
                            radius: xTileBody.radius
                            color: ThemeBackend.brutalInk
                        }

                        Rectangle {
                            id: xTileBody
                            x: popupTabRoot.isBrutal ? (xTileMouse.pressed ? rootObj.s(2) : 0) : 0
                            y: popupTabRoot.isBrutal ? (xTileMouse.pressed ? rootObj.s(2) : 0) : 0
                            width: xTileWrap.width - (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                            height: xTileWrap.height - (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                            radius: popupTabRoot.isBrutal ? rootObj.s(6) : rootObj.s(7)
                            color: popupTabRoot.isBrutal
                                ? (xTileWrap.selected ? xTileWrap.selectedFill : (xTileMouse.containsMouse ? ThemeBackend.brutalYellow : ThemeBackend.brutalCream))
                                : (xTileWrap.selected ? xTileWrap.selectedFill : (xTileMouse.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0))
                            border.width: popupTabRoot.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                            border.color: popupTabRoot.isBrutal
                                ? ThemeBackend.brutalInk
                                : (xTileWrap.selected ? xTileWrap.selectedFill : Qt.alpha(ThemeBackend.surface2, 0.7))

                            Behavior on x { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
                            Behavior on y { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: xTileLabel
                                anchors.centerIn: parent
                                text: xTileWrap.modelData.label
                                font.pixelSize: rootObj.s(11)
                                font.weight: xTileWrap.selected || popupTabRoot.isBrutal ? Font.Bold : Font.Medium
                                color: popupTabRoot.isBrutal
                                    ? ThemeBackend.brutalInk
                                    : (xTileWrap.selected && xTileWrap.isOnTile ? ThemeBackend.crust : ThemeBackend.text)
                            }
                        }

                        MouseArea {
                            id: xTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (xTileWrap.selected) return;
                                if (xTileWrap.isOnTile) {
                                    popupTabRoot.ensureChristmasMaster();
                                    popupTabRoot[christmasPickerRow.areaData.key] = true;
                                } else {
                                    popupTabRoot[christmasPickerRow.areaData.key] = false;
                                }
                                popupTabRoot.updateGeneralSettings();
                            }
                        }
                    }
                }
            }
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: settingsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: rootObj.s(8)

            SettingsBlob {
                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_popupScale"
                    searchKeywords: "popup scale size floating popups"
                    icon: "󰈟"
                    title: "Popup size / Scale"
                    description: "Scale of floating popups (Wi-Fi, Volume, Music, Brightness, Calendar)"

                    Draggable {
                        id: popupScaleSlider
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(18)
                        from: 60
                        to: 130
                        stepSize: 5
                        defaultValue: 100
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v) + "%" }
                        value: popupScale * 100
                        backgroundColor: popupTabRoot.isBrutal ? ThemeBackend.brutalCream : ThemeBackend.surface0
                        accentColor: popupTabRoot.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                        handleColor: popupTabRoot.isBrutal ? ThemeBackend.brutalYellow : ThemeBackend.text
                        handleBorderColor: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mantle
                        onMoved: function(val) {
                            let rounded = Math.round(val / 5) * 5;
                            let v = rounded / 100.0;
                            if (popupScale !== v) {
                                popupScale = v;
                                updateGeneralSettings();
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_detachPopups"
                    searchKeywords: "detach popups from bar floating panels"
                    icon: "󰘖"
                    title: "Detach popups from bar"
                    description: "Keep calendar and bar popups floating with a gap below the bar"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: detachPopups
                        accentColor: popupTabRoot.isBrutal ? ThemeBackend.brutalYellow : ThemeBackend.mauve
                        baseColor: popupTabRoot.isBrutal ? ThemeBackend.brutalCream : ThemeBackend.surface1
                        handleColor: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.crust
                        handleOffColor: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        onToggled: function(c) {
                            detachPopups = c;
                            updateGeneralSettings();
                        }
                    }
                }

                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_panelBelowBar"
                    searchKeywords: "panels stop below the bar system notifications"
                    icon: "󰌾"
                    title: "Panels stop below the bar"
                    description: "System and notification panels start below the bar instead of covering it"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: panelBelowBar
                        accentColor: popupTabRoot.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                        baseColor: popupTabRoot.isBrutal ? ThemeBackend.brutalCream : ThemeBackend.surface1
                        handleColor: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.crust
                        handleOffColor: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        onToggled: function(c) {
                            panelBelowBar = c;
                            updateGeneralSettings();
                        }
                    }
                }

                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_panelGapPx"
                    searchKeywords: "panel spacing gap between floating panels and the bar"
                    icon: "󰘖"
                    title: "Panel spacing"
                    description: "Gap between floating panels and the bar (px)"

                    Draggable {
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(18)
                        from: 0
                        to: 36
                        stepSize: 1
                        defaultValue: 10
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v).toString() + "px" }
                        value: panelGapPx
                        backgroundColor: popupTabRoot.isBrutal ? ThemeBackend.brutalCream : ThemeBackend.surface0
                        accentColor: popupTabRoot.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.mauve
                        handleColor: popupTabRoot.isBrutal ? ThemeBackend.brutalYellow : ThemeBackend.text
                        handleBorderColor: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mantle
                        onMoved: function(v) {
                            let nv = Math.round(v);
                            if (panelGapPx !== nv) {
                                panelGapPx = nv;
                                updateGeneralSettings();
                            }
                        }
                    }
                }
            }

            Text {
                Layout.leftMargin: rootObj.s(6)
                Layout.topMargin: rootObj.s(4)
                text: "Popup Styles"
                font.pixelSize: rootObj.s(13)
                font.weight: Font.Bold
                color: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
            }

            SettingsBlob {
                PopupStylePickerRow {
                    settingId: "general_wifiPopupStyle"
                    searchKeywords: "wifi network bluetooth popup style theme"
                    icon: "󰤨"
                    title: "Wi-Fi / Network"
                    description: "Visual shell style for the Network & Bluetooth popup"
                    popupKind: "wifi"
                    badgeAccent: ThemeBackend.brutalTeal
                    currentStyle: popupTabRoot.wifiPopupStyle
                    onStylePicked: function(s) {
                        popupTabRoot.wifiPopupStyle = s;
                        popupTabRoot.updateGeneralSettings();
                    }
                }

                PopupStylePickerRow {
                    settingId: "general_volumePopupStyle"
                    searchKeywords: "volume audio popup style theme"
                    icon: "󰕾"
                    title: "Volume"
                    description: "Visual shell style for the Volume popup"
                    popupKind: "volume"
                    badgeAccent: ThemeBackend.brutalPurple
                    currentStyle: popupTabRoot.volumePopupStyle
                    onStylePicked: function(s) {
                        popupTabRoot.volumePopupStyle = s;
                        popupTabRoot.updateGeneralSettings();
                    }
                }

                PopupStylePickerRow {
                    settingId: "general_brightnessPopupStyle"
                    searchKeywords: "brightness display popup style theme"
                    icon: "󰃠"
                    title: "Brightness"
                    description: "Visual shell style for the Brightness popup"
                    popupKind: "brightness"
                    badgeAccent: ThemeBackend.brutalYellow
                    currentStyle: popupTabRoot.brightnessPopupStyle
                    onStylePicked: function(s) {
                        popupTabRoot.brightnessPopupStyle = s;
                        popupTabRoot.updateGeneralSettings();
                    }
                }

                PopupStylePickerRow {
                    settingId: "general_musicPopupStyle"
                    searchKeywords: "music media player popup style theme"
                    icon: "󰎈"
                    title: "Music"
                    description: "Visual shell style for the Music player popup"
                    popupKind: "music"
                    badgeAccent: ThemeBackend.brutalCoral
                    currentStyle: popupTabRoot.musicPopupStyle
                    onStylePicked: function(s) {
                        popupTabRoot.musicPopupStyle = s;
                        popupTabRoot.updateGeneralSettings();
                    }
                }

                PopupStylePickerRow {
                    settingId: "general_calendarPopupStyle"
                    searchKeywords: "calendar date clock popup style theme"
                    icon: "󰃭"
                    title: "Calendar"
                    description: "Visual shell style for the Calendar popup"
                    popupKind: "calendar"
                    badgeAccent: ThemeBackend.brutalTeal
                    currentStyle: popupTabRoot.calendarPopupStyle
                    onStylePicked: function(s) {
                        popupTabRoot.calendarPopupStyle = s;
                        popupTabRoot.updateGeneralSettings();
                    }
                }

                PopupStylePickerRow {
                    settingId: "general_airpodsPopupStyle"
                    searchKeywords: "airpods headphones bluetooth popup style theme"
                    icon: "󱡏"
                    title: "AirPods"
                    description: "Visual shell style for the AirPods popup"
                    popupKind: "airpods"
                    badgeAccent: ThemeBackend.brutalPurple
                    currentStyle: popupTabRoot.airpodsPopupStyle
                    onStylePicked: function(s) {
                        popupTabRoot.airpodsPopupStyle = s;
                        popupTabRoot.updateGeneralSettings();
                    }
                }
            }

            Text {
                Layout.leftMargin: rootObj.s(6)
                Layout.topMargin: rootObj.s(4)
                text: "Christmas Decor"
                font.pixelSize: rootObj.s(13)
                font.weight: Font.Bold
                color: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
            }

            Text {
                visible: !popupTabRoot.christmasMasterOn
                Layout.fillWidth: true
                Layout.leftMargin: rootObj.s(6)
                Layout.rightMargin: rootObj.s(6)
                wrapMode: Text.WordWrap
                text: "Christmas master switch is off (Settings > Theme). Turning a toggle on here enables Christmas decorations too."
                font.pixelSize: rootObj.s(11)
                color: popupTabRoot.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext0
            }

            Row {
                Layout.leftMargin: rootObj.s(6)
                spacing: rootObj.s(6)

                Repeater {
                    model: [
                        { id: "popups", label: "Popups" },
                        { id: "panels", label: "Panels" },
                        { id: "system", label: "Widgets & System" }
                    ]

                    delegate: Item {
                        id: tabTileWrap
                        required property var modelData
                        readonly property bool selected: popupTabRoot.christmasTab === modelData.id

                        width: tabTileLabel.implicitWidth + rootObj.s(16) + (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                        height: rootObj.s(26) + (popupTabRoot.isBrutal ? rootObj.s(3) : 0)

                        Rectangle {
                            visible: popupTabRoot.isBrutal
                            x: rootObj.s(2)
                            y: rootObj.s(2)
                            width: tabTileBody.width
                            height: tabTileBody.height
                            radius: tabTileBody.radius
                            color: ThemeBackend.brutalInk
                        }

                        Rectangle {
                            id: tabTileBody
                            x: popupTabRoot.isBrutal ? (tabTileMouse.pressed ? rootObj.s(2) : 0) : 0
                            y: popupTabRoot.isBrutal ? (tabTileMouse.pressed ? rootObj.s(2) : 0) : 0
                            width: tabTileWrap.width - (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                            height: tabTileWrap.height - (popupTabRoot.isBrutal ? rootObj.s(3) : 0)
                            radius: popupTabRoot.isBrutal ? rootObj.s(6) : rootObj.s(7)
                            color: popupTabRoot.isBrutal
                                ? (tabTileWrap.selected ? ThemeBackend.brutalYellow : (tabTileMouse.containsMouse ? ThemeBackend.brutalTeal : ThemeBackend.brutalCream))
                                : (tabTileWrap.selected ? ThemeBackend.mauve : (tabTileMouse.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0))
                            border.width: popupTabRoot.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                            border.color: popupTabRoot.isBrutal
                                ? ThemeBackend.brutalInk
                                : (tabTileWrap.selected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface2, 0.7))

                            Behavior on x { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
                            Behavior on y { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
                            Behavior on color { ColorAnimation { duration: 120 } }

                            Text {
                                id: tabTileLabel
                                anchors.centerIn: parent
                                text: tabTileWrap.modelData.label
                                font.pixelSize: rootObj.s(11)
                                font.weight: tabTileWrap.selected || popupTabRoot.isBrutal ? Font.Bold : Font.Medium
                                color: popupTabRoot.isBrutal
                                    ? ThemeBackend.brutalInk
                                    : (tabTileWrap.selected ? ThemeBackend.crust : ThemeBackend.text)
                            }
                        }

                        MouseArea {
                            id: tabTileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (popupTabRoot.christmasTab !== tabTileWrap.modelData.id) {
                                    popupTabRoot.christmasTab = tabTileWrap.modelData.id;
                                }
                            }
                        }
                    }
                }
            }

            SettingsBlob {
                visible: popupTabRoot.christmasTab === "popups"

                Repeater {
                    model: popupTabRoot.christmasPopupAreas
                    delegate: ChristmasAreaRow {
                        required property var modelData
                        areaData: modelData
                    }
                }
            }

            SettingsBlob {
                visible: popupTabRoot.christmasTab === "panels"

                Repeater {
                    model: popupTabRoot.christmasPanelAreas
                    delegate: ChristmasAreaRow {
                        required property var modelData
                        areaData: modelData
                    }
                }
            }

            SettingsBlob {
                visible: popupTabRoot.christmasTab === "system"

                Repeater {
                    model: popupTabRoot.christmasSystemAreas
                    delegate: ChristmasAreaRow {
                        required property var modelData
                        areaData: modelData
                    }
                }
            }
        }
    }
}
