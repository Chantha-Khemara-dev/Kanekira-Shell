import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../reusables"
import "../reusables/buttons"

Rectangle {
    id: sidebar
    required property var popup
    property alias tabsView: tabsFlickable
    property alias tabsItems: tabsRepeater

    readonly property int curTab: popup ? popup.currentTab : -1
    readonly property int expTab: popup ? popup.expandedTab : -1
    readonly property int curSub: popup ? popup.currentSubTab : -1
    readonly property real headerH: popup.s(38)
    readonly property real subH: popup.s(32)
    readonly property real gap: popup.s(3)
    readonly property real subIndent: popup.compact ? 0 : popup.s(22)
    readonly property real iconBox: popup.s(26)
    property color activeColor: (popup && popup.currentTabModel)
        ? tabAccent(popup.currentTabModel.key || popup.currentTabModel.id)
        : ThemeBackend.mauve
    Behavior on activeColor { ColorAnimation { duration: 160 } }
    readonly property color idleColor: ThemeBackend.subtext1
    readonly property color hoverFill: Qt.rgba(1, 1, 1, 0.055)

    function itemRadius(h) {
        return Math.min(popup.s(10), h / 2, Math.max(popup.s(8), ThemeBackend.borderRadius));
    }

    function tabAccent(key) {
        let k = (key || "").toLowerCase();
        if (k === "welcome") return ThemeBackend.blue;
        if (k === "general") return ThemeBackend.mauve;
        if (k === "display") return ThemeBackend.sapphire;
        if (k === "theme") return ThemeBackend.pink;
        if (k === "bar") return ThemeBackend.blue;
        if (k === "desktop_components") return ThemeBackend.teal;
        if (k === "system_tools") return ThemeBackend.peach;
        if (k === "system") return ThemeBackend.green;
        if (k === "about") return ThemeBackend.subtext1;
        return ThemeBackend.mauve;
    }

    function sectionLabelFor(key) {
        let k = (key || "").toLowerCase();
        if (k === "theme") return "Appearance";
        if (k === "bar") return "Desktop & Shell";
        if (k === "system_tools") return "Tools & Feed";
        if (k === "general") return "System & Core";
        if (k === "about") return "Information";
        return "";
    }

    x: I18n.rtl ? (parent.width - width) : 0
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: popup.compact ? popup.s(64) : popup.s(236)
    color: sidebarGlass.active ? "transparent" : Qt.rgba(ThemeBackend.mantle.r, ThemeBackend.mantle.g, ThemeBackend.mantle.b, 0.78)

    topLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    topRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0

    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    opacity: popup.introSidebar
    transform: Translate { x: (I18n.rtl ? popup.s(30) : popup.s(-30)) * (1.0 - popup.introSidebar) }

    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: !I18n.rtl ? parent.right : undefined
        anchors.left: I18n.rtl ? parent.left : undefined
        width: 1
        color: Qt.rgba(1, 1, 1, 0.08)
    }

    GlassFill {
        id: sidebarGlass
        anchors.fill: parent
        topLeftRadius: sidebar.topLeftRadius
        topRightRadius: sidebar.topRightRadius
        bottomLeftRadius: sidebar.bottomLeftRadius
        bottomRightRadius: sidebar.bottomRightRadius
        tintColor: ThemeBackend.mantle
        tintAmount: 0.25
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: popup.s(12)
        spacing: popup.s(10)

        // ── Top Window Controls + Version Pill ──
        RowLayout {
            visible: !popup.compact
            Layout.fillWidth: true
            Layout.leftMargin: popup.s(4)
            Layout.rightMargin: popup.s(2)
            Layout.topMargin: popup.s(2)
            spacing: popup.s(7)

            Rectangle {
                width: popup.s(12); height: width; radius: width / 2
                color: "#ff5f57"
                opacity: redMa.containsMouse ? 0.8 : 1.0
                scale: redMa.containsMouse ? 1.12 : 1.0
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                MouseArea {
                    id: redMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (popup && typeof popup.closePopup === "function") popup.closePopup()
                }
            }
            Rectangle {
                width: popup.s(12); height: width; radius: width / 2
                color: "#febc2e"
                opacity: yellowMa.containsMouse ? 0.8 : 1.0
                scale: yellowMa.containsMouse ? 1.12 : 1.0
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                MouseArea {
                    id: yellowMa
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: if (popup && typeof popup.minimize === "function") popup.minimize()
                }
            }
            Rectangle {
                width: popup.s(12); height: width; radius: width / 2
                color: "#28c840"
                opacity: 0.35
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                visible: typeof Updater !== "undefined" && Updater.packageVersion && Updater.packageVersion !== ""
                implicitWidth: verTxt.implicitWidth + popup.s(10)
                implicitHeight: popup.s(18)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)
                Text {
                    id: verTxt
                    anchors.centerIn: parent
                    text: "v" + (typeof Updater !== "undefined" ? Updater.packageVersion : "")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(9)
                    color: ThemeBackend.subtext0
                }
            }
        }

        // ── Title Row with Accent Icon Badge ──
        RowLayout {
            visible: !popup.compact
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            Layout.leftMargin: popup.s(4)
            Layout.preferredHeight: popup.s(30)
            spacing: popup.s(9)

            Rectangle {
                Layout.preferredWidth: popup.s(26)
                Layout.preferredHeight: popup.s(26)
                radius: popup.s(8)
                color: Qt.alpha(ThemeBackend.mauve, 0.18)
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.mauve, 0.35)
                Text {
                    anchors.centerIn: parent
                    text: "󰒓"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(15)
                    color: ThemeBackend.mauve
                }
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: I18n.textAlignment
                text: I18n.t("guide.settings", "Settings")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(16)
                font.bold: true
                color: ThemeBackend.text
            }
        }

        // ── Sleek Recessed Search Pill with Keycap Hint ──
        Rectangle {
            visible: !popup.compact
            Layout.fillWidth: true
            Layout.preferredHeight: popup.s(36)
            radius: popup.s(11)
            color: popup.searchActive
                ? Qt.alpha(ThemeBackend.mauve, 0.12)
                : (searchPillHover.containsMouse ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(1, 1, 1, 0.045))
            border.width: 1
            border.color: popup.searchActive
                ? Qt.alpha(ThemeBackend.mauve, 0.65)
                : (searchPillHover.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08))
            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: popup.s(11)
                anchors.rightMargin: popup.s(8)
                spacing: popup.s(8)
                Text {
                    text: "󰍉"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(14)
                    color: popup.searchActive ? ThemeBackend.mauve : ThemeBackend.subtext0
                }
                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.search.placeholder", "Search settings...")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(12)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                }
                Rectangle {
                    implicitWidth: popup.s(20)
                    implicitHeight: popup.s(19)
                    radius: popup.s(5)
                    color: Qt.rgba(1, 1, 1, 0.07)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.10)
                    Text {
                        anchors.centerIn: parent
                        text: "/"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(10)
                        font.bold: true
                        color: ThemeBackend.subtext0
                    }
                }
            }

            MouseArea {
                id: searchPillHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: popup.searchActive ? popup.closeSearch() : popup.openSearch()
            }
        }

        IconButton {
            visible: popup.compact
            size: popup.s(34)
            Layout.preferredWidth: popup.s(34)
            Layout.preferredHeight: popup.s(34)
            Layout.alignment: Qt.AlignHCenter
            cornerRadius: popup.s(10)
            buttonIcon: "󰍉"
            iconFontSize: popup.s(15)
            glassShadow: 0
            accentColor: popup.searchActive ? Qt.alpha(ThemeBackend.mauve, 0.18) : Qt.alpha(ThemeBackend.surface0, 0.7)
            textColor: popup.searchActive ? ThemeBackend.mauve : ThemeBackend.text
            onClicked: popup.searchActive ? popup.closeSearch() : popup.openSearch()
        }

        // ── Navigation List ──
        Flickable {
            id: tabsFlickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: tabsCol.implicitHeight + popup.s(10)
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {
                id: activeHighlight
                z: -1
                radius: sidebar.itemRadius(height)
                color: activeGlass.active ? "transparent" : Qt.alpha(sidebar.activeColor, 0.16)
                border.width: 1
                border.color: Qt.alpha(sidebar.activeColor, 0.30)
                visible: activeDelegate !== null
                property bool ready: false
                Timer { interval: 500; running: true; onTriggered: activeHighlight.ready = true }

                GlassFill {
                    id: activeGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: sidebar.activeColor
                    tintAmount: 0.24
                    press: 0.3 + 0.7 * activeHighlight.lift
                }

                // Glowing active side accent pill
                Rectangle {
                    visible: !popup.compact
                    width: popup.s(3)
                    height: Math.max(popup.s(14), parent.height - popup.s(14))
                    radius: width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: !I18n.rtl ? parent.left : undefined
                    anchors.right: I18n.rtl ? parent.right : undefined
                    anchors.leftMargin: popup.s(3)
                    anchors.rightMargin: popup.s(3)
                    color: sidebar.activeColor
                }

                readonly property bool isMoving: Math.abs(y - targetY) > 0.5 || Math.abs(subMix - (isSub ? 1 : 0)) > 0.01
                property real lift: (activeGlass.active && isMoving) ? 1.0 : 0.0
                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                scale: 1.0 + 0.03 * lift
                opacity: popup.getTabOpacity(sidebar.curTab)
                transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(sidebar.curTab)) }

                readonly property Item activeDelegate: { void tabsRepeater.count; return (sidebar.curTab >= 0) ? tabsRepeater.itemAt(sidebar.curTab) : null; }
                readonly property bool isSub: sidebar.curTab === sidebar.expTab && sidebar.expTab !== -1
                readonly property real baseY: activeDelegate ? activeDelegate.y + activeDelegate.sepH : 0
                readonly property real subIndent: sidebar.subIndent
                property real subMix: isSub ? 1.0 : 0.0
                Behavior on subMix { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                readonly property real targetX: subIndent * subMix
                readonly property real targetY: isSub ? baseY + sidebar.headerH + popup.s(4) + sidebar.curSub * (sidebar.subH + sidebar.gap) : baseY
                readonly property real targetW: tabsCol.width - subIndent * subMix
                readonly property real targetH: isSub ? sidebar.subH : sidebar.headerH

                x: targetX
                y: targetY
                width: targetW
                height: targetH

                Behavior on y { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                Behavior on height { enabled: activeHighlight.ready; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
            }

            ColumnLayout {
                id: tabsCol
                width: tabsFlickable.width
                spacing: sidebar.gap

                Repeater {
                    id: tabsRepeater
                    model: popup.tabsModel
                    delegate: ColumnLayout {
                        id: tabDelegate
                        required property var modelData
                        required property int index

                        readonly property int tabIndex: index
                        readonly property color tabColor: sidebar.tabAccent(modelData.key || modelData.id)
                        readonly property string secLabel: sidebar.sectionLabelFor(modelData.key || modelData.id)
                        opacity: popup.getTabOpacity(tabIndex)
                        transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(tabIndex)) }
                        readonly property bool hasSubtabs: Boolean(modelData.subtabs && modelData.subtabs.length > 0)
                        readonly property bool isExpanded: hasSubtabs && sidebar.expTab === tabIndex
                        readonly property real fullSubtabsHeight: hasSubtabs ? (modelData.subtabs.length * sidebar.subH + (modelData.subtabs.length - 1) * sidebar.gap + popup.s(8)) : 0
                        readonly property real sepH: modelData.separatorBefore ? (popup.compact ? (popup.s(14) + 1) : popup.s(26)) : 0
                        property real expandProgress: isExpanded ? 1.0 : 0.0
                        Behavior on expandProgress { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                        Layout.fillWidth: true
                        spacing: 0

                        // Category divider (labeled in expanded mode, crisp line in compact mode)
                        Item {
                            visible: !!tabDelegate.modelData.separatorBefore
                            Layout.fillWidth: true
                            Layout.preferredHeight: tabDelegate.sepH

                            Rectangle {
                                visible: popup.compact
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: popup.s(10)
                                anchors.rightMargin: popup.s(10)
                                height: 1
                                color: Qt.alpha(ThemeBackend.surface2, 0.45)
                            }

                            RowLayout {
                                visible: !popup.compact
                                anchors.fill: parent
                                anchors.leftMargin: popup.s(10)
                                anchors.rightMargin: popup.s(10)
                                anchors.topMargin: popup.s(8)
                                spacing: popup.s(8)

                                Text {
                                    visible: tabDelegate.secLabel !== ""
                                    Layout.maximumWidth: parent.width - popup.s(24)
                                    text: tabDelegate.secLabel.toUpperCase()
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: popup.s(9.5)
                                    font.bold: true
                                    font.letterSpacing: 1.1
                                    elide: Text.ElideRight
                                    color: ThemeBackend.subtext0
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: 1
                                    color: Qt.alpha(ThemeBackend.surface2, 0.45)
                                }
                            }
                        }

                        Rectangle {
                            id: header
                            Layout.fillWidth: true
                            Layout.preferredHeight: sidebar.headerH
                            radius: sidebar.itemRadius(height)
                            property bool active: false
                            Component.onCompleted: active = Qt.binding(() => tabDelegate.hasSubtabs ? (sidebar.curTab === tabDelegate.tabIndex && !tabDelegate.isExpanded) : (sidebar.curTab === tabDelegate.tabIndex))
                            readonly property bool branchActive: sidebar.curTab === tabDelegate.tabIndex
                            readonly property color fg: (active || branchActive) ? ThemeBackend.text : (headerMa.containsMouse ? ThemeBackend.text : sidebar.idleColor)
                            color: (!active && headerMa.containsMouse && !headerHoverGlass.active) ? sidebar.hoverFill : "transparent"
                            Behavior on color { ColorAnimation { duration: 100 } }

                            GlassFill {
                                id: headerHoverGlass
                                anchors.fill: parent
                                radius: parent.radius
                                allowed: headerMa.containsMouse && !header.active
                                tintColor: ThemeBackend.surface1
                                tintAmount: 0.22
                                press: headerMa.pressed ? 0.8 : 0.2
                            }

                            RowLayout {
                                layoutDirection: I18n.layoutDirection
                                anchors.fill: parent
                                anchors.leftMargin: popup.compact ? (header.width - sidebar.iconBox) / 2 : popup.s(10)
                                anchors.rightMargin: popup.compact ? (header.width - sidebar.iconBox) / 2 : popup.s(10)
                                spacing: popup.s(10)

                                // Color-coded rounded icon chip
                                Rectangle {
                                    Layout.preferredWidth: sidebar.iconBox
                                    Layout.preferredHeight: sidebar.iconBox
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: popup.s(7)
                                    color: (header.active || header.branchActive)
                                        ? Qt.alpha(tabDelegate.tabColor, 0.26)
                                        : (headerMa.containsMouse ? Qt.alpha(tabDelegate.tabColor, 0.18) : Qt.alpha(tabDelegate.tabColor, 0.11))
                                    border.width: (header.active || header.branchActive) ? 1 : 0
                                    border.color: Qt.alpha(tabDelegate.tabColor, 0.42)
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    Text {
                                        anchors.centerIn: parent
                                        width: popup.s(16)
                                        height: popup.s(16)
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: tabDelegate.modelData.icon || "󰒓"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: popup.s(14)
                                        fontSizeMode: Text.Fit
                                        minimumPixelSize: popup.s(10)
                                        color: (header.active || header.branchActive || headerMa.containsMouse) ? tabDelegate.tabColor : Qt.alpha(tabDelegate.tabColor, 0.85)
                                        Behavior on color { ColorAnimation { duration: 120 } }
                                    }
                                }

                                Text {
                                    visible: !popup.compact
                                    text: I18n.t("guide.tabs." + (tabDelegate.modelData.key || tabDelegate.modelData.id).toLowerCase(), tabDelegate.modelData.name || tabDelegate.modelData.id)
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: (header.active || header.branchActive) ? Font.DemiBold : Font.Medium
                                    font.pixelSize: popup.s(12.5)
                                    color: header.fg
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    horizontalAlignment: I18n.textAlignment
                                    elide: Text.ElideRight
                                    Behavior on color { ColorAnimation { duration: 100 } }
                                }

                                Text {
                                    visible: tabDelegate.hasSubtabs && !popup.compact
                                    text: "󰅀"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(14)
                                    color: header.branchActive ? sidebar.activeColor : ThemeBackend.subtext0
                                    Layout.alignment: Qt.AlignVCenter
                                    rotation: tabDelegate.expandProgress * 180
                                }
                            }

                            MouseArea {
                                id: headerMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.closeSearch();
                                    popup.forceActiveFocus();
                                    if (tabDelegate.hasSubtabs) {
                                        if (popup.expandedTab === tabDelegate.tabIndex) {
                                            popup.expandedTab = -1;
                                        } else {
                                            popup.expandedTab = tabDelegate.tabIndex;
                                            if (popup.currentTab !== tabDelegate.tabIndex) {
                                                popup.currentTab = tabDelegate.tabIndex;
                                                popup.currentSubTab = 0;
                                            }
                                        }
                                    } else {
                                        popup.expandedTab = -1;
                                        popup.currentTab = tabDelegate.tabIndex;
                                        popup.currentSubTab = 0;
                                    }
                                }
                            }
                        }

                        Item {
                            visible: tabDelegate.hasSubtabs && tabDelegate.expandProgress > 0.001
                            Layout.fillWidth: true
                            Layout.preferredHeight: tabDelegate.fullSubtabsHeight * tabDelegate.expandProgress
                            opacity: Math.max(0.0, (tabDelegate.expandProgress - 0.15) / 0.85)
                            clip: true

                            // Subtle vertical tree guide line for expanded subtabs
                            Rectangle {
                                visible: !popup.compact
                                x: I18n.rtl ? (parent.width - popup.s(16)) : popup.s(15)
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.topMargin: popup.s(6)
                                anchors.bottomMargin: popup.s(6)
                                width: popup.s(2)
                                radius: width / 2
                                color: Qt.alpha(tabDelegate.tabColor, 0.28)
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.topMargin: popup.s(2)
                                anchors.bottomMargin: popup.s(2)
                                radius: ThemeBackend.borderRadius
                                color: Qt.alpha(ThemeBackend.surface1, 0.45)
                                visible: popup.compact
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.topMargin: popup.s(4)
                                anchors.bottomMargin: popup.s(4)
                                anchors.leftMargin: I18n.rtl ? 0 : sidebar.subIndent
                                anchors.rightMargin: I18n.rtl ? sidebar.subIndent : 0
                                spacing: sidebar.gap

                                Repeater {
                                    model: tabDelegate.hasSubtabs ? tabDelegate.modelData.subtabs : []
                                    delegate: Rectangle {
                                        id: sub
                                        required property var modelData
                                        required property int index

                                        Layout.fillWidth: true
                                        Layout.preferredHeight: sidebar.subH
                                        radius: sidebar.itemRadius(height)

                                        readonly property int subIndex: index
                                        readonly property int parentIndex: tabDelegate.tabIndex
                                        property bool isCurrent: false
                                        Component.onCompleted: isCurrent = Qt.binding(() => sidebar.curTab === parentIndex && sidebar.expTab === parentIndex && sidebar.curSub === subIndex)
                                        readonly property color fg: isCurrent ? sidebar.activeColor : (subMa.containsMouse ? ThemeBackend.text : sidebar.idleColor)
                                        color: (!isCurrent && subMa.containsMouse && !subHoverGlass.active) ? sidebar.hoverFill : "transparent"
                                        Behavior on color { ColorAnimation { duration: 100 } }

                                        GlassFill {
                                            id: subHoverGlass
                                            anchors.fill: parent
                                            radius: parent.radius
                                            allowed: subMa.containsMouse && !sub.isCurrent
                                            tintColor: ThemeBackend.surface1
                                            tintAmount: 0.22
                                            press: subMa.pressed ? 0.8 : 0.2
                                        }

                                        RowLayout {
                                            layoutDirection: I18n.layoutDirection
                                            anchors.fill: parent
                                            anchors.leftMargin: popup.compact ? (sub.width - sidebar.iconBox) / 2 : popup.s(11)
                                            anchors.rightMargin: popup.compact ? (sub.width - sidebar.iconBox) / 2 : popup.s(10)
                                            spacing: popup.s(9)

                                            Rectangle {
                                                Layout.preferredWidth: popup.s(20)
                                                Layout.preferredHeight: popup.s(20)
                                                Layout.alignment: Qt.AlignVCenter | (popup.compact ? Qt.AlignHCenter : Qt.AlignLeft)
                                                radius: popup.s(6)
                                                color: sub.isCurrent
                                                    ? Qt.alpha(tabDelegate.tabColor, 0.22)
                                                    : (subMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.03))
                                                Behavior on color { ColorAnimation { duration: 120 } }

                                                Text {
                                                    anchors.centerIn: parent
                                                    width: popup.s(14)
                                                    height: popup.s(14)
                                                    horizontalAlignment: Text.AlignHCenter
                                                    verticalAlignment: Text.AlignVCenter
                                                    text: sub.modelData.icon || "󰒓"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: popup.s(12)
                                                    fontSizeMode: Text.Fit
                                                    minimumPixelSize: popup.s(9)
                                                    color: sub.isCurrent ? tabDelegate.tabColor : sub.fg
                                                    Behavior on color { ColorAnimation { duration: 100 } }
                                                }
                                            }

                                            Text {
                                                visible: !popup.compact
                                                text: I18n.t("guide.tabs." + (sub.modelData.key || sub.modelData.id).toLowerCase(), sub.modelData.name || sub.modelData.id)
                                                font.family: ThemeBackend.fontFamily
                                                font.weight: sub.isCurrent ? Font.DemiBold : Font.Medium
                                                font.pixelSize: popup.s(12)
                                                color: sub.fg
                                                Layout.fillWidth: true
                                                Layout.alignment: Qt.AlignVCenter
                                                horizontalAlignment: I18n.textAlignment
                                                elide: Text.ElideRight
                                                Behavior on color { ColorAnimation { duration: 100 } }
                                            }
                                        }

                                        MouseArea {
                                            id: subMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                popup.closeSearch();
                                                popup.forceActiveFocus();
                                                popup.currentTab = tabDelegate.tabIndex;
                                                popup.expandedTab = tabDelegate.tabIndex;
                                                popup.currentSubTab = sub.index;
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

        // ── Sleek Emerald Glass Update Banner ──
        Rectangle {
            visible: Updater.updateAvailable
            Layout.fillWidth: true
            Layout.preferredHeight: popup.compact ? popup.s(38) : popup.s(44)
            radius: popup.s(11)
            color: updateMa.containsMouse ? Qt.alpha(ThemeBackend.green, 0.22) : Qt.alpha(ThemeBackend.green, 0.13)
            border.width: 1
            border.color: updateMa.containsMouse ? Qt.alpha(ThemeBackend.green, 0.55) : Qt.alpha(ThemeBackend.green, 0.32)
            Behavior on color { ColorAnimation { duration: 130 } }
            Behavior on border.color { ColorAnimation { duration: 130 } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: popup.compact ? 0 : popup.s(9)
                anchors.rightMargin: popup.compact ? 0 : popup.s(10)
                spacing: popup.s(9)

                Rectangle {
                    Layout.alignment: Qt.AlignVCenter | (popup.compact ? Qt.AlignHCenter : Qt.AlignLeft)
                    Layout.preferredWidth: popup.s(26)
                    Layout.preferredHeight: popup.s(26)
                    radius: popup.s(8)
                    color: Qt.alpha(ThemeBackend.green, 0.22)

                    Text {
                        anchors.centerIn: parent
                        text: "󰚰"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: popup.s(15)
                        color: ThemeBackend.green
                    }
                }

                ColumnLayout {
                    visible: !popup.compact
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: I18n.t("guide.update_available", "Update available")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(12)
                        font.bold: true
                        color: ThemeBackend.green
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "Click to view changelog"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(9.5)
                        color: Qt.alpha(ThemeBackend.text, 0.7)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Text {
                    visible: !popup.compact
                    text: "󰅂"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: popup.s(14)
                    color: Qt.alpha(ThemeBackend.green, 0.85)
                }
            }

            MouseArea {
                id: updateMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: popup.gotoTab("about")
            }
        }
    }
}
