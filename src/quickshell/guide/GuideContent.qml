import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"
import "../reusables/buttons"

Item {
    id: contentArea
    required property var popup
    property alias searchInput: searchField
    property alias searchResults: resultsList

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { contentArea.brutalCfgRev++; }
        function onSettingsLoaded() { contentArea.brutalCfgRev++; }
        function onRawSettingsChanged() { contentArea.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void contentArea.brutalCfgRev;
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
    readonly property int brutalBorder: Math.max(2, Math.round(popup.s(2)))

    readonly property real searchHeaderHeight: popup.s(64)

    // macOS mode: the content pane gets the same subtle material lift as the
    // rest of the window (Apple-style two-pane look) so the area under the
    // last card no longer reads as a black void with wallpaper bleeding
    // through. Solid/liquid modes keep the panel's own crust background.
    Rectangle {
        anchors.fill: parent
        z: -1
        visible: ThemeBackend.macosBlur && !contentArea.isBrutal
        radius: ThemeBackend.clampedBorderRadius
        topLeftRadius: 0
        bottomLeftRadius: 0
        color: ThemeBackend.isLight ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.035)
    }

    opacity: popup.introContent
    scale: 0.95 + (0.05 * popup.introContent)
    transform: Translate { y: popup.s(20) * (1.0 - popup.introContent) }

    Item {
        id: topBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: popup.s(64)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: popup.s(22)
            anchors.rightMargin: popup.s(14)
            anchors.topMargin: popup.s(10)
            spacing: popup.s(12)

            Rectangle {
                id: tabBadgeCircle
                Layout.preferredWidth: popup.s(38)
                Layout.preferredHeight: popup.s(38)
                Layout.alignment: Qt.AlignVCenter
                radius: popup.s(19)

                // Shared with the sidebar (GuidePopup.tabAccent) so the
                // header badge changes color with every tab, like the
                // sidebar icon — previously this copy only knew a few
                // keys (no "bar", "sidebar", "notifications", ...) and
                // fell back to ThemeBackend.mauve for the rest.
                readonly property color rawAccent: (popup && typeof popup.tabAccent === "function")
                    ? popup.tabAccent(popup.currentTabModel ? (popup.currentTabModel.key || popup.currentTabModel.id || "") : "")
                    : ThemeBackend.mauve

                color: contentArea.isBrutal ? Qt.alpha(rawAccent, 0.28) : rawAccent

                Text {
                    anchors.centerIn: parent
                    text: popup.currentTabModel ? (popup.currentTabModel.icon || "󰒓") : "󰒓"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(18)
                    color: contentArea.isBrutal
                        ? Qt.darker(tabBadgeCircle.rawAccent, 1.55)
                        : ThemeBackend.onColor(tabBadgeCircle.color)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: popup.s(2)

                Text {
                    text: popup.currentTabModel ? popup.tabTitle(popup.currentTabModel) : "Settings"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(22)
                    font.weight: contentArea.isBrutal ? Font.Black : Font.Bold
                    color: contentArea.isBrutal ? contentArea.brutalInk : ThemeBackend.text
                }

                Text {
                    text: {
                        const k = popup.currentTabModel ? String(popup.currentTabModel.key || "").toLowerCase() : "";
                        if (k === "home") return "Overview, quick toggles and status for Serpantinum";
                        if (k === "hub") return "Widgets, themes and components for Serpantinum";
                        if (k === "theme") return "Material You wallpaper colors, palettes and app theming";
                        if (k === "ricelin") return "Modular island bar geometry, floating and spacing";
                        if (k === "shortcuts") return "Live keyboard shortcuts parsed from your Niri keybind config";
                        if (k === "desktop_components") return "Dock, launcher, sidebars, overlay and Orbit";
                        return "Configure Serpantinum shell behavior and appearance";
                    }
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(11.5)
                    font.weight: contentArea.isBrutal ? Font.Bold : Font.Normal
                    color: contentArea.isBrutal ? contentArea.brutalInkSub : ThemeBackend.subtext0
                }
            }

            IconButton {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                size: popup.s(30)
                cornerRadius: contentArea.isBrutal ? popup.s(8) : popup.s(10)
                buttonIcon: "󰅖"
                iconFontSize: popup.s(15)
                accentColor: contentArea.isBrutal ? Qt.alpha(contentArea.brutalCoral, 0.24) : ThemeBackend.subtleFill(0.06)
                textColor: contentArea.isBrutal ? contentArea.brutalInk : ThemeBackend.subtext0
                onClicked: if (popup && typeof popup.closePopup === "function") popup.closePopup()
            }
        }
    }

    Item {
        id: body
        anchors.top: topBar.bottom
        anchors.topMargin: popup.s(6)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: popup.s(12)
        anchors.left: parent.left
        anchors.leftMargin: popup.s(14)
        anchors.right: parent.right
        anchors.rightMargin: popup.s(14)

        Repeater {
            id: contentRepeater
            model: popup.tabsModel
            delegate: Item {
                id: tabContentWrapper
                x: 0
                y: 0

                property int parentTabIndex: index
                property int tabIndex: parentTabIndex
                property var tabData: modelData
                property bool hasSubtabs: Boolean(tabData.subtabs && tabData.subtabs.length > 0)
                property alias singleLoader: singleTabLoader
                property alias subLoadersRepeater: subRepeat

                property bool isCurrent: popup.currentTab === parentTabIndex
                visible: isCurrent || opacity > 0.001
                opacity: isCurrent ? 1.0 : 0.0

                Behavior on opacity {
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }

                Binding {
                    target: tabContentWrapper
                    property: "width"
                    value: body.width
                    when: tabContentWrapper.visible
                }

                Binding {
                    target: tabContentWrapper
                    property: "height"
                    value: body.height
                    when: tabContentWrapper.visible
                }

                Loader {
                    id: singleTabLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: !tabContentWrapper.hasSubtabs
                    visible: !tabContentWrapper.hasSubtabs && tabContentWrapper.visible
                    opacity: status === Loader.Ready ? 1.0 : 0.0
                    property int tabIndex: tabContentWrapper.parentTabIndex
                    property int subTabIndex: -1
                    readonly property int order: popup.tabLoadOrder(tabContentWrapper.parentTabIndex, -1)

                    Behavior on opacity {
                        NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                    }

                    function ensureLoaded() {
                        if (status === Loader.Null && tabData.file) {
                            setSource(tabData.file, {
                                "rootObj": popup,
                                "tabIndex": tabContentWrapper.parentTabIndex,
                                "subTabIndex": -1
                            });
                        }
                    }

                    function release() {
                        if (status === Loader.Null) return;
                        popup.setSlotLoaded(order, false);
                        source = "";
                    }

                    onStatusChanged: {
                        if (status === Loader.Ready) popup.setSlotLoaded(order, true);
                        if (status === Loader.Error) {
                            console.warn("Guide tab failed to load:", source);
                        }
                    }

                    Connections {
                        target: popup
                        enabled: !tabContentWrapper.hasSubtabs
                        function onRequestLoad(order) {
                            if (order === singleTabLoader.order) singleTabLoader.ensureLoaded();
                        }
                        function onReleaseTab(order) {
                            if (order === singleTabLoader.order && order !== popup.currentSlot) singleTabLoader.release();
                        }
                    }
                }

                Repeater {
                    id: subRepeat
                    model: tabContentWrapper.hasSubtabs ? tabData.subtabs : []

                    delegate: Loader {
                        id: subTabLoader
                        anchors.fill: parent
                        asynchronous: true
                        property int subIndex: index
                        property int tabIndex: tabContentWrapper.parentTabIndex
                        property int subTabIndex: subIndex
                        property var subData: modelData
                        readonly property int order: popup.tabLoadOrder(tabContentWrapper.parentTabIndex, subIndex)

                        property bool isSubCurrent: popup.currentTab === tabContentWrapper.parentTabIndex && popup.currentSubTab === subIndex
                        visible: isSubCurrent || opacity > 0.001
                        opacity: isSubCurrent && status === Loader.Ready ? 1.0 : 0.0

                        Behavior on opacity {
                            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                        }

                        function ensureLoaded() {
                            if (status === Loader.Null && subData.file) {
                                setSource(subData.file, {
                                    "rootObj": popup,
                                    "tabIndex": tabContentWrapper.parentTabIndex
                                });
                                if (item && item.subTabIndex !== undefined) {
                                    item.subTabIndex = subIndex;
                                }
                            }
                        }

                        function release() {
                            if (status === Loader.Null) return;
                            popup.setSlotLoaded(order, false);
                            source = "";
                        }

                        onStatusChanged: {
                            if (status === Loader.Ready) popup.setSlotLoaded(order, true);
                            if (status === Loader.Error) {
                                console.warn("Guide tab failed to load:", source);
                            }
                        }

                        onLoaded: {
                            if (item && item.subTabIndex !== undefined) {
                                item.subTabIndex = subIndex;
                            }
                        }

                        Connections {
                            target: popup
                            function onRequestLoad(order) {
                                if (order === subTabLoader.order) subTabLoader.ensureLoaded();
                            }
                            function onReleaseTab(order) {
                                if (order === subTabLoader.order && order !== popup.currentSlot) subTabLoader.release();
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: searchOverlay
        anchors.fill: parent
        color: contentArea.isBrutal ? contentArea.brutalCream : ThemeBackend.base
        border.width: contentArea.isBrutal ? contentArea.brutalBorder : 0
        border.color: contentArea.isBrutal ? contentArea.brutalInk : "transparent"
        topRightRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        bottomRightRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        topLeftRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        bottomLeftRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        property real reveal: popup.searchActive ? 1.0 : 0.0
        Behavior on reveal { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        visible: popup.searchActive || reveal > 0.001
        opacity: reveal
        z: 10

        Item {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: contentArea.searchHeaderHeight
            transform: Translate { y: popup.s(-10) * (1.0 - searchOverlay.reveal) }

            Input {
                id: searchField
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: popup.s(12)
                anchors.rightMargin: popup.s(12)
                implicitHeight: popup.s(40)
                height: popup.s(40)
                placeholderText: I18n.t("guide.search.placeholder", "Search settings...")
                showClearButton: true
                fontPixelSize: popup.s(12)
                baseColor: contentArea.isBrutal ? contentArea.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.6)
                accentColor: contentArea.isBrutal ? contentArea.brutalPurple : ThemeBackend.mauve
                textColor: contentArea.isBrutal ? contentArea.brutalInk : ThemeBackend.text
                subTextColor: contentArea.isBrutal ? contentArea.brutalInkSub : ThemeBackend.subtext0
                borderColor: contentArea.isBrutal ? contentArea.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.4)
                cornerRadius: contentArea.isBrutal ? popup.s(8) : ThemeBackend.borderRadius

                onTextEdited: (txt) => {
                    popup.searchQuery = txt;
                    popup.searchSelectedIndex = 0;
                }
                onCleared: {
                    popup.searchQuery = "";
                    popup.searchSelectedIndex = 0;
                }

                Keys.onEscapePressed: (event) => {
                    if (popup.searchQuery !== "") {
                        searchField.text = "";
                        popup.searchQuery = "";
                    } else {
                        popup.closeSearch();
                    }
                    event.accepted = true;
                }
                Keys.onDownPressed: (event) => { popup.navigateSearch(1); event.accepted = true; }
                Keys.onUpPressed: (event) => { popup.navigateSearch(-1); event.accepted = true; }
                Keys.onReturnPressed: (event) => { popup.activateSelectedSearch(); event.accepted = true; }
                Keys.onEnterPressed: (event) => { popup.activateSelectedSearch(); event.accepted = true; }
            }
        }

        GuideSearchResults {
            id: resultsList
            popup: contentArea.popup
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: popup.s(12)
            anchors.rightMargin: popup.s(12)
            anchors.bottomMargin: popup.s(8)
            transform: Translate { y: popup.s(12) * (1.0 - searchOverlay.reveal) }
        }
    }
}