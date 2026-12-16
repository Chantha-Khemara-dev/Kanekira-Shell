import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/inputs"
import "../reusables/guide"

GuideTab {
    id: orbitTab

    readonly property string orbitCfgPath: Quickshell.env("HOME") + "/.config/serpantinum/win11-config.json"
    property var fullCfg: ({})
    property int cfgRev: 0
    property string activeSection: "activation"
    property bool resetArmed: false

    // Brutal palette helpers keep every raw card/chip in this tab on the same
    // cream + ink language as the shared SettingsBlob / SettingsRow widgets.
    // macOS mode uses the shared grouped-card material (same as
    // SettingsBlob/SettingsRow) — surface0 @ 0.55 made this tab read as a
    // dark slab next to every other Settings tab.
    readonly property color bCardBg: isBrutal ? brutalCreamAlt : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55))
    readonly property color bCardBorder: isBrutal ? brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))
    readonly property color bChipBg: isBrutal ? brutalCream : ThemeBackend.surface1
    readonly property color bChipBgHover: isBrutal ? Qt.lighter(brutalCream, 1.06) : ThemeBackend.surface1
    readonly property color bChipBorder: isBrutal ? brutalInk : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)
    readonly property color bFg: isBrutal ? brutalInk : ThemeBackend.text
    readonly property color bFgSub: isBrutal ? brutalInkSub : ThemeBackend.subtext0

    Timer {
        id: resetArmTimer
        interval: 3000
        onTriggered: orbitTab.resetArmed = false
    }

    FileView {
        id: orbitCfgFile
        path: orbitTab.orbitCfgPath
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && typeof parsed === "object") {
                    orbitTab.fullCfg = parsed;
                    orbitTab.cfgRev++;
                }
            } catch (e) {}
        }
    }

    function getOrbit(dotPath, fallback) {
        void orbitTab.cfgRev;
        const parts = String(dotPath).split(".");
        let cur = orbitTab.fullCfg ? orbitTab.fullCfg.orbit : undefined;
        for (let i = 0; i < parts.length; i++) {
            if (cur === undefined || cur === null || typeof cur !== "object") return fallback;
            cur = cur[parts[i]];
        }
        return (cur !== undefined && cur !== null) ? cur : fallback;
    }

    function setOrbit(dotPath, value) {
        let d = orbitTab.fullCfg && typeof orbitTab.fullCfg === "object"
            ? JSON.parse(JSON.stringify(orbitTab.fullCfg))
            : {};
        if (!d.orbit || typeof d.orbit !== "object") d.orbit = {};
        const parts = String(dotPath).split(".");
        let cur = d.orbit;
        for (let i = 0; i < parts.length - 1; i++) {
            const k = parts[i];
            if (!cur[k] || typeof cur[k] !== "object") cur[k] = {};
            cur = cur[k];
        }
        cur[parts[parts.length - 1]] = value;
        orbitTab.fullCfg = d;
        orbitTab.cfgRev++;
        orbitCfgFile.setText(JSON.stringify(d, null, 2) + "\n");
    }

    function setOrbitBatch(updates) {
        let d = orbitTab.fullCfg && typeof orbitTab.fullCfg === "object"
            ? JSON.parse(JSON.stringify(orbitTab.fullCfg))
            : {};
        if (!d.orbit || typeof d.orbit !== "object") d.orbit = {};
        const keys = Object.keys(updates);
        for (let idx = 0; idx < keys.length; idx++) {
            const parts = keys[idx].split(".");
            let cur = d.orbit;
            for (let i = 0; i < parts.length - 1; i++) {
                const k = parts[i];
                if (!cur[k] || typeof cur[k] !== "object") cur[k] = {};
                cur = cur[k];
            }
            cur[parts[parts.length - 1]] = updates[keys[idx]];
        }
        orbitTab.fullCfg = d;
        orbitTab.cfgRev++;
        orbitCfgFile.setText(JSON.stringify(d, null, 2) + "\n");
    }

    function restoreOrbitDefaults() {
        setOrbitBatch({
            "enable": true,
            "hotCornerEnable": true,
            "hotCorner": "topRight",
            "hotCornerSize": 12,
            "hotCornerActivationDistance": 2,
            "hotCornerDwellMs": 0,
            "stageMode": "orbital",
            "orbital.layout": "orbit",
            "orbital.visibleWorkspaces": 5,
            "orbital.coreSizePercent": 48,
            "orbital.satelliteSizePercent": 42,
            "orbital.horizontalSpreadPercent": 82,
            "orbital.verticalSpreadPercent": 58,
            "orbital.depthPercent": 18,
            "orbital.satellitePreviews": true,
            "orbital.satelliteClickAction": "select",
            "orbital.workspaceLabelMode": "workspace",
            "orbital.showWorkspaceWallpaper": true,
            "orbital.workspaceWallpaperOpacity": 70,
            "orbital.surface.style": "current",
            "orbital.surface.outline": true,
            "orbital.surface.outlineWidth": 1,
            "orbital.surface.outlineOpacityPercent": 72,
            "orbital.surface.radiusPercent": 100,
            "orbital.surface.frameInset": 5,
            "orbital.surface.shadowMode": "core",
            "orbital.surface.shadowOpacityPercent": 72,
            "closeOnSelect": true,
            "keyboardNavigation": true,
            "scrollNavigation": true,
            "scrollSwitchWorkspace": true,
            "scrollWrapAround": false,
            "scrollSteps": 1,
            "canvasScrubNavigation": true,
            "canvasScrubThreshold": 24,
            "shelf.enable": true,
            "shelf.showStudioButton": true,
            "shelf.layout": "bar",
            "shelf.density": "comfortable",
            "shelf.labels": "auto",
            "shelf.islandStyle": "material",
            "shelf.moduleSpacing": 7,
            "shelf.islandPadding": 8,
            "shelf.locatorLabel": "auto",
            "shelf.closeOnAction": true,
            "showTrail": true,
            "trailItems": 5,
            "shelf.trailScope": "output",
            "showStash": true,
            "showNewWorkspaceDrop": true,
            "stashRestoreMode": "active",
            "pocket.layout": "shelf",
            "pocket.showPreviews": true,
            "studio.surfaceStyle": "ricelin",
            "studio.density": "compact",
            "studio.widthPercent": 26,
            "studio.showDescriptions": true,
            "navigationMotion.preset": "cinematic",
            "navigationMotion.durationMs": 320,
            "navigationMotion.easing": "smooth",
            "backdropBlurMode": "off"
        });
    }

    component OrbitCard: Rectangle {
        default property alias content: innerCol.data
        property string title: ""
        Layout.fillWidth: true
        Layout.preferredHeight: innerCol.implicitHeight + s(24)
        radius: orbitTab.isBrutal ? s(9) : ThemeBackend.clampedBorderRadius
        color: orbitTab.bCardBg
        border.width: orbitTab.isBrutal ? orbitTab.brutalBorder : 1
        border.color: orbitTab.bCardBorder

        ColumnLayout {
            id: innerCol
            anchors.fill: parent
            anchors.margins: s(12)
            spacing: s(8)

            Text {
                visible: title.length > 0
                text: title
                color: orbitTab.bFg
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(12.5)
                font.bold: true
            }
        }
    }

    component OrbitToggleRow: RowLayout {
        property string label: ""
        property string description: ""
        property string key: ""
        property bool defaultVal: true
        property string icon: "󰄬"
        property color iconColor: "#89b4fa"
        readonly property bool currentVal: Boolean(orbitTab.getOrbit(key, defaultVal))

        Layout.fillWidth: true
        spacing: s(10)

        Rectangle {
            width: s(28); height: s(28); radius: orbitTab.isBrutal ? s(7) : s(14)
            color: orbitTab.isBrutal ? iconColor : Qt.alpha(iconColor, 0.16)
            Text { anchors.centerIn: parent; text: icon; color: orbitTab.isBrutal ? Qt.darker(iconColor, 1.7) : iconColor; font.family: ThemeBackend.iconFont; font.pixelSize: s(13.5) }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(2)
            Text {
                text: label
                color: orbitTab.bFg
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(11.5)
                font.bold: true
            }
            Text {
                visible: description.length > 0
                Layout.fillWidth: true
                text: description
                color: orbitTab.bFgSub
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(10)
                wrapMode: Text.WordWrap
            }
        }

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: currentVal
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(val) {
                orbitTab.setOrbit(key, val);
            }
        }
    }

    component OrbitNumberRow: RowLayout {
        property string label: ""
        property string description: ""
        property string key: ""
        property real defaultVal: 0
        property real minVal: 0
        property real maxVal: 100
        property real stepVal: 1
        property string unit: ""
        property string icon: "󰓅"
        property color iconColor: "#cba6f7"
        readonly property real currentVal: Number(orbitTab.getOrbit(key, defaultVal))

        Layout.fillWidth: true
        spacing: s(10)

        Rectangle {
            width: s(28); height: s(28); radius: orbitTab.isBrutal ? s(7) : s(14)
            color: orbitTab.isBrutal ? iconColor : Qt.alpha(iconColor, 0.16)
            Text { anchors.centerIn: parent; text: icon; color: orbitTab.isBrutal ? Qt.darker(iconColor, 1.7) : iconColor; font.family: ThemeBackend.iconFont; font.pixelSize: s(13.5) }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(2)
            Text {
                text: unit.length > 0 ? `${label} (${unit})` : label
                color: orbitTab.bFg
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(11.5)
                font.bold: true
            }
            Text {
                visible: description.length > 0
                Layout.fillWidth: true
                text: description
                color: orbitTab.bFgSub
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(10)
                wrapMode: Text.WordWrap
            }
        }

        NumberSelector {
            id: numSel
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: s(116)
            implicitHeight: s(30)
            from: minVal
            to: maxVal
            stepSize: stepVal
            decimals: 0
            value: currentVal
            baseColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            buttonColor: ThemeBackend.surface1
            buttonTextColor: ThemeBackend.text
            textColor: ThemeBackend.text
            subTextColor: ThemeBackend.subtext0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            cornerRadius: ThemeBackend.borderRadius
            fontFamily: ThemeBackend.fontFamily
            fontPixelSize: s(11)
            onValueChanged: {
                const v = Math.round(numSel.value);
                if (!isNaN(v) && v !== Math.round(currentVal)) {
                    orbitTab.setOrbit(key, v);
                }
            }
        }
    }

    component OrbitChoiceRow: ColumnLayout {
        property string label: ""
        property string key: ""
        property string defaultVal: ""
        property var choices: [] // [{ value, label }]
        property color activeColor: ThemeBackend.mauve
        readonly property string currentVal: String(orbitTab.getOrbit(key, defaultVal))

        Layout.fillWidth: true
        spacing: s(6)

        Text {
            visible: label.length > 0
            text: label
            color: orbitTab.bFgSub
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(11)
            font.bold: true
        }

        Flow {
            Layout.fillWidth: true
            spacing: s(6)

            Repeater {
                model: choices
                Rectangle {
                    id: chBtn
                    required property var modelData
                    readonly property bool active: currentVal === String(modelData.value)
                    height: s(28)
                    width: chTxt.implicitWidth + s(20)
                    radius: orbitTab.isBrutal ? s(7) : s(8)
                    color: active ? activeColor : (chHov.containsMouse ? orbitTab.bChipBgHover : orbitTab.bChipBg)
                    border.width: orbitTab.isBrutal ? orbitTab.brutalBorder : 1
                    border.color: active ? (orbitTab.isBrutal ? orbitTab.brutalInk : activeColor) : orbitTab.bChipBorder

                    Text {
                        id: chTxt
                        anchors.centerIn: parent
                        text: chBtn.modelData.label
                        color: chBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10.5)
                        font.bold: chBtn.active
                    }
                    MouseArea {
                        id: chHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: orbitTab.setOrbit(key, chBtn.modelData.value)
                    }
                }
            }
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

        // 1. Quick Launch Actions
        OrbitCard {
            title: "Orbit Overview & Studio (Niri)"

            GridLayout {
                Layout.fillWidth: true
                columns: mainCol.width >= s(580) ? 4 : 2
                columnSpacing: s(8)
                rowSpacing: s(8)

                Repeater {
                    model: [
                        { id: "open",    label: "Open Orbit",          accent: true },
                        { id: "studio",  label: "Open Orbit Studio",   accent: false },
                        { id: "winui",   label: "Win UI Settings",     accent: false },
                        { id: "restore", label: orbitTab.resetArmed ? "Confirm Reset?" : "Restore Defaults", accent: false }
                    ]
                    Rectangle {
                        id: actPill
                        required property var modelData
                        Layout.fillWidth: true
                        height: s(34)
                        radius: orbitTab.isBrutal ? s(9) : s(10)
                        color: actPill.modelData.accent
                            ? ThemeBackend.mauve
                            : (actPill.modelData.id === "restore" && orbitTab.resetArmed
                                ? ThemeBackend.red
                                : (actHov.containsMouse ? orbitTab.bChipBgHover : orbitTab.bChipBg))
                        border.width: orbitTab.isBrutal ? orbitTab.brutalBorder : 1
                        border.color: orbitTab.isBrutal
                            ? orbitTab.brutalInk
                            : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.12)

                        Text {
                            anchors.centerIn: parent
                            text: actPill.modelData.label
                            color: (actPill.modelData.accent || (actPill.modelData.id === "restore" && orbitTab.resetArmed))
                                ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(11)
                            font.bold: true
                        }
                        MouseArea {
                            id: actHov
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (actPill.modelData.id === "open") {
                                    Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/serp-orbit-toggle.sh"]);
                                } else if (actPill.modelData.id === "studio") {
                                    Quickshell.execDetached(["bash", "-c",
                                        "pgrep -f '[s]erpantinum/modes/win11/orbit-standalone\\.qml' >/dev/null || (" +
                                        "setsid -f quickshell -p \"$HOME/.config/quickshell/serpantinum/modes/win11/orbit-standalone.qml\" >/tmp/serp-orbit-standalone.log 2>&1; sleep 1); " +
                                        "quickshell -p \"$HOME/.config/quickshell/serpantinum/modes/win11/orbit-standalone.qml\" ipc call orbitStandalone studio"
                                    ]);
                                } else if (actPill.modelData.id === "winui") {
                                    Quickshell.execDetached(["env", "QS_SETTINGS_PAGE=orbit", "quickshell", "-n", "-p", Quickshell.env("HOME") + "/.config/quickshell/serpantinum/modes/win11/settings.qml"]);
                                } else {
                                    if (!orbitTab.resetArmed) {
                                        orbitTab.resetArmed = true;
                                        resetArmTimer.restart();
                                    } else {
                                        resetArmTimer.stop();
                                        orbitTab.resetArmed = false;
                                        orbitTab.restoreOrbitDefaults();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Section Switcher Pills
        GridLayout {
            Layout.fillWidth: true
            columns: mainCol.width >= s(560) ? 5 : (mainCol.width >= s(360) ? 3 : 2)
            columnSpacing: s(6)
            rowSpacing: s(6)

            Repeater {
                model: [
                    { id: "activation", label: "Activation" },
                    { id: "layout",     label: "Layout" },
                    { id: "navigation", label: "Navigation" },
                    { id: "shelf",      label: "Shelf" },
                    { id: "motion",     label: "Motion & Blur" }
                ]
                Rectangle {
                    id: secBtn
                    required property var modelData
                    readonly property bool active: orbitTab.activeSection === modelData.id
                    Layout.fillWidth: true
                    height: s(32)
                    radius: orbitTab.isBrutal ? s(9) : s(10)
                    color: active ? ThemeBackend.mauve : (secHov.containsMouse ? orbitTab.bChipBgHover : orbitTab.bChipBg)
                    border.width: orbitTab.isBrutal ? orbitTab.brutalBorder : 1
                    border.color: orbitTab.isBrutal ? orbitTab.brutalInk : (active ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1))

                    Text {
                        anchors.centerIn: parent
                        text: secBtn.modelData.label
                        color: secBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(11)
                        font.bold: secBtn.active
                    }
                    MouseArea {
                        id: secHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: orbitTab.activeSection = secBtn.modelData.id
                    }
                }
            }
        }

        // ============================================================
        // SECTION 1: ACTIVATION & STUDIO
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(10)
            visible: orbitTab.activeSection === "activation"

            OrbitCard {
                title: "Activation & Hot Corner"
                OrbitToggleRow {
                    label: "Enable Orbit"
                    description: "Allow Orbit to open from its hot corner and IPC"
                    key: "enable"
                    defaultVal: true
                }
                OrbitToggleRow {
                    label: "Hot Corner"
                    description: "Open Orbit by pushing the pointer into the screen corner"
                    key: "hotCornerEnable"
                    defaultVal: true
                }
                OrbitChoiceRow {
                    label: "Corner Position"
                    key: "hotCorner"
                    defaultVal: "topRight"
                    choices: [
                        { value: "topLeft",     label: "Top Left" },
                        { value: "topRight",    label: "Top Right" },
                        { value: "bottomLeft",  label: "Bottom Left" },
                        { value: "bottomRight", label: "Bottom Right" }
                    ]
                }
                OrbitNumberRow { label: "Corner Capture Area"; unit: "px"; key: "hotCornerSize"; defaultVal: 12; minVal: 4; maxVal: 40 }
                OrbitNumberRow { label: "Activation Distance"; unit: "px"; key: "hotCornerActivationDistance"; defaultVal: 2; minVal: 1; maxVal: 32 }
                OrbitNumberRow { label: "Corner Dwell"; unit: "ms"; key: "hotCornerDwellMs"; defaultVal: 0; minVal: 0; maxVal: 500; stepVal: 25 }
            }

            OrbitCard {
                title: "Orbit Studio"
                OrbitChoiceRow {
                    label: "Studio Surface Style"
                    key: "studio.surfaceStyle"
                    defaultVal: "ricelin"
                    choices: [
                        { value: "current", label: "Current Style" },
                        { value: "ricelin", label: "Ricelin" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Studio Density"
                    key: "studio.density"
                    defaultVal: "compact"
                    choices: [
                        { value: "compact",     label: "Compact" },
                        { value: "comfortable", label: "Comfortable" }
                    ]
                }
                OrbitNumberRow { label: "Docked Studio Width"; unit: "%"; key: "studio.widthPercent"; defaultVal: 26; minVal: 20; maxVal: 40 }
                OrbitToggleRow {
                    label: "Show Descriptions"
                    description: "Show helper descriptions inside Orbit Studio"
                    key: "studio.showDescriptions"
                    defaultVal: true
                }
            }
        }

        // ============================================================
        // SECTION 2: LAYOUT & SURFACE
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(10)
            visible: orbitTab.activeSection === "layout"

            OrbitCard {
                title: "Orbit Layout Mode"
                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    columnSpacing: s(8)
                    rowSpacing: s(8)

                    Repeater {
                        model: ["stage", "orbit", "horizon", "gallery", "deck", "atlas"]
                        Rectangle {
                            id: layBtn
                            required property string modelData
                            readonly property string curStage: String(orbitTab.getOrbit("stageMode", "orbital"))
                            readonly property string curOrb: String(orbitTab.getOrbit("orbital.layout", "orbit"))
                            readonly property bool active: modelData === "stage"
                                ? (curStage === "stage")
                                : (curStage !== "stage" && curOrb === modelData)
                            Layout.fillWidth: true
                            height: s(32)
                            radius: orbitTab.isBrutal ? s(9) : s(10)
                            color: active ? ThemeBackend.mauve : orbitTab.bChipBg
                            border.width: orbitTab.isBrutal ? orbitTab.brutalBorder : 0
                            border.color: orbitTab.brutalInk
                            Text {
                                anchors.centerIn: parent
                                text: layBtn.modelData.charAt(0).toUpperCase() + layBtn.modelData.slice(1)
                                color: layBtn.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(11)
                                font.bold: layBtn.active
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (layBtn.modelData === "stage") {
                                        orbitTab.setOrbit("stageMode", "stage");
                                    } else {
                                        orbitTab.setOrbitBatch({
                                            "stageMode": "orbital",
                                            "orbital.layout": layBtn.modelData
                                        });
                                    }
                                }
                            }
                        }
                    }
                }
            }

            OrbitCard {
                title: "Orbital Geometry & Workspaces"
                OrbitNumberRow { label: "Visible Workspaces"; key: "orbital.visibleWorkspaces"; defaultVal: 5; minVal: 3; maxVal: 9 }
                OrbitNumberRow { label: "Core Workspace Size"; unit: "%"; key: "orbital.coreSizePercent"; defaultVal: 48; minVal: 30; maxVal: 75 }
                OrbitNumberRow { label: "Satellite Size"; unit: "%"; key: "orbital.satelliteSizePercent"; defaultVal: 42; minVal: 20; maxVal: 65 }
                OrbitNumberRow { label: "Horizontal Spread"; unit: "%"; key: "orbital.horizontalSpreadPercent"; defaultVal: 82; minVal: 30; maxVal: 100 }
                OrbitNumberRow { label: "Vertical Spread"; unit: "%"; key: "orbital.verticalSpreadPercent"; defaultVal: 58; minVal: 20; maxVal: 100 }
                OrbitNumberRow { label: "Depth Perspective"; unit: "%"; key: "orbital.depthPercent"; defaultVal: 18; minVal: 0; maxVal: 50 }
                OrbitToggleRow { label: "Satellite Previews"; key: "orbital.satellitePreviews"; defaultVal: true }
                OrbitChoiceRow {
                    label: "Satellite Click Action"
                    key: "orbital.satelliteClickAction"
                    defaultVal: "select"
                    choices: [
                        { value: "select", label: "Select" },
                        { value: "focus",  label: "Focus" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Workspace Labels"
                    key: "orbital.workspaceLabelMode"
                    defaultVal: "workspace"
                    choices: [
                        { value: "index",     label: "Number" },
                        { value: "name",      label: "Name" },
                        { value: "workspace", label: "Workspace" },
                        { value: "off",       label: "Off" }
                    ]
                }
                OrbitToggleRow { label: "Show Workspace Wallpaper"; key: "orbital.showWorkspaceWallpaper"; defaultVal: true }
                OrbitNumberRow { label: "Workspace Wallpaper Opacity"; unit: "%"; key: "orbital.workspaceWallpaperOpacity"; defaultVal: 70; minVal: 0; maxVal: 100 }
            }

            OrbitCard {
                title: "Workspace Surface & Chrome"
                OrbitChoiceRow {
                    label: "Surface Style"
                    key: "orbital.surface.style"
                    defaultVal: "current"
                    choices: [
                        { value: "current", label: "Current Style" },
                        { value: "ricelin", label: "Ricelin" }
                    ]
                }
                OrbitToggleRow { label: "Surface Outline"; key: "orbital.surface.outline"; defaultVal: true }
                OrbitNumberRow { label: "Outline Width"; unit: "px"; key: "orbital.surface.outlineWidth"; defaultVal: 1; minVal: 1; maxVal: 4 }
                OrbitNumberRow { label: "Outline Opacity"; unit: "%"; key: "orbital.surface.outlineOpacityPercent"; defaultVal: 72; minVal: 0; maxVal: 100 }
                OrbitNumberRow { label: "Corner Radius"; unit: "%"; key: "orbital.surface.radiusPercent"; defaultVal: 100; minVal: 0; maxVal: 200; stepVal: 5 }
                OrbitNumberRow { label: "Frame Inset"; unit: "px"; key: "orbital.surface.frameInset"; defaultVal: 5; minVal: 0; maxVal: 24 }
                OrbitChoiceRow {
                    label: "Shadow Mode"
                    key: "orbital.surface.shadowMode"
                    defaultVal: "core"
                    choices: [
                        { value: "off",  label: "Off" },
                        { value: "core", label: "Core Only" },
                        { value: "all",  label: "All" }
                    ]
                }
                OrbitNumberRow { label: "Shadow Opacity"; unit: "%"; key: "orbital.surface.shadowOpacityPercent"; defaultVal: 72; minVal: 0; maxVal: 100 }
            }

            OrbitCard {
                title: "Stage & Window Grid"
                OrbitNumberRow { label: "Stage Workspace Count"; key: "workspaceCount"; defaultVal: 5; minVal: 1; maxVal: 12 }
                OrbitNumberRow { label: "Workspace Scale"; unit: "%"; key: "workspaceScalePercent"; defaultVal: 70; minVal: 30; maxVal: 100 }
                OrbitNumberRow { label: "Max Panel Width"; unit: "%"; key: "maxPanelWidthPercent"; defaultVal: 92; minVal: 40; maxVal: 100 }
                OrbitNumberRow { label: "Workspace Spacing"; unit: "px"; key: "workspaceSpacing"; defaultVal: 18; minVal: 4; maxVal: 64 }
                OrbitNumberRow { label: "Window Gap"; unit: "px"; key: "windowGap"; defaultVal: 8; minVal: 0; maxVal: 24 }
                OrbitToggleRow { label: "Show Window Labels"; key: "windowLabels"; defaultVal: true }
                OrbitToggleRow { label: "Window Label Icons"; key: "windowLabelIcons"; defaultVal: true }
                OrbitToggleRow { label: "Balanced Grid"; key: "balancedGrid"; defaultVal: true }
                OrbitToggleRow { label: "Show Workspace Numbers"; key: "showWorkspaceNumbers"; defaultVal: true }
            }
        }

        // ============================================================
        // SECTION 3: NAVIGATION
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(10)
            visible: orbitTab.activeSection === "navigation"

            OrbitCard {
                title: "Selection & Keyboard"
                OrbitToggleRow {
                    label: "Close on Select"
                    description: "Close Orbit automatically after selecting a window"
                    key: "closeOnSelect"
                    defaultVal: true
                }
                OrbitToggleRow {
                    label: "Keyboard Navigation"
                    description: "Navigate workspaces and windows with arrow keys / Vim keys"
                    key: "keyboardNavigation"
                    defaultVal: true
                }
            }

            OrbitCard {
                title: "Scroll & Canvas Scrub"
                OrbitToggleRow {
                    label: "Scroll Navigation"
                    description: "Use the mouse wheel to step through workspaces"
                    key: "scrollNavigation"
                    defaultVal: true
                }
                OrbitToggleRow {
                    label: "Scroll Switches Workspace"
                    key: "scrollSwitchWorkspace"
                    defaultVal: true
                }
                OrbitToggleRow {
                    label: "Wrap Around at Edges"
                    key: "scrollWrapAround"
                    defaultVal: false
                }
                OrbitNumberRow { label: "Scroll Steps per Tick"; key: "scrollSteps"; defaultVal: 1; minVal: 1; maxVal: 5 }
                OrbitToggleRow {
                    label: "Canvas Scrub Navigation"
                    description: "Drag horizontally across empty canvas space to scrub workspaces"
                    key: "canvasScrubNavigation"
                    defaultVal: true
                }
                OrbitNumberRow { label: "Scrub Threshold"; unit: "px"; key: "canvasScrubThreshold"; defaultVal: 24; minVal: 8; maxVal: 80 }
            }
        }

        // ============================================================
        // SECTION 4: SHELF & POCKET
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(10)
            visible: orbitTab.activeSection === "shelf"

            OrbitCard {
                title: "Orbit Shelf"
                OrbitToggleRow { label: "Enable Orbit Shelf"; key: "shelf.enable"; defaultVal: true }
                OrbitToggleRow { label: "Show Studio Button"; key: "shelf.showStudioButton"; defaultVal: true }
                OrbitToggleRow { label: "Close Orbit After Action"; key: "shelf.closeOnAction"; defaultVal: true }
                OrbitChoiceRow {
                    label: "Shelf Layout"
                    key: "shelf.layout"
                    defaultVal: "bar"
                    choices: [
                        { value: "islands", label: "Islands" },
                        { value: "bar",     label: "Bar" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Shelf Density"
                    key: "shelf.density"
                    defaultVal: "comfortable"
                    choices: [
                        { value: "compact",     label: "Compact" },
                        { value: "comfortable", label: "Comfortable" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Shelf Labels"
                    key: "shelf.labels"
                    defaultVal: "auto"
                    choices: [
                        { value: "auto",   label: "Auto" },
                        { value: "always", label: "Always" },
                        { value: "never",  label: "Never" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Island Style"
                    key: "shelf.islandStyle"
                    defaultVal: "material"
                    choices: [
                        { value: "material", label: "Material" },
                        { value: "glass",    label: "Glass" },
                        { value: "minimal",  label: "Minimal" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Locator Label"
                    key: "shelf.locatorLabel"
                    defaultVal: "auto"
                    choices: [
                        { value: "auto",  label: "Auto" },
                        { value: "index", label: "Index" },
                        { value: "name",  label: "Name" }
                    ]
                }
                OrbitNumberRow { label: "Module Spacing"; unit: "px"; key: "shelf.moduleSpacing"; defaultVal: 7; minVal: 2; maxVal: 20 }
                OrbitNumberRow { label: "Island Padding"; unit: "px"; key: "shelf.islandPadding"; defaultVal: 8; minVal: 4; maxVal: 20 }
            }

            OrbitCard {
                title: "Trail & Stash Pocket"
                OrbitToggleRow { label: "Show Recent Trail"; key: "showTrail"; defaultVal: true }
                OrbitNumberRow { label: "Trail Items"; key: "trailItems"; defaultVal: 5; minVal: 2; maxVal: 10 }
                OrbitChoiceRow {
                    label: "Trail Scope"
                    key: "shelf.trailScope"
                    defaultVal: "output"
                    choices: [
                        { value: "output", label: "Current Monitor" },
                        { value: "all",    label: "All Monitors" }
                    ]
                }
                OrbitToggleRow { label: "Show Stash Pocket"; key: "showStash"; defaultVal: true }
                OrbitToggleRow { label: "Show New Workspace Drop"; key: "showNewWorkspaceDrop"; defaultVal: true }
                OrbitChoiceRow {
                    label: "Stash Restore Mode"
                    key: "stashRestoreMode"
                    defaultVal: "active"
                    choices: [
                        { value: "active", label: "Active Workspace" },
                        { value: "origin", label: "Original Workspace" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Pocket Layout"
                    key: "pocket.layout"
                    defaultVal: "shelf"
                    choices: [
                        { value: "shelf", label: "Shelf" },
                        { value: "strip", label: "Strip" },
                        { value: "grid",  label: "Grid" }
                    ]
                }
                OrbitToggleRow { label: "Show Pocket Previews"; key: "pocket.showPreviews"; defaultVal: true }
            }
        }

        // ============================================================
        // SECTION 5: MOTION & BACKDROP BLUR
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            spacing: s(10)
            visible: orbitTab.activeSection === "motion"

            OrbitCard {
                title: "Presentation & Entry Animation"
                OrbitChoiceRow {
                    label: "Presentation Preset"
                    key: "presentation.preset"
                    defaultVal: "balanced"
                    choices: [
                        { value: "snappy",    label: "Snappy" },
                        { value: "balanced",  label: "Balanced" },
                        { value: "cinematic", label: "Cinematic" },
                        { value: "minimal",   label: "Minimal" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Entry Style"
                    key: "presentation.entryStyle"
                    defaultVal: "zoom"
                    choices: [
                        { value: "zoom",  label: "Zoom" },
                        { value: "slide", label: "Slide" },
                        { value: "fade",  label: "Fade" },
                        { value: "none",  label: "None" }
                    ]
                }
                OrbitChoiceRow {
                    label: "Entry Direction"
                    key: "presentation.direction"
                    defaultVal: "up"
                    choices: [
                        { value: "up",     label: "Up" },
                        { value: "down",   label: "Down" },
                        { value: "left",   label: "Left" },
                        { value: "right",  label: "Right" },
                        { value: "center", label: "Center" }
                    ]
                }
                OrbitNumberRow { label: "Entry Distance"; unit: "px"; key: "presentation.distance"; defaultVal: 24; minVal: 0; maxVal: 120 }
                OrbitNumberRow { label: "Enter Duration"; unit: "ms"; key: "presentation.enterDurationMs"; defaultVal: 240; minVal: 60; maxVal: 600; stepVal: 10 }
                OrbitNumberRow { label: "Exit Duration"; unit: "ms"; key: "presentation.exitDurationMs"; defaultVal: 180; minVal: 60; maxVal: 500; stepVal: 10 }
            }

            OrbitCard {
                title: "Navigation Motion"
                OrbitChoiceRow {
                    label: "Motion Preset"
                    key: "navigationMotion.preset"
                    defaultVal: "cinematic"
                    choices: [
                        { value: "fluid",     label: "Fluid" },
                        { value: "snappy",    label: "Snappy" },
                        { value: "cinematic", label: "Cinematic" },
                        { value: "balanced",  label: "Balanced" },
                        { value: "classic",   label: "Classic" },
                        { value: "spatial",   label: "Spatial" },
                        { value: "minimal",   label: "Minimal" }
                    ]
                }
                OrbitNumberRow { label: "Navigation Duration"; unit: "ms"; key: "navigationMotion.durationMs"; defaultVal: 320; minVal: 80; maxVal: 700; stepVal: 10 }
                OrbitChoiceRow {
                    label: "Easing Curve"
                    key: "navigationMotion.easing"
                    defaultVal: "smooth"
                    choices: [
                        { value: "smooth",  label: "Smooth" },
                        { value: "spring",  label: "Spring" },
                        { value: "easeOut", label: "Ease Out" },
                        { value: "linear",  label: "Linear" }
                    ]
                }
            }

            OrbitCard {
                title: "Backdrop & Blur"
                OrbitChoiceRow {
                    label: "Backdrop Blur Mode"
                    key: "backdropBlurMode"
                    defaultVal: "off"
                    choices: [
                        { value: "off",   label: "Off" },
                        { value: "shell", label: "Shell" },
                        { value: "live",  label: "Live" }
                    ]
                }
                OrbitNumberRow { label: "Scrim Dim"; unit: "%"; key: "scrimDim"; defaultVal: 45; minVal: 0; maxVal: 90 }
                OrbitNumberRow { label: "Blur Strength"; key: "backdropBlurStrength"; defaultVal: 32; minVal: 0; maxVal: 100 }
                OrbitNumberRow { label: "Blur Saturation"; key: "backdropBlurSaturation"; defaultVal: 110; minVal: 0; maxVal: 200 }
                OrbitNumberRow { label: "Blur Tint"; key: "backdropBlurTint"; defaultVal: 20; minVal: 0; maxVal: 100 }
            }
        }
        }
    }
}
