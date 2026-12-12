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
        "airpodsPopupStyle": "native"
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
        Config.setSetting("general", current);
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
        }
    }
}
