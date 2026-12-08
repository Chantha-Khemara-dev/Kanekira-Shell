import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../"
import "../reusables"

Item {
    id: root

    property var leadingSections: []
    property var redactor: null
    property real maxWidth: 0
    property Component leadingComponent: null
    default property alias actions: actionsRow.data

    property int currentIndex: 0
    property string searchQuery: ""

    readonly property bool panelOpen: (root.currentIndex >= 0 && root.currentIndex < root.sections.length)
    property Item glassBackdropItem: pickerSurface.backdrop

    readonly property real pad: s(10)
    readonly property real headHeight: s(28)
    readonly property real headGap: s(8)
    readonly property real pictureHeight: s(58)
    readonly property real nameGap: s(4)
    readonly property real nameHeight: s(14)
    readonly property real cardAreaHeight: root.pictureHeight + root.nameGap + root.nameHeight + s(4)
    readonly property real tileGap: s(8)
    readonly property real controlHeight: s(28)

    readonly property real filletRadius: s(18)

    signal leadingItemActivated(string id)

    function s(val) { return Scaler.s(val); }
    function keyOf(entry) { return entry.kind + ":" + entry.id; }

    readonly property var sections: {
        let types = WidgetRegistry.types;
        let placed = {};
        let out = [];

        for (let sec of root.leadingSections) {
            let items = (sec.items || []).map(it => Object.assign({ kind: "leading" }, it));
            if (items.length > 0) out.push({ id: sec.id, name: sec.name, icon: sec.icon, items: items });
        }

        let widgetItem = id => ({ kind: "widget", id: id, icon: types[id].icon || "", name: types[id].name || id, category: types[id].category || "" });

        let allWidgetsList = [];
        for (let cat of WidgetRegistry.categories) {
            let items = Object.keys(types).filter(id => types[id].category === cat.id).map(widgetItem);
            items.forEach(it => { placed[it.id] = true; allWidgetsList.push(it); });
            if (items.length > 0) out.push({ id: cat.id, name: cat.name, icon: cat.icon, items: items });
        }

        let rest = Object.keys(types).filter(id => !placed[id]).map(widgetItem);
        rest.forEach(it => allWidgetsList.push(it));
        if (rest.length > 0) {
            out.push({
                id: "__other",
                name: I18n.t("widgets.redactor.category.other", "Other"),
                icon: String.fromCodePoint(0xF0431),
                items: rest
            });
        }

        if (out.length > 0 && root.leadingSections.length === 0) {
            out.unshift({
                id: "__all",
                name: I18n.t("widgets.redactor.category.all", "All"),
                icon: "󰕰",
                items: allWidgetsList
            });
            out.push({
                id: "__style",
                name: I18n.t("widgets.redactor.category.style", "Style"),
                icon: "󰏘",
                items: []
            });
        }

        return out;
    }

    readonly property bool isStyleTab: {
        let sec = root.sections[root.currentIndex];
        return sec ? (sec.id === "__style") : false;
    }

    property string styleMode: "dark"
    property int styleRadius: ThemeBackend.borderRadius
    property int styleOpacity: Math.round((ThemeBackend.elementOpacity !== undefined ? ThemeBackend.elementOpacity : 1.0) * 100)
    property bool styleBlur: ThemeBackend.blurBackground
    property string styleBlurType: ThemeBackend.blurStyle || "blur"

    function syncStyleProps() {
        let cur = Config.getSetting("theme", {});
        root.styleMode = (cur.mode === "light") ? "light" : "dark";
        root.styleRadius = (cur.borderRadius !== undefined) ? cur.borderRadius : ThemeBackend.borderRadius;
        root.styleOpacity = (cur.elementOpacity !== undefined) ? Math.round(cur.elementOpacity) : Math.round((ThemeBackend.elementOpacity ?? 1.0) * 100);
        root.styleBlur = (cur.blurBackground !== undefined) ? !!cur.blurBackground : ThemeBackend.blurBackground;
        root.styleBlurType = cur.blurStyle || ThemeBackend.blurStyle || "blur";
    }

    function setThemeField(key, val) {
        let cur = Config.getSetting("theme", { borderRadius: 8, elementOpacity: 100, blurBackground: false, blurStyle: "blur", mode: "dark", activePreset: "Matugen", matugen: true });
        let copy = Object.assign({}, cur);
        copy[key] = val;
        Config.setSetting("theme", copy);
        if (key === "borderRadius" && typeof ThemeBackend !== "undefined" && typeof ThemeBackend.reloadColors === "function") {
            ThemeBackend.reloadColors();
        }
    }

    function setColorMode(mode) {
        root.styleMode = mode;
        let cur = Config.getSetting("theme", { borderRadius: 8, elementOpacity: 100, blurBackground: false, blurStyle: "blur", mode: "dark", activePreset: "Matugen", matugen: true });
        let copy = Object.assign({}, cur, { mode: mode });
        Config.setSetting("theme", copy);
        if (typeof AppTheming !== "undefined" && typeof AppTheming.requestColorSchemeSync === "function") {
            AppTheming.requestColorSchemeSync();
        }
        let wp = (typeof Matugen !== "undefined" && Matugen.lastWallpaper) ? Matugen.lastWallpaper : "";
        if (wp && wp !== "" && typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
            Matugen.generate(wp, mode, copy.schemeType);
        }
    }

    function removeLatestOfType(widgetId) {
        if (!root.redactor || !root.redactor.activeWidgetsModel) return;
        let m = root.redactor.activeWidgetsModel;
        for (let i = m.count - 1; i >= 0; i--) {
            let item = m.get(i);
            if (item && (item.wType === widgetId || item.type === widgetId)) {
                root.redactor.removeWidget(item.wId || item.id);
                break;
            }
        }
    }

    readonly property var allItems: {
        let seen = {};
        let out = [];
        for (let sec of root.sections) {
            for (let it of sec.items) {
                let key = root.keyOf(it);
                if (seen[key]) continue;
                seen[key] = true;
                out.push(it);
            }
        }
        return out;
    }

    readonly property var shownItems: {
        let sec = root.sections[root.currentIndex];
        let items = sec ? sec.items : [];
        let q = (root.searchQuery || "").trim().toLowerCase();
        if (q.length > 0) {
            let source = (sec && sec.id !== "__all") ? sec.items : root.allItems;
            items = source.filter(it => {
                let name = (it.name || "").toLowerCase();
                let id = (it.id || "").toLowerCase();
                let cat = (it.category || "").toLowerCase();
                return name.includes(q) || id.includes(q) || cat.includes(q);
            });
        }
        return items;
    }

    function isWidgetActive(widgetId) {
        if (!root.redactor || !root.redactor.activeWidgetsModel) return false;
        let count = root.redactor.activeWidgetsModel.count;
        for (let i = 0; i < count; i++) {
            let item = root.redactor.activeWidgetsModel.get(i);
            if (item && (item.wType === widgetId || item.type === widgetId)) return true;
        }
        return false;
    }

    function cardWidthFor(id) {
        if (id === "sysall" || id === "music" || id === "visualizer" || id === "cpu" || id === "ram" || id === "disk" || id === "github" || id === "image") {
            return s(96);
        }
        if (id === "weather" || id === "timer" || id === "temp" || id === "battery") {
            return s(76);
        }
        return s(62);
    }

    function activate(entry) {
        if (!entry) return;
        if (entry.kind === "leading") {
            root.leadingItemActivated(entry.id);
        } else if (root.redactor) {
            root.redactor.addWidget(entry.id);
        }
    }

    function cycleSection(step) {
        let n = root.sections.length;
        if (n === 0) return;
        let from = root.currentIndex < 0 ? (step > 0 ? -1 : 0) : root.currentIndex;
        root.toggleSection(((from + step) % n + n) % n);
    }

    function toggleSection(index) {
        if (root.currentIndex === index) {
            root.currentIndex = -1;
            return;
        }
        root.currentIndex = index;
        tilesFlick.contentX = 0;
    }

    function close() {
        root.currentIndex = -1;
    }

    function dismiss() {
        if (!root.panelOpen) return false;
        root.close();
        return true;
    }

    readonly property real targetHeight: root.panelOpen
        ? (root.pad * 2 + root.headHeight + root.headGap + root.cardAreaHeight)
        : (root.pad * 2 + root.headHeight)

    implicitWidth: {
        let target = root.maxWidth > 0 ? root.maxWidth : s(1280);
        return Math.max(s(640), target);
    }
    implicitHeight: root.targetHeight
    width: implicitWidth
    height: implicitHeight
    Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutQuint } }

    onSectionsChanged: if (root.currentIndex >= root.sections.length) root.currentIndex = 0

    Component.onCompleted: {
        if (root.sections.length > 0 && root.currentIndex < 0) {
            root.currentIndex = 0;
        }
    }

    Shortcut {
        sequences: ["Tab", "Right"]
        enabled: root.visible && root.panelOpen
        onActivated: root.cycleSection(1)
    }

    Shortcut {
        sequences: ["Backtab", "Left"]
        enabled: root.visible && root.panelOpen
        onActivated: root.cycleSection(-1)
    }

    Repeater {
        model: Math.min(9, root.sections.length)
        Item {
            required property int index
            Shortcut {
                sequence: String(index + 1)
                enabled: root.visible
                onActivated: root.toggleSection(index)
            }
        }
    }

    AttachedSurface {
        id: pickerSurface
        kind: "widgetpicker"
        offset: {
            root.x;
            root.y;
            root.width;
            root.height;
            return root.mapToItem(null, 0, 0);
        }
        rects: [
            { x: 0, y: 0, w: root.width, h: root.height, r: [root.filletRadius, root.filletRadius, root.filletRadius, root.filletRadius] }
        ]
        filletRadius: 0
    }

    // Unified iNiR-style Floating Glass Shelf
    Rectangle {
        id: shelfBg
        anchors.fill: parent
        radius: root.filletRadius
        color: ThemeBackend.liquidGlass ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, ThemeBackend.blurBackground ? ThemeBackend.elementOpacity : 0.90)
        border.width: ThemeBackend.liquidGlass ? 0 : 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        clip: true

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        // Subtle top inner sheen
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.filletRadius
            anchors.rightMargin: root.filletRadius
            height: 1
            color: Qt.rgba(1, 1, 1, 0.12)
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        // ── Top Header Row ──
        RowLayout {
            id: headRow
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: root.pad
            anchors.leftMargin: root.pad
            anchors.rightMargin: root.pad
            height: root.headHeight
            spacing: s(10)

            // Leading Actions (Undo / Redo)
            Loader {
                id: leadingLoader
                Layout.alignment: Qt.AlignVCenter
                active: root.leadingComponent !== null
                visible: active
                sourceComponent: root.leadingComponent
            }

            // Segmented Category Tabs
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredHeight: root.headHeight
                Layout.preferredWidth: Math.min(chipFlick.contentWidth + s(6), s(520))
                Layout.fillWidth: false
                radius: root.headHeight / 2
                color: Qt.rgba(1, 1, 1, 0.05)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                Flickable {
                    id: chipFlick
                    anchors.fill: parent
                    anchors.margins: s(3)
                    contentWidth: chipRow.implicitWidth
                    contentHeight: height
                    clip: true
                    interactive: contentWidth > width
                    flickableDirection: Flickable.HorizontalFlick
                    boundsBehavior: Flickable.StopAtBounds

                    Row {
                        id: chipRow
                        height: chipFlick.height
                        spacing: s(2)

                        Repeater {
                            id: chipRepeater
                            model: root.sections

                            Rectangle {
                                id: tabPill
                                required property var modelData
                                required property int index
                                readonly property bool current: root.currentIndex === index

                                height: chipFlick.height
                                width: tabLabel.implicitWidth + s(22)
                                radius: height / 2
                                color: tabPill.current
                                    ? Qt.rgba(1, 1, 1, 0.14)
                                    : (tabHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")
                                border.width: 0
                                Behavior on color { ColorAnimation { duration: 130 } }

                                Text {
                                    id: tabLabel
                                    anchors.centerIn: parent
                                    text: tabPill.modelData.name || ""
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.bold: tabPill.current
                                    color: tabPill.current ? ThemeBackend.blue : (tabHover.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                }

                                MouseArea {
                                    id: tabHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleSection(tabPill.index)
                                }
                            }
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Trailing Actions (Search, Grid, Clear, Done)
            RowLayout {
                id: actionsRow
                Layout.alignment: Qt.AlignVCenter
                spacing: s(6)
            }
        }

        // Subtle horizontal divider between header row and widget carousel
        Rectangle {
            anchors.top: headRow.bottom
            anchors.topMargin: Math.round(root.headGap / 2)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.pad
            anchors.rightMargin: root.pad
            height: 1
            visible: root.panelOpen
            color: Qt.rgba(1, 1, 1, 0.06)
        }

        // ── Bottom Horizontal Widget Carousel ──
        Item {
            id: carouselWrap
            anchors.top: headRow.bottom
            anchors.topMargin: root.headGap
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: root.pad
            anchors.rightMargin: root.pad
            anchors.bottomMargin: root.pad
            visible: root.panelOpen
            opacity: root.panelOpen ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 160 } }

            Text {
                visible: !root.isStyleTab && root.shownItems.length === 0
                anchors.centerIn: parent
                text: I18n.t("widgets.redactor.no_results", "Nothing found")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(12)
                color: ThemeBackend.subtext0
            }

            // ── iNiR-style Horizontal Style Editor Page ──
            Flickable {
                id: styleFlick
                anchors.fill: parent
                visible: root.isStyleTab
                contentWidth: styleRow.implicitWidth
                contentHeight: height
                clip: true
                interactive: contentWidth > width
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds

                onVisibleChanged: if (visible) root.syncStyleProps()

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        let delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y;
                        let maxScroll = Math.max(0, styleFlick.contentWidth - styleFlick.width);
                        styleFlick.contentX = Math.max(0, Math.min(maxScroll, styleFlick.contentX - delta));
                    }
                }

                Row {
                    id: styleRow
                    height: styleFlick.height
                    spacing: s(12)

                    // 1) Color Mode (Dark / Light)
                    Rectangle {
                        height: root.cardAreaHeight
                        width: s(200)
                        radius: s(12)
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - s(24)
                            spacing: s(10)

                            Row {
                                spacing: s(6)
                                Text { text: "󰔎"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.blue; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: I18n.t("guide.theme.mode.title", "Color mode"); font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; anchors.verticalCenter: parent.verticalCenter }
                            }

                            Row {
                                width: parent.width
                                spacing: s(6)
                                Repeater {
                                    model: [
                                        { id: "dark", label: I18n.t("guide.theme.mode.dark", "Dark"), icon: "󰖔" },
                                        { id: "light", label: I18n.t("guide.theme.mode.light", "Light"), icon: "󰖙" }
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool active: root.styleMode === modelData.id
                                        width: (parent.width - s(6)) / 2
                                        height: s(32)
                                        radius: s(8)
                                        color: active ? ThemeBackend.blue : Qt.rgba(1, 1, 1, 0.07)
                                        Row {
                                            anchors.centerIn: parent
                                            spacing: s(5)
                                            Text { text: modelData.icon; font.family: ThemeBackend.iconFont; font.pixelSize: s(13); color: active ? ThemeBackend.crust : ThemeBackend.text; anchors.verticalCenter: parent.verticalCenter }
                                            Text { text: modelData.label; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: active; color: active ? ThemeBackend.crust : ThemeBackend.text; anchors.verticalCenter: parent.verticalCenter }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.setColorMode(modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 2) Corner Radius
                    Rectangle {
                        height: root.cardAreaHeight
                        width: s(270)
                        radius: s(12)
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - s(24)
                            spacing: s(10)

                            Row {
                                width: parent.width
                                Row {
                                    spacing: s(6)
                                    Text { text: "󰞁"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.mauve; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: I18n.t("guide.theme.radius.title", "Corner radius"); font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Item { width: s(12); height: 1 }
                                Text { text: root.styleRadius + "px"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.mauve; anchors.verticalCenter: parent.verticalCenter }
                            }

                            Row {
                                width: parent.width
                                spacing: s(5)
                                Repeater {
                                    model: [0, 8, 12, 18, 24]
                                    Rectangle {
                                        required property int modelData
                                        readonly property bool active: root.styleRadius === modelData
                                        width: (parent.width - s(20)) / 5
                                        height: s(32)
                                        radius: s(8)
                                        color: active ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.07)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(11)
                                            font.bold: active
                                            color: active ? ThemeBackend.crust : ThemeBackend.text
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                root.styleRadius = modelData;
                                                root.setThemeField("borderRadius", modelData);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 3) Element Opacity
                    Rectangle {
                        height: root.cardAreaHeight
                        width: s(250)
                        radius: s(12)
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - s(24)
                            spacing: s(12)

                            Row {
                                width: parent.width
                                Row {
                                    spacing: s(6)
                                    Text { text: "󰃟"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.teal; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: I18n.t("guide.theme.element_opacity.title", "Element opacity"); font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; anchors.verticalCenter: parent.verticalCenter }
                                }
                                Item { width: s(10); height: 1 }
                                Text { text: root.styleOpacity + "%"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.teal; anchors.verticalCenter: parent.verticalCenter }
                            }

                            Draggable {
                                width: parent.width
                                height: s(20)
                                from: 15
                                to: 100
                                stepSize: 1
                                defaultValue: 100
                                showValueBubble: false
                                value: root.styleOpacity
                                backgroundColor: Qt.rgba(1, 1, 1, 0.10)
                                accentColor: ThemeBackend.teal
                                handleColor: ThemeBackend.text
                                handleBorderColor: ThemeBackend.crust
                                onMoved: (val) => {
                                    let r = Math.round(val);
                                    if (root.styleOpacity !== r) {
                                        root.styleOpacity = r;
                                        root.setThemeField("elementOpacity", r);
                                    }
                                }
                                onDragFinished: root.setThemeField("elementOpacity", root.styleOpacity)
                            }
                        }
                    }

                    // 4) Background Blur / Liquid Glass
                    Rectangle {
                        height: root.cardAreaHeight
                        width: s(260)
                        radius: s(12)
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        Column {
                            anchors.centerIn: parent
                            width: parent.width - s(24)
                            spacing: s(10)

                            Row {
                                spacing: s(6)
                                Text { text: "󰂵"; font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.peach; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: I18n.t("guide.theme.blur_background.title", "Glass & Blur"); font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; anchors.verticalCenter: parent.verticalCenter }
                            }

                            Row {
                                width: parent.width
                                spacing: s(5)
                                Repeater {
                                    model: [
                                        { id: "off", label: "Off" },
                                        { id: "blur", label: "Blur" },
                                        { id: "liquid", label: "Liquid" }
                                    ]
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool active: modelData.id === "off"
                                            ? !root.styleBlur
                                            : (root.styleBlur && root.styleBlurType === modelData.id)
                                        width: (parent.width - s(10)) / 3
                                        height: s(32)
                                        radius: s(8)
                                        color: active ? ThemeBackend.peach : Qt.rgba(1, 1, 1, 0.07)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(11)
                                            font.bold: active
                                            color: active ? ThemeBackend.crust : ThemeBackend.text
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.id === "off") {
                                                    root.styleBlur = false;
                                                    root.setThemeField("blurBackground", false);
                                                } else {
                                                    root.styleBlur = true;
                                                    root.styleBlurType = modelData.id;
                                                    let cur = Config.getSetting("theme", { borderRadius: 8, elementOpacity: 100, blurBackground: false, blurStyle: "blur", mode: "dark" });
                                                    let copy = Object.assign({}, cur, { blurBackground: true, blurStyle: modelData.id });
                                                    Config.setSetting("theme", copy);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 5) Full Theme Settings Button
                    Rectangle {
                        height: root.cardAreaHeight
                        width: s(160)
                        radius: s(12)
                        color: fullStyleHover.containsMouse ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: fullStyleHover.containsMouse ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.5) : Qt.rgba(1, 1, 1, 0.08)

                        Column {
                            anchors.centerIn: parent
                            spacing: s(6)
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "󰒓"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(22)
                                color: ThemeBackend.blue
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: I18n.t("widgets.redactor.all_style", "Theme & Presets")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(11)
                                font.bold: true
                                color: ThemeBackend.text
                            }
                        }

                        MouseArea {
                            id: fullStyleHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["serpantinum", "settings"])
                        }
                    }
                }
            }

            Flickable {
                id: tilesFlick
                anchors.fill: parent
                visible: !root.isStyleTab
                contentWidth: tileRow.implicitWidth
                contentHeight: height
                clip: true
                interactive: contentWidth > width
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds

                Behavior on contentX {
                    enabled: !tilesFlick.dragging && !tilesFlick.flicking
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        let delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y) ? event.angleDelta.x : event.angleDelta.y;
                        let maxScroll = Math.max(0, tilesFlick.contentWidth - tilesFlick.width);
                        tilesFlick.contentX = Math.max(0, Math.min(maxScroll, tilesFlick.contentX - delta));
                    }
                }

                Row {
                    id: tileRow
                    height: tilesFlick.height
                    spacing: root.tileGap
                    leftPadding: s(4)
                    rightPadding: s(4)
                    topPadding: s(3)

                    Repeater {
                        model: root.shownItems

                        Item {
                            id: tile
                            required property var modelData
                            readonly property string wId: tile.modelData.id || ""
                            readonly property bool isPlaced: root.isWidgetActive(tile.wId)
                            readonly property real cardW: root.cardWidthFor(tile.wId)

                            width: Math.max(cardPlate.width, nameLabel.implicitWidth + s(4))
                            height: tileRow.height - tileRow.topPadding

                            Column {
                                anchors.fill: parent
                                spacing: root.nameGap

                                // Rich Mini-Preview Card Plate
                                Rectangle {
                                    id: cardPlate
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: tile.cardW
                                    height: root.pictureHeight
                                    radius: s(14)
                                    color: cardArea.containsMouse
                                        ? Qt.rgba(1, 1, 1, 0.12)
                                        : (tile.isPlaced ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.09) : Qt.rgba(1, 1, 1, 0.055))
                                    border.width: 1
                                    border.color: cardArea.containsMouse
                                        ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.72)
                                        : (tile.isPlaced ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.48) : Qt.rgba(1, 1, 1, 0.09))
                                    clip: true

                                    scale: cardArea.pressed ? 0.96 : (cardArea.containsMouse ? 1.02 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    // Subtle dim if already placed on desktop
                                    Item {
                                        anchors.fill: parent
                                        opacity: tile.isPlaced ? 0.55 : 1.0
                                        Behavior on opacity { NumberAnimation { duration: 160 } }

                                        // 1) CLOCK ("time", "iris_clock", "end4_clock")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "time" || tile.wId === "iris_clock" || tile.wId === "end4_clock"
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: s(40); height: s(40); radius: s(20)
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "#2b2438" }
                                                    GradientStop { position: 1.0; color: "#1a1625" }
                                                }
                                                border.width: 2
                                                border.color: "#fb923c"
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    anchors.verticalCenterOffset: -s(5)
                                                    width: 2; height: s(10); radius: 1
                                                    color: "#fb923c"
                                                }
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    anchors.horizontalCenterOffset: s(4)
                                                    width: s(9); height: 2; radius: 1
                                                    color: "#f8fafc"
                                                }
                                                Rectangle {
                                                    anchors.centerIn: parent
                                                    width: s(4); height: s(4); radius: s(2)
                                                    color: "#fb923c"
                                                }
                                            }
                                        }

                                        // 2) WEATHER ("weather", "iris_weather", "end4_weather")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "weather" || tile.wId === "iris_weather" || tile.wId === "end4_weather"
                                            Rectangle {
                                                anchors.fill: parent; anchors.margins: s(4); radius: s(9)
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "#1e3a5f" }
                                                    GradientStop { position: 1.0; color: "#0f2137" }
                                                }
                                                Row {
                                                    anchors.centerIn: parent
                                                    spacing: s(5)
                                                    Text {
                                                        text: "󰖕"
                                                        font.family: ThemeBackend.iconFont
                                                        font.pixelSize: s(21)
                                                        color: "#fbbf24"
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                    Text {
                                                        text: "28°"
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: s(13)
                                                        font.bold: true
                                                        color: "#f8fafc"
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                            }
                                        }

                                        // 3) MUSIC ("music", "end4_media")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "music" || tile.wId === "end4_media"
                                            Rectangle {
                                                anchors.fill: parent; anchors.margins: s(4); radius: s(9)
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "#3b1d4a" }
                                                    GradientStop { position: 1.0; color: "#1d142c" }
                                                }
                                                Row {
                                                    anchors.fill: parent; anchors.margins: s(6); spacing: s(7)
                                                    Rectangle {
                                                        width: s(32); height: s(32); radius: s(7)
                                                        gradient: Gradient {
                                                            GradientStop { position: 0.0; color: "#ec4899" }
                                                            GradientStop { position: 1.0; color: "#8b5cf6" }
                                                        }
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "󰎈"
                                                            font.family: ThemeBackend.iconFont
                                                            font.pixelSize: s(16)
                                                            color: "#ffffff"
                                                        }
                                                    }
                                                    Column {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        spacing: s(3)
                                                        Rectangle { width: s(36); height: s(4); radius: 2; color: "#f8fafc" }
                                                        Rectangle { width: s(24); height: s(3); radius: 1.5; color: Qt.rgba(1, 1, 1, 0.45) }
                                                        Row {
                                                            spacing: s(5)
                                                            Text { text: "󰒮"; font.family: ThemeBackend.iconFont; font.pixelSize: s(9); color: Qt.rgba(1, 1, 1, 0.7) }
                                                            Text { text: "󰐊"; font.family: ThemeBackend.iconFont; font.pixelSize: s(10); color: "#f472b6" }
                                                            Text { text: "󰒭"; font.family: ThemeBackend.iconFont; font.pixelSize: s(9); color: Qt.rgba(1, 1, 1, 0.7) }
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // 4) VISUALIZER ("visualizer", "end4_visualizer")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "visualizer" || tile.wId === "end4_visualizer"
                                            Row {
                                                anchors.centerIn: parent
                                                spacing: s(3.5)
                                                Repeater {
                                                    model: [
                                                        { h: 12, c: "#38bdf8" }, { h: 24, c: "#60a5fa" },
                                                        { h: 34, c: "#818cf8" }, { h: 20, c: "#a78bfa" },
                                                        { h: 30, c: "#c084fc" }, { h: 16, c: "#e879f9" },
                                                        { h: 26, c: "#f472b6" }, { h: 14, c: "#fb7185" }
                                                    ]
                                                    Rectangle {
                                                        required property var modelData
                                                        width: s(5)
                                                        height: s(modelData.h)
                                                        radius: s(2.5)
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        color: modelData.c
                                                    }
                                                }
                                            }
                                        }

                                        // 5) NOTES ("notes", "end4_notes")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "notes" || tile.wId === "end4_notes"
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: s(40); height: s(42); radius: s(8)
                                                color: Qt.rgba(0.98, 0.75, 0.14, 0.20)
                                                border.width: 1
                                                border.color: Qt.rgba(0.98, 0.75, 0.14, 0.65)
                                                Column {
                                                    anchors.centerIn: parent; spacing: s(4)
                                                    Rectangle { width: s(24); height: s(3); radius: 1.5; color: "#fbbf24" }
                                                    Rectangle { width: s(19); height: s(2.5); radius: 1.2; color: Qt.rgba(1, 1, 1, 0.65) }
                                                    Rectangle { width: s(22); height: s(2.5); radius: 1.2; color: Qt.rgba(1, 1, 1, 0.45) }
                                                }
                                            }
                                        }

                                        // 6) TIMER ("timer", "end4_timers")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "timer" || tile.wId === "end4_timers"
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: s(3)
                                                Text {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    text: "02:00"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: s(13)
                                                    font.bold: true
                                                    color: "#f8fafc"
                                                }
                                                Row {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    spacing: s(6)
                                                    Rectangle {
                                                        width: s(14); height: s(14); radius: s(7)
                                                        color: "#38bdf8"
                                                        Text { anchors.centerIn: parent; text: "󰐊"; font.family: ThemeBackend.iconFont; font.pixelSize: s(8); color: "#0f172a" }
                                                    }
                                                    Rectangle {
                                                        width: s(14); height: s(14); radius: s(7)
                                                        color: Qt.rgba(1, 1, 1, 0.16)
                                                        Text { anchors.centerIn: parent; text: "󰑐"; font.family: ThemeBackend.iconFont; font.pixelSize: s(8); color: "#f8fafc" }
                                                    }
                                                }
                                            }
                                        }

                                        // 7) TEXT ("text", "end4_text")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "text" || tile.wId === "end4_text"
                                            Text {
                                                anchors.centerIn: parent
                                                text: "Aa"
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: s(22)
                                                font.bold: true
                                                color: "#c084fc"
                                            }
                                        }

                                        // 8) IMAGE / PHOTO ("image", "end4_image", "end4_image_card", "end4_sticker")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "image" || tile.wId === "end4_image" || tile.wId === "end4_image_card" || tile.wId === "end4_sticker"
                                            Rectangle {
                                                anchors.fill: parent; anchors.margins: s(4); radius: s(8)
                                                clip: true
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "#0ea5e9" }
                                                    GradientStop { position: 0.65; color: "#6366f1" }
                                                    GradientStop { position: 1.0; color: "#1e1b4b" }
                                                }
                                                // Sun
                                                Rectangle {
                                                    x: s(10); y: s(8)
                                                    width: s(10); height: s(10); radius: s(5)
                                                    color: "#fde047"
                                                }
                                                // Mountain silhouette
                                                Rectangle {
                                                    width: s(42); height: s(42); rotation: 45
                                                    x: s(8); y: s(26)
                                                    color: "#1e293b"
                                                }
                                                Rectangle {
                                                    width: s(34); height: s(34); rotation: 45
                                                    x: s(36); y: s(30)
                                                    color: "#334155"
                                                }
                                                Text {
                                                    anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: s(4)
                                                    text: tile.wId === "end4_sticker" ? "󰞅" : "󰋩"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: s(13)
                                                    color: "#ffffff"
                                                }
                                            }
                                        }

                                        // 8b) CALENDAR / UP NEXT ("calendar", "iris_upnext", "end4_calendar")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "calendar" || tile.wId === "iris_upnext" || tile.wId === "end4_calendar"
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: s(40); height: s(42); radius: s(8)
                                                color: "#1e293b"
                                                border.width: 1
                                                border.color: Qt.rgba(1, 1, 1, 0.14)
                                                clip: true
                                                Rectangle {
                                                    width: parent.width; height: s(12)
                                                    color: "#ef4444"
                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: "DEC"
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: s(7)
                                                        font.bold: true
                                                        color: "#ffffff"
                                                    }
                                                }
                                                Text {
                                                    anchors.centerIn: parent
                                                    anchors.verticalCenterOffset: s(5)
                                                    text: "8"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: s(16)
                                                    font.bold: true
                                                    color: "#f8fafc"
                                                }
                                            }
                                        }

                                        // 9) SYSTEM METRICS ("cpu", "ram", "disk", "temp", "battery")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "cpu" || tile.wId === "ram" || tile.wId === "disk" || tile.wId === "temp" || tile.wId === "battery"
                                            readonly property color metricColor: {
                                                if (tile.wId === "cpu") return "#38bdf8";
                                                if (tile.wId === "ram") return "#34d399";
                                                if (tile.wId === "disk") return "#a78bfa";
                                                if (tile.wId === "temp") return "#fb923c";
                                                return "#2dd4bf";
                                            }
                                            readonly property string metricVal: {
                                                if (tile.wId === "cpu") return "32%";
                                                if (tile.wId === "ram") return "54%";
                                                if (tile.wId === "disk") return "68%";
                                                if (tile.wId === "temp") return "48°";
                                                return "85%";
                                            }
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: s(4)
                                                width: parent.width - s(18)
                                                Row {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    spacing: s(5)
                                                    Text {
                                                        text: tile.modelData.icon || ""
                                                        font.family: ThemeBackend.iconFont
                                                        font.pixelSize: s(15)
                                                        color: parent.parent.parent.metricColor
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                    Text {
                                                        text: parent.parent.parent.metricVal
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: s(11)
                                                        font.bold: true
                                                        color: "#f8fafc"
                                                        anchors.verticalCenter: parent.verticalCenter
                                                    }
                                                }
                                                Rectangle {
                                                    width: parent.width
                                                    height: s(4)
                                                    radius: s(2)
                                                    color: Qt.rgba(1, 1, 1, 0.14)
                                                    Rectangle {
                                                        width: parent.width * (tile.wId === "cpu" ? 0.35 : (tile.wId === "ram" ? 0.55 : 0.72))
                                                        height: parent.height
                                                        radius: s(2)
                                                        color: parent.parent.parent.metricColor
                                                    }
                                                }
                                            }
                                        }

                                        // 9b) SYSTEM ALL ("sysall", "iris_vitals", "end4_resources")
                                        Column {
                                            anchors.centerIn: parent
                                            width: parent.width - s(18)
                                            spacing: s(2)
                                            visible: tile.wId === "sysall" || tile.wId === "iris_vitals" || tile.wId === "end4_resources"

                                            Repeater {
                                                model: [
                                                    { lbl: "CPU", val: "32%", w: 0.35, col: "#38bdf8" },
                                                    { lbl: "RAM", val: "54%", w: 0.55, col: "#34d399" },
                                                    { lbl: "TMP", val: "48°", w: 0.48, col: "#fb923c" },
                                                    { lbl: "DSK", val: "68%", w: 0.68, col: "#a78bfa" },
                                                    { lbl: "BAT", val: "85%", w: 0.85, col: "#2dd4bf" }
                                                ]
                                                delegate: Row {
                                                    required property var modelData
                                                    width: parent.width
                                                    spacing: s(4)
                                                    Text {
                                                        width: s(18)
                                                        text: modelData.lbl
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: s(6)
                                                        font.bold: true
                                                        color: Qt.rgba(1, 1, 1, 0.65)
                                                    }
                                                    Rectangle {
                                                        width: parent.width - s(40)
                                                        height: s(3)
                                                        radius: s(1.5)
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        color: Qt.rgba(1, 1, 1, 0.14)
                                                        Rectangle {
                                                            width: parent.width * modelData.w
                                                            height: parent.height
                                                            radius: s(1.5)
                                                            color: modelData.col
                                                        }
                                                    }
                                                    Text {
                                                        width: s(17)
                                                        horizontalAlignment: Text.AlignRight
                                                        text: modelData.val
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: s(6)
                                                        font.bold: true
                                                        color: "#f8fafc"
                                                    }
                                                }
                                            }
                                        }

                                        // 10) GITHUB ("github")
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId === "github"
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: s(3)
                                                Row {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    spacing: s(4)
                                                    Text { text: "󰊤"; font.family: ThemeBackend.iconFont; font.pixelSize: s(13); color: "#f8fafc" }
                                                    Text { text: "GitHub"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true; color: "#f8fafc"; anchors.verticalCenter: parent.verticalCenter }
                                                }
                                                Grid {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    columns: 7; spacing: s(2)
                                                    Repeater {
                                                        model: [1, 3, 2, 4, 1, 2, 3, 2, 4, 3, 1, 4, 2, 3]
                                                        Rectangle {
                                                            required property int modelData
                                                            width: s(5); height: s(5); radius: s(1.5)
                                                            color: "#34d399"
                                                            opacity: modelData * 0.25
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // 11) FALLBACK (vibrant semantic colors for all remaining widgets)
                                        Item {
                                            anchors.fill: parent
                                            visible: tile.wId !== "time" && tile.wId !== "iris_clock" && tile.wId !== "end4_clock"
                                                && tile.wId !== "weather" && tile.wId !== "iris_weather" && tile.wId !== "end4_weather"
                                                && tile.wId !== "music" && tile.wId !== "end4_media"
                                                && tile.wId !== "visualizer" && tile.wId !== "end4_visualizer"
                                                && tile.wId !== "notes" && tile.wId !== "end4_notes"
                                                && tile.wId !== "timer" && tile.wId !== "end4_timers"
                                                && tile.wId !== "text" && tile.wId !== "end4_text"
                                                && tile.wId !== "image" && tile.wId !== "end4_image" && tile.wId !== "end4_image_card" && tile.wId !== "end4_sticker"
                                                && tile.wId !== "calendar" && tile.wId !== "iris_upnext" && tile.wId !== "end4_calendar"
                                                && tile.wId !== "cpu" && tile.wId !== "ram" && tile.wId !== "disk" && tile.wId !== "temp" && tile.wId !== "battery"
                                                && tile.wId !== "sysall" && tile.wId !== "iris_vitals" && tile.wId !== "end4_resources"
                                                && tile.wId !== "github"

                                            readonly property color accentCol: {
                                                let id = tile.wId;
                                                if (id === "iris_controls" || id === "translator") return "#38bdf8";
                                                if (id === "user" || id === "end4_user_card") return "#f472b6";
                                                if (id === "video") return "#fb7185";
                                                if (id === "snake" || id === "end4_todo") return "#34d399";
                                                if (id === "uptime" || id === "end4_world_clock") return "#fbbf24";
                                                if (id === "end4_image_converter") return "#a78bfa";
                                                return "#60a5fa";
                                            }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: s(34); height: s(34); radius: s(17)
                                                color: Qt.rgba(parent.accentCol.r, parent.accentCol.g, parent.accentCol.b, 0.22)
                                                border.width: 1
                                                border.color: Qt.rgba(parent.accentCol.r, parent.accentCol.g, parent.accentCol.b, 0.5)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: tile.modelData.icon || "󰕰"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: s(18)
                                                    color: parent.parent.accentCol
                                                }
                                            }
                                        }
                                    }

                                    // Top-right + / ✓ Circular Badge
                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: s(5)
                                        width: s(20)
                                        height: s(20)
                                        radius: s(10)
                                        color: tile.isPlaced
                                            ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.9)
                                            : ThemeBackend.blue
                                        border.width: tile.isPlaced ? 1 : 0
                                        border.color: Qt.rgba(1, 1, 1, 0.15)

                                        Text {
                                            anchors.centerIn: parent
                                            text: tile.isPlaced ? "✓" : "+"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(11)
                                            font.bold: true
                                            color: tile.isPlaced ? ThemeBackend.text : ThemeBackend.crust
                                        }
                                    }

                                    MouseArea {
                                        id: cardArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                        preventStealing: isDraggingOut
                                        property real startX: 0
                                        property real startY: 0
                                        property bool isDraggingOut: false
                                        property bool wasDraggingOut: false

                                        onPressed: (mouse) => {
                                            startX = mouse.x;
                                            startY = mouse.y;
                                            isDraggingOut = false;
                                            wasDraggingOut = false;
                                        }
                                        onPositionChanged: (mouse) => {
                                            if (!pressed || (mouse.buttons & Qt.RightButton)) return;
                                            if (!root.redactor || typeof root.redactor.beginPickerDrag !== "function") return;
                                            let pt = cardArea.mapToItem(root.redactor, mouse.x, mouse.y);
                                            if (!isDraggingOut) {
                                                let dy = Math.abs(mouse.y - startY);
                                                let dx = Math.abs(mouse.x - startX);
                                                let draggedUp = (startY - mouse.y) > s(6);
                                                if (draggedUp || (dy > s(8) && dy >= dx * 0.6)) {
                                                    isDraggingOut = true;
                                                    wasDraggingOut = true;
                                                    root.redactor.beginPickerDrag(tile.wId, pt.x, pt.y);
                                                }
                                            } else {
                                                root.redactor.updatePickerDrag(pt.x, pt.y);
                                            }
                                        }
                                        onReleased: (mouse) => {
                                            if (isDraggingOut && root.redactor && typeof root.redactor.endPickerDrag === "function") {
                                                let pt = cardArea.mapToItem(root.redactor, mouse.x, mouse.y);
                                                root.redactor.endPickerDrag(pt.x, pt.y);
                                            }
                                            isDraggingOut = false;
                                        }
                                        onCanceled: {
                                            if (isDraggingOut && root.redactor && typeof root.redactor.cancelPickerDrag === "function") {
                                                root.redactor.cancelPickerDrag();
                                            }
                                            isDraggingOut = false;
                                            wasDraggingOut = false;
                                        }
                                        onClicked: (mouse) => {
                                            if (wasDraggingOut) {
                                                wasDraggingOut = false;
                                                return;
                                            }
                                            if (mouse.button === Qt.RightButton) {
                                                root.removeLatestOfType(tile.wId);
                                            } else {
                                                root.activate(tile.modelData);
                                            }
                                        }
                                    }
                                }

                                // Widget Name Label
                                Text {
                                    id: nameLabel
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: Math.max(cardPlate.width, implicitWidth)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: tile.modelData.name || ""
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                    font.bold: tile.isPlaced
                                    color: (cardArea.containsMouse || tile.isPlaced) ? ThemeBackend.text : ThemeBackend.subtext0
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                            }
                        }
                    }
                }
            }

            // Smooth left/right edge fades on the widget carousel
            Rectangle {
                z: 5
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: s(28)
                visible: !root.isStyleTab && tilesFlick.contentX > 4
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0.0
                        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, ThemeBackend.liquidGlass ? 0.55 : (ThemeBackend.blurBackground ? ThemeBackend.elementOpacity : 0.90))
                    }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Rectangle {
                z: 5
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: s(28)
                visible: !root.isStyleTab && tilesFlick.contentWidth > tilesFlick.width && tilesFlick.contentX < (tilesFlick.contentWidth - tilesFlick.width - 4)
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop {
                        position: 1.0
                        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, ThemeBackend.liquidGlass ? 0.55 : (ThemeBackend.blurBackground ? ThemeBackend.elementOpacity : 0.90))
                    }
                }
            }
        }
    }
}
