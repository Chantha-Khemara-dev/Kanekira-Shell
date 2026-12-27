import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"
import "../reusables/inputs"

GuideTab {
    id: shortcutsTab

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { shortcutsTab.brutalCfgRev++; }
        function onSettingsLoaded() { shortcutsTab.brutalCfgRev++; }
        function onRawSettingsChanged() { shortcutsTab.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void shortcutsTab.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    property var allSections: []
    property string selectedCategory: "all"
    property string searchQuery: ""

    readonly property string niriConfigDir: {
        const envCfg = Quickshell.env("NIRI_CONFIG") || "";
        if (envCfg.length > 0) {
            const slash = envCfg.lastIndexOf("/");
            if (slash > 0) return envCfg.slice(0, slash);
        }
        return Quickshell.env("HOME") + "/.config/niri";
    }

    FileView {
        id: bindsFile
        path: shortcutsTab.niriConfigDir + "/config.d/70-binds.kdl"
        watchChanges: true
        onLoaded: shortcutsTab.parseBinds()
        onFileChanged: bindsFile.reload()
    }

    FileView {
        id: extraBindsFile
        path: shortcutsTab.niriConfigDir + "/config.d/90-user-extra.kdl"
        watchChanges: true
        onLoaded: shortcutsTab.parseBinds()
        onFileChanged: extraBindsFile.reload()
    }

    function normalizeCategory(rawTitle) {
        const t = (rawTitle || "").toLowerCase();
        if (t.indexOf("session") >= 0 || t.indexOf("serpantinum") >= 0 || t.indexOf("launcher") >= 0)
            return "Shell & Apps";
        if (t.indexOf("window") >= 0 || t.indexOf("column") >= 0 || t.indexOf("focus") >= 0)
            return "Windows";
        if (t.indexOf("workspace") >= 0 || t.indexOf("monitor") >= 0 || t.indexOf("hdmi") >= 0)
            return "Workspaces & Monitors";
        if (t.indexOf("screenshot") >= 0)
            return "Screenshots";
        if (t.indexOf("hardware") >= 0 || t.indexOf("zoom") >= 0)
            return "Media & Zoom";
        return "Custom";
    }

    function cleanDesc(comment, action) {
        if (comment && comment.length > 0) {
            let str = comment.replace(/\([^)]*\)/g, "").replace(/\s+/g, " ").trim();
            const dashIdx = str.indexOf(" — ");
            if (dashIdx > 0) str = str.slice(0, dashIdx);
            const dotIdx = str.indexOf(". ");
            if (dotIdx > 0 && dotIdx < 48) str = str.slice(0, dotIdx);
            str = str.replace(/[.:]+$/, "").trim();
            if (str.length > 38) str = str.slice(0, 35).trim() + "...";
            if (str.length > 0) return str;
        }
        let a = action.replace(/^spawn\s+/, "").replace(/"/g, "").trim();
        a = a.replace(/\/home\/[^/]+\/\.local\/bin\//g, "");
        a = a.replace(/serpantinum msg toggle /g, "Toggle ");
        a = a.replace(/serpantinum /g, "");
        a = a.replace(/--/g, "").replace(/-/g, " ").replace(/\s+/g, " ").trim();
        return a.length > 0 ? (a.charAt(0).toUpperCase() + a.slice(1)) : action;
    }

    function parseSource(text, defaultCat) {
        if (!text) return [];
        const lines = text.split("\n");
        let items = [];
        let curCat = normalizeCategory(defaultCat);
        let inBinds = false;
        let lastComment = "";
        let expectCatTitle = false;

        for (let i = 0; i < lines.length; i++) {
            const raw = lines[i].trim();
            if (!inBinds) {
                if (/^binds\s*\{/.test(raw)) inBinds = true;
                continue;
            }
            if (raw === "}") break;

            if (raw.startsWith("// ═")) {
                expectCatTitle = !expectCatTitle;
                continue;
            }
            if (raw.startsWith("//")) {
                const c = raw.replace(/^\/\/\s*/, "").trim();
                if (expectCatTitle && c.length > 0 && !c.startsWith("─")) {
                    curCat = normalizeCategory(c);
                    lastComment = "";
                } else if (c.length > 0 && !c.startsWith("─") && !c.startsWith("═")) {
                    if (lastComment.length === 0) lastComment = c;
                }
                continue;
            }
            if (raw.length === 0) {
                lastComment = "";
                continue;
            }

            const m = raw.match(/^([A-Za-z0-9_+\-]+)(?:\s+[^\{]*)?\{\s*(.+?)\s*;?\s*\}$/);
            if (m) {
                const key = m[1];
                let action = m[2].replace(/;$/, "").trim();
                items.push({
                    cat: curCat,
                    key: key,
                    keys: key.split("+"),
                    desc: cleanDesc(lastComment, action),
                    action: action
                });
                lastComment = "";
            }
        }
        return items;
    }

    function parseBinds() {
        const order = ["Shell & Apps", "Windows", "Workspaces & Monitors", "Screenshots", "Media & Zoom", "Custom"];
        let grouped = {};
        for (let i = 0; i < order.length; i++) grouped[order[i]] = [];

        const mainItems = parseSource(bindsFile.text() || "", "Shell & Apps");
        const extraItems = parseSource(extraBindsFile.text() || "", "Custom");
        const all = mainItems.concat(extraItems);

        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (!grouped[it.cat]) grouped[it.cat] = [];
            grouped[it.cat].push(it);
        }

        let secs = [];
        for (let i = 0; i < order.length; i++) {
            const name = order[i];
            if (grouped[name] && grouped[name].length > 0) {
                secs.push({ title: name, items: grouped[name] });
            }
        }
        shortcutsTab.allSections = secs;
    }

    readonly property var filteredSections: {
        const q = shortcutsTab.searchQuery.trim().toLowerCase();
        const cat = shortcutsTab.selectedCategory;
        let out = [];
        for (let i = 0; i < shortcutsTab.allSections.length; i++) {
            const sec = shortcutsTab.allSections[i];
            if (cat !== "all" && sec.title !== cat) continue;
            let matched = [];
            for (let j = 0; j < sec.items.length; j++) {
                const it = sec.items[j];
                if (q.length === 0
                    || it.key.toLowerCase().indexOf(q) >= 0
                    || it.desc.toLowerCase().indexOf(q) >= 0
                    || it.action.toLowerCase().indexOf(q) >= 0) {
                    matched.push(it);
                }
            }
            if (matched.length > 0) out.push({ title: sec.title, items: matched });
        }
        return out;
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

            // Search & Category Header
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: hdrCol.implicitHeight + s(24)
                radius: shortcutsTab.isBrutal ? s(10) : s(14)
                color: shortcutsTab.isBrutal
                    ? shortcutsTab.brutalCream
                    : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55))
                border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 1
                border.color: shortcutsTab.isBrutal
                    ? shortcutsTab.brutalInk
                    : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))

                ColumnLayout {
                    id: hdrCol
                    anchors.fill: parent
                    anchors.margins: s(12)
                    spacing: s(10)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(10)
                        Rectangle {
                            width: s(30); height: s(30)
                            radius: shortcutsTab.isBrutal ? s(7) : s(9)
                            color: shortcutsTab.isBrutal ? shortcutsTab.brutalYellow : Qt.alpha("#f9e2af", 0.16)
                            border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 0
                            border.color: shortcutsTab.brutalInk
                            Text {
                                anchors.centerIn: parent
                                text: "󰌌"
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : "#f9e2af"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(15)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: s(1)
                            Text {
                                text: "Keyboard Shortcuts"
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(12.5)
                                font.weight: shortcutsTab.isBrutal ? Font.Black : Font.Bold
                            }
                            Text {
                                text: "Mod = Super (Windows Key)"
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInkSub : ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.weight: shortcutsTab.isBrutal ? Font.Bold : Font.Normal
                                font.pixelSize: s(10)
                            }
                        }
                        Rectangle {
                            height: s(28); width: relTxt.implicitWidth + s(18)
                            radius: shortcutsTab.isBrutal ? s(7) : s(8)
                            color: shortcutsTab.isBrutal ? shortcutsTab.brutalTeal : ThemeBackend.surface1
                            border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 0
                            border.color: shortcutsTab.brutalInk
                            Text {
                                id: relTxt
                                anchors.centerIn: parent
                                text: "↻ Reload"
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10.5)
                                font.weight: shortcutsTab.isBrutal ? Font.Black : Font.Bold
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { bindsFile.reload(); extraBindsFile.reload(); }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: s(34)
                        radius: shortcutsTab.isBrutal ? s(8) : s(10)
                        color: shortcutsTab.isBrutal ? shortcutsTab.brutalCreamAlt : ThemeBackend.surface1
                        border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 1
                        border.color: shortcutsTab.isBrutal
                            ? (searchInput.activeFocus ? shortcutsTab.brutalPurple : shortcutsTab.brutalInk)
                            : (searchInput.activeFocus ? ThemeBackend.mauve : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(10)
                            anchors.rightMargin: s(10)
                            spacing: s(8)
                            Text {
                                text: "󰍉"
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.subtext0
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(14)
                            }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.weight: shortcutsTab.isBrutal ? Font.Bold : Font.Normal
                                font.pixelSize: s(11.5)
                                clip: true
                                onTextChanged: shortcutsTab.searchQuery = text
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: searchInput.text.length === 0
                                    text: "Search shortcuts (screenshot, orbit, workspace, Mod+Space)..."
                                    color: shortcutsTab.isBrutal ? shortcutsTab.brutalInkSub : ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                }
                            }
                            Text {
                                visible: searchInput.text.length > 0
                                text: "󰅖"
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.subtext0
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(13)
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: searchInput.text = "" }
                            }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: s(6)
                        Rectangle {
                            readonly property bool isAllAct: shortcutsTab.selectedCategory === "all"
                            height: s(28); width: allCatTxt.implicitWidth + s(18)
                            radius: shortcutsTab.isBrutal ? s(7) : s(8)
                            color: shortcutsTab.isBrutal
                                ? (isAllAct ? shortcutsTab.brutalPurple : shortcutsTab.brutalCreamAlt)
                                : (isAllAct ? ThemeBackend.mauve : ThemeBackend.surface1)
                            border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 0
                            border.color: shortcutsTab.brutalInk
                            Text {
                                id: allCatTxt
                                anchors.centerIn: parent
                                text: "All"
                                color: shortcutsTab.isBrutal
                                    ? shortcutsTab.brutalInk
                                    : (parent.isAllAct ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text))
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(10.5)
                                font.weight: shortcutsTab.isBrutal ? Font.Black : (parent.isAllAct ? Font.Bold : Font.Normal)
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shortcutsTab.selectedCategory = "all" }
                        }
                        Repeater {
                            model: shortcutsTab.allSections
                            Rectangle {
                                id: secPill
                                required property var modelData
                                readonly property bool active: shortcutsTab.selectedCategory === modelData.title
                                height: s(28); width: secTxt.implicitWidth + s(18)
                                radius: shortcutsTab.isBrutal ? s(7) : s(8)
                                color: shortcutsTab.isBrutal
                                    ? (active ? shortcutsTab.brutalTeal : shortcutsTab.brutalCreamAlt)
                                    : (active ? "#74c7ec" : ThemeBackend.surface1)
                                border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 0
                                border.color: shortcutsTab.brutalInk
                                Text {
                                    id: secTxt
                                    anchors.centerIn: parent
                                    text: secPill.modelData.title
                                    color: shortcutsTab.isBrutal
                                        ? shortcutsTab.brutalInk
                                        : (secPill.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text))
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10.5)
                                    font.weight: shortcutsTab.isBrutal ? Font.Black : (secPill.active ? Font.Bold : Font.Normal)
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: shortcutsTab.selectedCategory = secPill.modelData.title }
                            }
                        }
                    }
                }
            }

            // Shortcut Sections
            Repeater {
                model: shortcutsTab.filteredSections
                Rectangle {
                    id: secCard
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredHeight: secCol.implicitHeight + s(24)
                    radius: shortcutsTab.isBrutal ? s(10) : s(14)
                    color: shortcutsTab.isBrutal
                        ? shortcutsTab.brutalCream
                        : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55))
                    border.width: shortcutsTab.isBrutal ? shortcutsTab.brutalBorder : 1
                    border.color: shortcutsTab.isBrutal
                        ? shortcutsTab.brutalInk
                        : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08))

                    ColumnLayout {
                        id: secCol
                        anchors.fill: parent
                        anchors.margins: s(12)
                        spacing: s(10)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: s(8)
                            Text {
                                Layout.fillWidth: true
                                text: secCard.modelData.title
                                color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.mauve
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(12.5)
                                font.weight: shortcutsTab.isBrutal ? Font.Black : Font.Bold
                            }
                            Rectangle {
                                height: s(22); width: cntTxt.implicitWidth + s(14)
                                radius: shortcutsTab.isBrutal ? s(6) : s(10)
                                color: shortcutsTab.isBrutal
                                    ? (secCard.index % 2 === 0 ? shortcutsTab.brutalYellow : shortcutsTab.brutalPurple)
                                    : Qt.alpha(ThemeBackend.mauve, 0.16)
                                border.width: shortcutsTab.isBrutal ? Math.max(1.5, Math.round(s(1.5))) : 0
                                border.color: shortcutsTab.brutalInk
                                Text {
                                    id: cntTxt
                                    anchors.centerIn: parent
                                    text: secCard.modelData.items.length
                                    color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.mauve
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    font.weight: Font.Black
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: mainCol.width >= s(640) ? 2 : 1
                            columnSpacing: s(10)
                            rowSpacing: s(6)

                            Repeater {
                                model: secCard.modelData.items
                                Rectangle {
                                    id: itemRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: s(38)
                                    radius: shortcutsTab.isBrutal ? s(8) : s(9)
                                    color: shortcutsTab.isBrutal
                                        ? shortcutsTab.brutalCreamAlt
                                        : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.36)
                                    border.width: shortcutsTab.isBrutal ? Math.max(1.5, Math.round(s(1.5))) : 0
                                    border.color: shortcutsTab.brutalInk

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: s(10)
                                        anchors.rightMargin: s(10)
                                        spacing: s(8)

                                        Text {
                                            Layout.fillWidth: true
                                            text: itemRow.modelData.desc
                                            color: shortcutsTab.isBrutal ? shortcutsTab.brutalInk : ThemeBackend.text
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(11)
                                            font.weight: shortcutsTab.isBrutal ? Font.Bold : Font.Medium
                                            elide: Text.ElideRight
                                        }

                                        Row {
                                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                            spacing: s(4)
                                            Repeater {
                                                model: itemRow.modelData.keys
                                                Rectangle {
                                                    id: keyCap
                                                    required property string modelData
                                                    readonly property bool isMod: ["Mod", "Super", "Ctrl", "Alt", "Shift"].includes(modelData)
                                                    height: s(22)
                                                    width: Math.max(s(22), keyTxt.implicitWidth + s(10))
                                                    radius: shortcutsTab.isBrutal ? s(5) : s(6)
                                                    color: shortcutsTab.isBrutal
                                                        ? (isMod ? shortcutsTab.brutalYellow : shortcutsTab.brutalCream)
                                                        : (isMod ? Qt.alpha(ThemeBackend.mauve, 0.20) : ThemeBackend.surface2)
                                                    border.width: shortcutsTab.isBrutal ? Math.max(1.5, Math.round(s(1.5))) : 1
                                                    border.color: shortcutsTab.isBrutal
                                                        ? shortcutsTab.brutalInk
                                                        : (isMod ? Qt.alpha(ThemeBackend.mauve, 0.42) : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.12))
                                                    Text {
                                                        id: keyTxt
                                                        anchors.centerIn: parent
                                                        text: keyCap.modelData
                                                        color: shortcutsTab.isBrutal
                                                            ? shortcutsTab.brutalInk
                                                            : (keyCap.isMod ? ThemeBackend.mauve : ThemeBackend.text)
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: s(10)
                                                        font.weight: shortcutsTab.isBrutal ? Font.Black : Font.Bold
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
            }
        }
    }
}