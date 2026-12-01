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

    readonly property real searchHeaderHeight: popup.s(64)

    opacity: popup.introContent
    scale: 0.95 + (0.05 * popup.introContent)
    transform: Translate { y: popup.s(20) * (1.0 - popup.introContent) }

    Item {
        id: topBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: popup.s(46)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: popup.s(18)
            anchors.rightMargin: popup.s(18)
            spacing: popup.s(8)

            IconButton {
                size: popup.s(28)
                cornerRadius: popup.s(14)
                buttonIcon: "󰅁"
                iconFontSize: popup.s(15)
                accentColor: Qt.rgba(1, 1, 1, 0.08)
                textColor: ThemeBackend.text
                enabled: popup.currentTab > 0
                opacity: enabled ? 1.0 : 0.35
                onClicked: if (popup.currentTab > 0) popup.currentTab--
            }

            IconButton {
                size: popup.s(28)
                cornerRadius: popup.s(14)
                buttonIcon: "󰅂"
                iconFontSize: popup.s(15)
                accentColor: Qt.rgba(1, 1, 1, 0.08)
                textColor: ThemeBackend.text
                enabled: popup.currentTab < popup.tabsModel.length - 1
                opacity: enabled ? 1.0 : 0.35
                onClicked: if (popup.currentTab < popup.tabsModel.length - 1) popup.currentTab++
            }

            RowLayout {
                Layout.leftMargin: popup.s(6)
                spacing: popup.s(8)

                Rectangle {
                    implicitWidth: catLabel.implicitWidth + popup.s(14)
                    implicitHeight: popup.s(22)
                    radius: height / 2
                    color: Qt.alpha(ThemeBackend.mauve, 0.16)
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.mauve, 0.28)

                    Text {
                        id: catLabel
                        anchors.centerIn: parent
                        text: {
                            let k = popup.currentTabModel ? popup.currentTabModel.key : "";
                            if (k === "bar" || k === "dock" || k === "launcher" || k === "osd" || k === "notifications" || k === "screenshot" || k === "overlay") return "Desktop";
                            if (k === "hyprland" || k === "wellbeing" || k === "idle" || k === "about") return "System";
                            return "Shell";
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(10)
                        font.bold: true
                        color: ThemeBackend.mauve
                    }
                }

                Text {
                    text: popup.currentTabModel ? popup.tabTitle(popup.currentTabModel) : ""
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(15)
                    font.bold: true
                    color: ThemeBackend.text
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
            }

            ClickButton {
                implicitHeight: popup.s(28)
                horizontalPadding: popup.s(11)
                cornerRadius: popup.s(14)
                buttonIcon: "󰕰"
                iconFontSize: popup.s(12)
                buttonText: "Edit Widgets"
                textFontSize: popup.s(11)
                accentColor: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18)
                textColor: ThemeBackend.text
                onClicked: {
                    if (popup && typeof popup.close === "function") popup.close();
                    Quickshell.execDetached(["serpantinum", "redactor"]);
                }
            }

            IconButton {
                visible: !popup.compact
                size: popup.s(30)
                cornerRadius: popup.s(8)
                buttonIcon: "󰍜"
                iconFontSize: popup.s(15)
                accentColor: popup.inspectorOpen ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.2) : Qt.rgba(1, 1, 1, 0.07)
                textColor: popup.inspectorOpen ? ThemeBackend.mauve : ThemeBackend.subtext0
                onClicked: popup.inspectorOpen = !popup.inspectorOpen
            }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: Qt.rgba(1, 1, 1, 0.06)
        }
    }

    Item {
        id: body
        anchors.top: topBar.bottom
        anchors.topMargin: popup.s(6)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: popup.s(8)
        anchors.left: parent.left
        anchors.right: parent.right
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
                asynchronous: false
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
                            "tabIndex": tabContentWrapper.parentTabIndex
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
                    asynchronous: false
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
        color: ThemeBackend.base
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
                baseColor: Qt.alpha(ThemeBackend.surface0, 0.6)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.4)
                cornerRadius: ThemeBackend.borderRadius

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
