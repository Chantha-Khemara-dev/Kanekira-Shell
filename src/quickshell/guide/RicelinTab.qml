import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/inputs"

GuideTab {
    id: ricelinTab

    property int cfgRev: 0
    property int win11CfgRev: 0
    property var win11Data: ({})
    property string pillCategory: "all"

    // Shared brutal palette for this tab's raw cards/chips (SettingsBlob is
    // not used here), mirroring the rest of the settings pages.
    // macOS mode uses the shared grouped-card material (same as
    // SettingsBlob/SettingsRow) — surface0 @ 0.55 made this tab read as a
    // dark slab next to every other Settings tab.
    readonly property color bCardBg: isBrutal ? brutalCreamAlt : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55))
    readonly property color bCardBorder: isBrutal ? brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))
    readonly property color bChipBg: isBrutal ? brutalCream : ThemeBackend.surface1
    readonly property color bChipBorder: isBrutal ? brutalInk : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)
    readonly property color bFg: isBrutal ? brutalInk : ThemeBackend.text
    readonly property color bFgSub: isBrutal ? brutalInkSub : ThemeBackend.subtext0

    FileView {
        id: win11ConfigFile
        path: Quickshell.env("HOME") + "/.config/serpantinum/win11-config.json"
        watchChanges: true
        onLoaded: {
            try {
                ricelinTab.win11Data = JSON.parse(win11ConfigFile.text() || "{}");
            } catch (e) {
                ricelinTab.win11Data = {};
            }
            ricelinTab.win11CfgRev++;
        }
        onFileChanged: win11ConfigFile.reload()
    }

    function getPill(path, fallback) {
        void ricelinTab.win11CfgRev;
        let cur = ricelinTab.win11Data;
        if (!cur || typeof cur !== "object") return fallback;
        const fullPath = path.startsWith("bar.") ? ("material." + path) : ("material.bar.pill." + path);
        const parts = fullPath.split(".");
        for (let i = 0; i < parts.length; i++) {
            if (!cur || typeof cur !== "object" || cur[parts[i]] === undefined || cur[parts[i]] === null)
                return fallback;
            cur = cur[parts[i]];
        }
        return cur;
    }

    function setPill(path, val) {
        let rootObj = {};
        try {
            rootObj = JSON.parse(win11ConfigFile.text() || JSON.stringify(ricelinTab.win11Data || {}));
        } catch (e) {
            rootObj = {};
        }
        const fullPath = path.startsWith("bar.") ? ("material." + path) : ("material.bar.pill." + path);
        const parts = fullPath.split(".");
        let cur = rootObj;
        for (let i = 0; i < parts.length - 1; i++) {
            if (!cur[parts[i]] || typeof cur[parts[i]] !== "object")
                cur[parts[i]] = {};
            cur = cur[parts[i]];
        }
        cur[parts[parts.length - 1]] = val;
        ricelinTab.win11Data = rootObj;
        ricelinTab.win11CfgRev++;
        win11ConfigFile.setText(JSON.stringify(rootObj, null, 2));
    }

    Connections {
        target: Config
        ignoreUnknownSignals: true
        function onRawSettingsChanged() { ricelinTab.cfgRev++; }
        function onSettingsLoaded() { ricelinTab.cfgRev++; }
    }

    function getBar(key, fallback) {
        void ricelinTab.cfgRev;
        const b = Config.getSetting("bar", {});
        return (b && b[key] !== undefined && b[key] !== null) ? b[key] : fallback;
    }

    function setBar(key, val) {
        let b = Object.assign({}, Config.getSetting("bar", {}));
        b[key] = val;
        Config.setSetting("bar", b);
        ricelinTab.cfgRev++;
    }

    function setBarPatch(patch) {
        let b = Object.assign({}, Config.getSetting("bar", {}));
        for (const k in patch) b[k] = patch[k];
        Config.setSetting("bar", b);
        ricelinTab.cfgRev++;
    }

    readonly property bool barEnabled: Boolean(getBar("enabled", true))
    readonly property string barEngine: String(getBar("engine", "serpantinum"))
    readonly property string barStyle: {
        const s = getBar("style", "modular");
        return typeof s === "string" ? s : "modular";
    }
    readonly property string barPosition: String(getBar("position", "top"))
    readonly property string cornerStyle: String(getBar("cornerStyle", "float"))
    readonly property int barRounding: Number(getBar("rounding", -1))
    readonly property int barHeight: Number(getBar("height", 35))
    readonly property int barWidth: Number(getBar("width", 100))
    readonly property int barOpacity: Number(getBar("opacity", 70))
    readonly property bool barFloating: Boolean(getBar("floating", true))
    readonly property bool barDistinctPills: Boolean(getBar("distinctPills", true))
    readonly property bool barAutohide: Boolean(getBar("autohide", false))
    readonly property bool barCenterByEdges: Boolean(getBar("centerByEdges", true))

    component RicelinRow: RowLayout {
        property string icon: "󰖲"
        property color iconColor: "#a6e3a1"
        property string label: ""
        property string desc: ""
        default property alias control: ctrlSlot.data

        Layout.fillWidth: true
        spacing: s(10)

        Rectangle {
            width: s(30); height: s(30); radius: ricelinTab.isBrutal ? s(7) : s(15)
            color: ricelinTab.isBrutal ? iconColor : Qt.alpha(iconColor, 0.16)
            Text { anchors.centerIn: parent; text: icon; color: ricelinTab.isBrutal ? Qt.darker(iconColor, 1.7) : iconColor; font.family: ThemeBackend.iconFont; font.pixelSize: s(14) }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(1)
            Text { text: label; color: ricelinTab.bFg; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true }
            Text { visible: desc.length > 0; text: desc; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); elide: Text.ElideRight; Layout.fillWidth: true }
        }

        Row {
            id: ctrlSlot
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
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

            // 1. Bar Style & Position
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: stCol.implicitHeight + s(24)
                radius: ricelinTab.isBrutal ? s(9) : s(14)
                color: ricelinTab.bCardBg
                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                border.color: ricelinTab.bCardBorder

                ColumnLayout {
                    id: stCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(10)

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: "Ricelin Bar & Island Style"
                            color: ricelinTab.bFg
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(12.5)
                            font.bold: true
                        }
                        Rectangle {
                            visible: ricelinTab.barEngine === "serpantinum"
                            height: s(28); width: modBtnTxt.implicitWidth + s(18); radius: ricelinTab.isBrutal ? s(7) : s(14)
                            color: ricelinTab.isBrutal ? ricelinTab.bChipBg : ThemeBackend.surface1
                            border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                            border.color: ricelinTab.isBrutal ? ricelinTab.brutalInk : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.12)
                            Text { id: modBtnTxt; anchors.centerIn: parent; text: "Edit Bar Modules →"; color: ricelinTab.isBrutal ? ricelinTab.brutalInk : ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10.5); font.bold: true }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: if (ricelinTab.rootObj && typeof ricelinTab.rootObj.openTabByKey === "function") ricelinTab.rootObj.openTabByKey("bar_modules")
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Bar Engine:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: "serpantinum", label: "Serpantinum Bar" },
                                { id: "iris",        label: "Pill Bar" }
                            ]
                            Rectangle {
                                id: engBtn
                                required property var modelData
                                readonly property bool active: ricelinTab.barEngine === modelData.id
                                Layout.fillWidth: true
                                height: s(32)
                                radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: engBtn.modelData.label; color: engBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: engBtn.active }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (engBtn.modelData.id === "iris") {
                                            ricelinTab.setPill("bar.appearanceStyle", "pill");
                                        }
                                        ricelinTab.setBar("engine", engBtn.modelData.id);
                                    }
                                }
                            }
                        }
                    }

                    RicelinRow {
                        icon: "󰍜"; iconColor: "#a6e3a1"
                        label: "Enable Status Bar"
                        desc: "Show or hide the active status bar engine"
                        Toggle { checked: ricelinTab.barEnabled; accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setBar("enabled", val); } }
                    }

                    RowLayout {
                        visible: ricelinTab.barEngine === "iris"
                        Layout.fillWidth: true
                        spacing: s(6)
                        Repeater {
                            model: [
                                { id: "all",    label: "All" },
                                { id: "layout", label: "Layout" },
                                { id: "sizing", label: "Sizing" },
                                { id: "media",  label: "Clock & Media" },
                                { id: "faces",  label: "Faces & Soul" }
                            ]
                            Rectangle {
                                id: catBtn
                                required property var modelData
                                readonly property bool active: ricelinTab.pillCategory === modelData.id
                                Layout.fillWidth: true
                                height: s(28)
                                radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: catBtn.modelData.label; color: catBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(10.5); font.bold: catBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.pillCategory = catBtn.modelData.id }
                            }
                        }
                    }

                    GridLayout {
                        visible: ricelinTab.barEngine === "serpantinum"
                        Layout.fillWidth: true
                        columns: mainCol.width >= s(540) ? 3 : 1
                        columnSpacing: s(8)
                        rowSpacing: s(8)

                        Repeater {
                            model: [
                                { id: "modular", label: "Modular Islands", icon: "󰖲" },
                                { id: "solid",   label: "Solid Bar",       icon: "󰍜" },
                                { id: "fill",    label: "Full Fill",       icon: "󰘔" }
                            ]
                            Rectangle {
                                id: bBtn
                                required property var modelData
                                readonly property bool active: ricelinTab.barStyle === modelData.id
                                Layout.fillWidth: true
                                height: s(40)
                                radius: s(10)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: s(6)
                                    Text { text: bBtn.modelData.icon; color: bBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.iconFont; font.pixelSize: s(13) }
                                    Text { text: bBtn.modelData.label; color: bBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: bBtn.active }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setBar("style", bBtn.modelData.id) }
                            }
                        }
                    }

                    RowLayout {
                        visible: ricelinTab.barEngine === "serpantinum"
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Position:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: "top",    label: "↑ Top" },
                                { id: "left",   label: "← Left" },
                                { id: "bottom", label: "↓ Bottom" },
                                { id: "right",  label: "→ Right" }
                            ]
                            Rectangle {
                                id: posBtn
                                required property var modelData
                                readonly property bool active: ricelinTab.barPosition === modelData.id
                                Layout.fillWidth: true
                                height: s(30)
                                radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: posBtn.modelData.label; color: posBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: posBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setBar("position", posBtn.modelData.id) }
                            }
                        }
                    }

                    RowLayout {
                        visible: ricelinTab.barEngine === "serpantinum"
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Corner style:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: "hug",   label: "Hug" },
                                { id: "float", label: "Float" },
                                { id: "rect",  label: "Rect" },
                                { id: "card",  label: "Card" }
                            ]
                            Rectangle {
                                id: csBtn
                                required property var modelData
                                readonly property bool active: ricelinTab.cornerStyle === modelData.id
                                Layout.fillWidth: true
                                height: s(30)
                                radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: csBtn.modelData.label; color: csBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: csBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setBarPatch({ cornerStyle: csBtn.modelData.id, rounding: -1 }) }
                            }
                        }
                    }
                }
            }

            // 2. Island Geometry & Chrome (Serpantinum Bar only)
            Rectangle {
                visible: ricelinTab.barEngine === "serpantinum"
                Layout.fillWidth: true
                Layout.preferredHeight: dimCol.implicitHeight + s(24)
                radius: ricelinTab.isBrutal ? s(9) : s(14)
                color: ricelinTab.bCardBg
                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                border.color: ricelinTab.bCardBorder

                ColumnLayout {
                    id: dimCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Island Geometry & Chrome"
                        color: ricelinTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    RicelinRow {
                        icon: "󰖲"; iconColor: "#74c7ec"
                        label: "Floating Bar"
                        desc: "Detach bar from screen edges with outer margin"
                        Toggle { checked: ricelinTab.barFloating; accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setBar("floating", val); } }
                    }

                    RicelinRow {
                        icon: "󰂵"; iconColor: "#94e2d5"
                        label: "Distinct Module Pills"
                        desc: "Render each module group as its own rounded pill island"
                        Toggle { checked: ricelinTab.barDistinctPills; accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setBar("distinctPills", val); } }
                    }

                    RicelinRow {
                        icon: "󰘕"; iconColor: "#cba6f7"
                        label: "Auto-hide Bar"
                        desc: "Automatically hide bar until pointer touches screen edge"
                        Toggle { checked: ricelinTab.barAutohide; accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setBar("autohide", val); } }
                    }

                    RicelinRow {
                        icon: "󰘖"; iconColor: "#f5c2e7"
                        label: "Bar Rounding"
                        desc: "Set custom corner radius in px, or -1 to follow Corner style"
                        Row {
                            spacing: s(6)
                            Rectangle {
                                height: s(30); width: thTxt.implicitWidth + s(16); radius: s(8)
                                color: ricelinTab.barRounding < 0 ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { id: thTxt; anchors.centerIn: parent; text: "Auto"; color: ricelinTab.barRounding < 0 ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(10.5); font.bold: ricelinTab.barRounding < 0 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setBar("rounding", -1) }
                            }
                            NumberSelector {
                                id: brndSel; implicitWidth: s(108); implicitHeight: s(30)
                                from: 0; to: 28; stepSize: 1; decimals: 0; value: ricelinTab.barRounding >= 0 ? ricelinTab.barRounding : 12
                                baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                                textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                                cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                                onValueChanged: { const v = Math.round(brndSel.value); if (!isNaN(v) && v !== ricelinTab.barRounding) ricelinTab.setBar("rounding", v); }
                            }
                        }
                    }

                    RicelinRow {
                        icon: "󰘕"; iconColor: "#89b4fa"
                        label: "Bar Height (px)"
                        desc: "Vertical thickness of the bar and islands"
                        NumberSelector {
                            id: bhSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 24; to: 56; stepSize: 1; decimals: 0; value: ricelinTab.barHeight
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(bhSel.value); if (!isNaN(v) && v !== ricelinTab.barHeight) ricelinTab.setBar("height", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰹞"; iconColor: "#fab387"
                        label: "Bar Width (%)"
                        desc: "Horizontal span across the monitor"
                        NumberSelector {
                            id: bwSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 40; to: 100; stepSize: 2; decimals: 0; value: ricelinTab.barWidth
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(bwSel.value); if (!isNaN(v) && v !== ricelinTab.barWidth) ricelinTab.setBar("width", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰌁"; iconColor: "#f9e2af"
                        label: "Bar Opacity (%)"
                        desc: "Background opacity of bar surfaces"
                        NumberSelector {
                            id: boSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 10; to: 100; stepSize: 5; decimals: 0; value: ricelinTab.barOpacity
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(boSel.value); if (!isNaN(v) && v !== ricelinTab.barOpacity) ricelinTab.setBar("opacity", v); }
                        }
                    }
                }
            }

            // 3. Pill Layout & Behavior
            Rectangle {
                visible: ricelinTab.barEngine === "iris" && (ricelinTab.pillCategory === "all" || ricelinTab.pillCategory === "layout")
                Layout.fillWidth: true
                Layout.preferredHeight: pillCol.implicitHeight + s(24)
                radius: ricelinTab.isBrutal ? s(9) : s(14)
                color: ricelinTab.bCardBg
                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                border.color: ricelinTab.bCardBorder

                ColumnLayout {
                    id: pillCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Layout & Behavior"
                        color: ricelinTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Pill Position:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: false, label: "↑ Top" },
                                { id: true,  label: "↓ Bottom" }
                            ]
                            Rectangle {
                                id: pPosBtn
                                required property var modelData
                                readonly property bool active: Boolean(ricelinTab.getPill("bar.bottom", false)) === modelData.id
                                Layout.fillWidth: true; height: s(30); radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: pPosBtn.modelData.label; color: pPosBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: pPosBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setPill("bar.bottom", pPosBtn.modelData.id) }
                            }
                        }
                    }

                    RicelinRow {
                        icon: "󰘔"; iconColor: "#89b4fa"
                        label: "Bar Mode"
                        desc: "Render the Pill as a full-width bar surface"
                        Toggle { checked: Boolean(ricelinTab.getPill("barMode", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("barMode", val); } }
                    }

                    RicelinRow {
                        icon: "󰘕"; iconColor: "#cba6f7"
                        label: "Auto-hide Pill"
                        desc: "Hide the Pill until the pointer touches the screen edge"
                        Toggle { checked: Boolean(ricelinTab.getPill("bar.autoHide.enable", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("bar.autoHide.enable", val); } }
                    }

                    RicelinRow {
                        icon: "󰖲"; iconColor: "#74c7ec"
                        label: "Float Over Windows"
                        desc: "Allow the Pill to float without pushing tiled windows"
                        Toggle { checked: Boolean(ricelinTab.getPill("floatOverWindows", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("floatOverWindows", val); } }
                    }
                }
            }

            // 4. Pill Clock, Media & Notifications
            Rectangle {
                visible: ricelinTab.barEngine === "iris" && (ricelinTab.pillCategory === "all" || ricelinTab.pillCategory === "media")
                Layout.fillWidth: true
                Layout.preferredHeight: pillMediaCol.implicitHeight + s(24)
                radius: ricelinTab.isBrutal ? s(9) : s(14)
                color: ricelinTab.bCardBg
                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                border.color: ricelinTab.bCardBorder

                ColumnLayout {
                    id: pillMediaCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Clock, Media & Notifications"
                        color: ricelinTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    RicelinRow {
                        icon: "󰥔"; iconColor: "#f5c2e7"
                        label: "Clock Seconds"
                        desc: "Show seconds on the Pill clock"
                        Toggle { checked: Boolean(ricelinTab.getPill("clockSeconds", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("clockSeconds", val); } }
                    }

                    RicelinRow {
                        icon: "󰥔"; iconColor: "#cba6f7"
                        label: "12-Hour Clock"
                        desc: "Use 12-hour AM/PM clock format"
                        Toggle { checked: Boolean(ricelinTab.getPill("time12h", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("time12h", val); } }
                    }

                    RicelinRow {
                        icon: "󰀻"; iconColor: "#89b4fa"
                        label: "Show Module Glyphs"
                        desc: "Show status icons on the resting Pill"
                        Toggle { checked: Boolean(ricelinTab.getPill("showGlyphs", true)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("showGlyphs", val); } }
                    }

                    RicelinRow {
                        icon: "󰎈"; iconColor: "#f38ba8"
                        label: "Music Spectrum Wings"
                        desc: "Show live audio spectrum wings beside the Pill while music plays"
                        Toggle { checked: Boolean(ricelinTab.getPill("musicViz", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("musicViz", val); } }
                    }

                    RicelinRow {
                        icon: "󰂚"; iconColor: "#f9e2af"
                        label: "Notifications in Pill"
                        desc: "Show notification toasts inside the morphing Pill"
                        Toggle { checked: Boolean(ricelinTab.getPill("toasts", true)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("toasts", val); } }
                    }

                    RicelinRow {
                        icon: "󰕾"; iconColor: "#fab387"
                        label: "OSD in Pill"
                        desc: "Show volume, brightness and media OSD inside the Pill"
                        Toggle { checked: Boolean(ricelinTab.getPill("osd", true)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("osd", val); } }
                    }

                    RicelinRow {
                        icon: "󰂵"; iconColor: "#94e2d5"
                        label: "Compact Announces"
                        desc: "Use compact inline announcements inside the Pill"
                        Toggle { checked: Boolean(ricelinTab.getPill("compactAnnounces", false)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("compactAnnounces", val); } }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Media Access:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: "row", label: "Hover Row" },
                                { id: "bud", label: "Side Bud" }
                            ]
                            Rectangle {
                                id: maBtn
                                required property var modelData
                                readonly property bool active: String(ricelinTab.getPill("mediaAccess", "row")) === modelData.id
                                Layout.fillWidth: true; height: s(30); radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: maBtn.modelData.label; color: maBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: maBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setPill("mediaAccess", maBtn.modelData.id) }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Battery Display:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: "icon",       label: "Icon" },
                                { id: "percentage", label: "Percentage" },
                                { id: "both",       label: "Both" }
                            ]
                            Rectangle {
                                id: batBtn
                                required property var modelData
                                readonly property bool active: String(ricelinTab.getPill("batteryDisplay", "both")) === modelData.id
                                Layout.fillWidth: true; height: s(30); radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: batBtn.modelData.label; color: batBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: batBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setPill("batteryDisplay", batBtn.modelData.id) }
                            }
                        }
                    }
                }
            }

            // 5. Pill Geometry & Sizing
            Rectangle {
                visible: ricelinTab.barEngine === "iris" && (ricelinTab.pillCategory === "all" || ricelinTab.pillCategory === "sizing")
                Layout.fillWidth: true
                Layout.preferredHeight: pillGeoCol.implicitHeight + s(24)
                radius: ricelinTab.isBrutal ? s(9) : s(14)
                color: ricelinTab.bCardBg
                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                border.color: ricelinTab.bCardBorder

                ColumnLayout {
                    id: pillGeoCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Pill Geometry & Sizing"
                        color: ricelinTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    RicelinRow {
                        icon: "󰹞"; iconColor: "#cba6f7"
                        label: "Pill Scale (%)"
                        desc: "Overall scale factor for the Pill"
                        NumberSelector {
                            id: pScaleSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 75; to: 150; stepSize: 5; decimals: 0; value: Math.round(Number(ricelinTab.getPill("scale", 1.0)) * 100)
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pScaleSel.value) / 100; if (!isNaN(v) && Math.abs(v - Number(ricelinTab.getPill("scale", 1.0))) > 0.005) ricelinTab.setPill("scale", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰹞"; iconColor: "#fab387"
                        label: "Rest Width (px)"
                        desc: "Minimum width of the resting Pill"
                        NumberSelector {
                            id: pRwSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 160; to: 360; stepSize: 4; decimals: 0; value: Number(ricelinTab.getPill("restWidth", 176))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pRwSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("restWidth", 176))) ricelinTab.setPill("restWidth", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰘕"; iconColor: "#89b4fa"
                        label: "Rest Height (px)"
                        desc: "Height of the resting Pill"
                        NumberSelector {
                            id: pRhSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 38; to: 64; stepSize: 1; decimals: 0; value: Number(ricelinTab.getPill("restHeight", 44))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pRhSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("restHeight", 44))) ricelinTab.setPill("restHeight", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰘕"; iconColor: "#a6e3a1"
                        label: "Expanded Height (px)"
                        desc: "Height when hovering or expanding the Pill"
                        NumberSelector {
                            id: pEhSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 58; to: 100; stepSize: 2; decimals: 0; value: Number(ricelinTab.getPill("expandedHeight", 66))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pEhSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("expandedHeight", 66))) ricelinTab.setPill("expandedHeight", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰀻"; iconColor: "#f5c2e7"
                        label: "Icon Size (px)"
                        desc: "Size of action icons inside the Pill"
                        NumberSelector {
                            id: pIsSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 17; to: 28; stepSize: 1; decimals: 0; value: Number(ricelinTab.getPill("iconSize", 19))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pIsSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("iconSize", 19))) ricelinTab.setPill("iconSize", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰹞"; iconColor: "#94e2d5"
                        label: "Icon Spacing (px)"
                        desc: "Horizontal spacing between Pill icons"
                        NumberSelector {
                            id: pIspSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 2; to: 16; stepSize: 1; decimals: 0; value: Number(ricelinTab.getPill("iconSpacing", 8))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pIspSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("iconSpacing", 8))) ricelinTab.setPill("iconSpacing", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰹞"; iconColor: "#f9e2af"
                        label: "Row Spacing (px)"
                        desc: "Spacing between Pill sections"
                        NumberSelector {
                            id: pRspSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 4; to: 20; stepSize: 1; decimals: 0; value: Number(ricelinTab.getPill("rowSpacing", 10))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pRspSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("rowSpacing", 10))) ricelinTab.setPill("rowSpacing", v); }
                        }
                    }

                    RicelinRow {
                        icon: "󰕾"; iconColor: "#74c7ec"
                        label: "Mixer App Rows"
                        desc: "Maximum audio app rows in the Pill mixer"
                        NumberSelector {
                            id: pMixSel; implicitWidth: s(116); implicitHeight: s(30)
                            from: 3; to: 8; stepSize: 1; decimals: 0; value: Number(ricelinTab.getPill("mixerAppRows", 5))
                            baseColor: ThemeBackend.surface0; accentColor: ThemeBackend.mauve; buttonColor: ThemeBackend.surface1; buttonTextColor: ThemeBackend.text
                            textColor: ThemeBackend.text; subTextColor: ThemeBackend.subtext0; borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            cornerRadius: ThemeBackend.borderRadius; fontFamily: ThemeBackend.fontFamily; fontPixelSize: s(11)
                            onValueChanged: { const v = Math.round(pMixSel.value); if (!isNaN(v) && v !== Number(ricelinTab.getPill("mixerAppRows", 5))) ricelinTab.setPill("mixerAppRows", v); }
                        }
                    }
                }
            }

            // 6. Pill Faces & Soul Bead
            Rectangle {
                visible: ricelinTab.barEngine === "iris" && (ricelinTab.pillCategory === "all" || ricelinTab.pillCategory === "faces")
                Layout.fillWidth: true
                Layout.preferredHeight: pillSurfCol.implicitHeight + s(24)
                radius: ricelinTab.isBrutal ? s(9) : s(14)
                color: ricelinTab.bCardBg
                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 1
                border.color: ricelinTab.bCardBorder

                ColumnLayout {
                    id: pillSurfCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(12)

                    Text {
                        text: "Pill Faces & Soul Bead"
                        color: ricelinTab.bFg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12.5)
                        font.bold: true
                    }

                    Repeater {
                        model: [
                            { key: "sysmon",    label: "System Monitor Face", desc: "CPU, RAM & temperature face in Pill", fallback: true },
                            { key: "clipboard", label: "Clipboard Face",      desc: "Clipboard history face in Pill",      fallback: true },
                            { key: "glance",    label: "Glance Face",         desc: "Quick glance overview face in Pill",  fallback: true },
                            { key: "launcher",  label: "Launcher Face",       desc: "App launcher face in Pill",           fallback: true },
                            { key: "recorder",  label: "Recorder Face",       desc: "Screen recorder face in Pill",        fallback: false }
                        ]
                        RicelinRow {
                            id: surfRow
                            required property var modelData
                            icon: "󰖲"; iconColor: "#89b4fa"
                            label: surfRow.modelData.label
                            desc: surfRow.modelData.desc
                            Toggle {
                                checked: Boolean(ricelinTab.getPill("surfaces." + surfRow.modelData.key, surfRow.modelData.fallback))
                                accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text
                                onToggled: function(val) { ricelinTab.setPill("surfaces." + surfRow.modelData.key, val); }
                            }
                        }
                    }

                    RicelinRow {
                        icon: "󰄛"; iconColor: "#f5c2e7"
                        label: "Soul Bead"
                        desc: "Animated ambient bead indicator on the Pill"
                        Toggle { checked: Boolean(ricelinTab.getPill("soul.enable", true)); accentColor: ThemeBackend.mauve; baseColor: ThemeBackend.surface1; handleColor: ThemeBackend.crust; handleOffColor: ThemeBackend.text; onToggled: function(val) { ricelinTab.setPill("soul.enable", val); } }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(8)
                        Text { text: "Soul Style:"; color: ricelinTab.bFgSub; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true }
                        Repeater {
                            model: [
                                { id: "orb",   label: "Orb" },
                                { id: "ember", label: "Ember" },
                                { id: "ring",  label: "Ring" }
                            ]
                            Rectangle {
                                id: ssBtn
                                required property var modelData
                                readonly property bool active: String(ricelinTab.getPill("soul.style", "orb")) === modelData.id
                                Layout.fillWidth: true; height: s(30); radius: s(8)
                                color: active ? ThemeBackend.mauve : ricelinTab.bChipBg
                                border.width: ricelinTab.isBrutal ? ricelinTab.brutalBorder : 0
                                border.color: ricelinTab.brutalInk
                                Text { anchors.centerIn: parent; text: ssBtn.modelData.label; color: ssBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text); font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: ssBtn.active }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: ricelinTab.setPill("soul.style", ssBtn.modelData.id) }
                            }
                        }
                    }
                }
            }
        }
    }
}
