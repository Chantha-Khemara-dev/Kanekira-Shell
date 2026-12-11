import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"

GuideTab {
    id: appsTabRoot
    subTabIndex: 2

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { appsTabRoot.cfgRev++; }
        function onSettingsLoaded() { appsTabRoot.cfgRev++; }
        function onRawSettingsChanged() { appsTabRoot.cfgRev++; }
    }

    readonly property bool brutalUi: {
        void appsTabRoot.cfgRev;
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
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj.s(2)))

    readonly property var themedApps: AppTheming.apps.filter(a => a.installed && a.enabled).sort((a, b) => a.name.localeCompare(b.name))

    function subtitleFor(app) {
        if (app.hint !== "") return I18n.t("guide.theme.apps.hint." + app.hint);
        return app.outputs.length > 0 ? app.outputs[0] : "";
    }

    onVisibleChanged: {
        if (visible) {
            AppTheming.refresh();
        } else {
            issuePopup.close();
            pickerPopup.close();
        }
    }

    AppIssuePopup {
        id: issuePopup
        rootObj: appsTabRoot.rootObj
    }

    AppPickerPopup {
        id: pickerPopup
        rootObj: appsTabRoot.rootObj
    }

    Component.onCompleted: AppTheming.refresh()

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(4)
        contentHeight: appsCol.implicitHeight
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: appsCol
            width: parent.width
            spacing: rootObj.s(6)

            Rectangle {
                id: appsCard
                Layout.fillWidth: true
                clip: !appsTabRoot.brutalUi
                radius: appsTabRoot.brutalUi ? rootObj.s(10) : ThemeBackend.borderRadius
                color: appsTabRoot.brutalUi
                    ? appsTabRoot.brutalCream
                    : (appsCardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4))
                border.width: appsTabRoot.brutalUi ? appsTabRoot.brutalBorder : 0
                border.color: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : "transparent"
                implicitHeight: cardLayout.implicitHeight + rootObj.s(12)

                GlassFill {
                    id: appsCardGlass
                    visible: !appsTabRoot.brutalUi
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
                    tintAmount: 0.25
                }

                ColumnLayout {
                    id: cardLayout
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    spacing: 0

                    SettingsRow {
                        rootObj: appsTabRoot.rootObj
                        settingId: "app_theming"
                        searchKeywords: "app theming apps gtk qt kitty cava terminal editor colors palette matugen templates custom"
                        icon: "󰏗"
                        onLightBackground: appsTabRoot.brutalUi
                        title: I18n.t("guide.theme.apps.list.title")
                        description: I18n.t("guide.theme.apps.list.desc")
                        baseColor: "transparent"
                        hoverColor: "transparent"
                        borderWidth: 0
                        color: highlightFlash > 0.001
                            ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, highlightFlash * 0.18)
                            : "transparent"

                        titleBadge: Component {
                            Text {
                                text: "(" + appsTabRoot.themedApps.length + ")"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: rootObj.s(11)
                                font.weight: appsTabRoot.brutalUi ? Font.Black : Font.Normal
                                color: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.subtext0
                            }
                        }

                        IconButton {
                            size: rootObj.s(32)
                            Layout.preferredWidth: rootObj.s(32)
                            Layout.preferredHeight: rootObj.s(32)
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            cornerRadius: appsTabRoot.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                            buttonIcon: "󰉋"
                            iconFontSize: rootObj.s(16)
                            accentColor: appsTabRoot.brutalUi ? appsTabRoot.brutalYellow : ThemeBackend.surface0
                            textColor: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.text
                            onClicked: AppTheming.openFolder("")
                        }

                        ClickButton {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            maxWidth: rootObj.s(160)
                            implicitHeight: rootObj.s(32)
                            cornerRadius: appsTabRoot.brutalUi ? rootObj.s(7) : ThemeBackend.borderRadius
                            buttonText: I18n.t("guide.theme.apps.add.title")
                            buttonIcon: "󰐕"
                            iconFontSize: rootObj.s(14)
                            textFontSize: rootObj.s(12)
                            accentColor: appsTabRoot.brutalUi ? appsTabRoot.brutalPurple : ThemeBackend.mauve
                            textColor: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.crust
                            onClicked: pickerPopup.openPicker()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: appsTabRoot.brutalUi ? appsTabRoot.brutalBorder : 1
                        color: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : Qt.alpha(ThemeBackend.surface1, 0.3)
                    }

                    Grid {
                        id: appsGrid
                        Layout.fillWidth: true
                        Layout.leftMargin: rootObj.s(12)
                        Layout.rightMargin: rootObj.s(12)
                        Layout.topMargin: rootObj.s(12)
                        Layout.bottomMargin: rootObj.s(4)
                        columns: 2
                        rowSpacing: rootObj.s(8)
                        columnSpacing: rootObj.s(8)
                        visible: appsTabRoot.themedApps.length > 0

                        readonly property real colWidth: Math.max(0, ((cardLayout.width - rootObj.s(24)) - columnSpacing) / 2)

                        Repeater {
                            model: appsTabRoot.themedApps

                            delegate: Rectangle {
                                id: appTile
                                required property var modelData
                                required property int index
                                readonly property bool problem: modelData.error !== "" || modelData.issues.length > 0

                                width: appsGrid.colWidth
                                height: rootObj.s(48)
                                radius: appsTabRoot.brutalUi ? rootObj.s(8) : ThemeBackend.borderRadius
                                color: appsTabRoot.brutalUi
                                    ? (tileHover.containsMouse ? "#ffffff" : appsTabRoot.brutalCreamAlt)
                                    : (appTileGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface1, 0.3))
                                border.width: appsTabRoot.brutalUi ? appsTabRoot.brutalBorder : 0
                                border.color: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : "transparent"
                                Behavior on color { ColorAnimation { duration: 120 } }

                                HoverHandler { id: tileHover }

                                GlassFill {
                                    id: appTileGlass
                                    visible: !appsTabRoot.brutalUi
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: Qt.alpha(ThemeBackend.surface1, 0.3)
                                    tintAmount: 0.25
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: rootObj.s(8)
                                    anchors.rightMargin: rootObj.s(8)
                                    spacing: rootObj.s(8)

                                    IconButton {
                                        size: rootObj.s(32)
                                        cornerRadius: appsTabRoot.brutalUi ? rootObj.s(6) : ThemeBackend.borderRadius
                                        buttonIcon: appTile.modelData.icon !== "" ? appTile.modelData.icon : "󰏘"
                                        iconFontSize: rootObj.s(16)
                                        accentColor: appsTabRoot.brutalUi ? appsTabRoot.brutalTeal : ThemeBackend.surface1
                                        textColor: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.mauve
                                        Layout.alignment: Qt.AlignVCenter
                                        enabled: false
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: rootObj.s(1)

                                        Text {
                                            text: appTile.modelData.name
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: rootObj.s(12)
                                            font.weight: appsTabRoot.brutalUi ? Font.Black : Font.Bold
                                            color: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.text
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: appsTabRoot.subtitleFor(appTile.modelData)
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: rootObj.s(10)
                                            color: appsTabRoot.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                                            elide: Text.ElideMiddle
                                            Layout.fillWidth: true
                                        }
                                    }

                                    IconButton {
                                        visible: appTile.problem
                                        size: rootObj.s(28)
                                        cornerRadius: appsTabRoot.brutalUi ? rootObj.s(6) : Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                        buttonIcon: "󰀦"
                                        iconFontSize: rootObj.s(14)
                                        accentColor: appsTabRoot.brutalUi ? appsTabRoot.brutalCoral : Qt.alpha(ThemeBackend.red, 0.15)
                                        textColor: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.red
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: issuePopup.openFor(appTile.modelData)
                                    }

                                    IconButton {
                                        visible: appTile.modelData.custom && appTile.modelData.builtin
                                        size: rootObj.s(28)
                                        cornerRadius: appsTabRoot.brutalUi ? rootObj.s(6) : Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                        buttonIcon: "󰦛"
                                        iconFontSize: rootObj.s(14)
                                        accentColor: appsTabRoot.brutalUi ? appsTabRoot.brutalYellow : ThemeBackend.surface1
                                        textColor: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.text
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: AppTheming.reset(appTile.modelData.id)
                                    }

                                    IconButton {
                                        size: rootObj.s(28)
                                        cornerRadius: appsTabRoot.brutalUi ? rootObj.s(6) : Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                        buttonIcon: "󰏫"
                                        iconFontSize: rootObj.s(14)
                                        accentColor: appsTabRoot.brutalUi ? appsTabRoot.brutalPurple : ThemeBackend.surface1
                                        textColor: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.text
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: {
                                            if (appTile.modelData.custom) AppTheming.openFolder(appTile.modelData.dir);
                                            else AppTheming.customize(appTile.modelData.id);
                                        }
                                    }

                                    DeleteButton {
                                        size: rootObj.s(28)
                                        cornerRadius: appsTabRoot.brutalUi ? rootObj.s(6) : Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                                        iconFontSize: rootObj.s(14)
                                        Layout.alignment: Qt.AlignVCenter
                                        onClicked: AppTheming.setEnabled(appTile.modelData.id, false)
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: rootObj.s(40)
                        Layout.margins: rootObj.s(12)
                        visible: appsTabRoot.themedApps.length === 0

                        Text {
                            anchors.centerIn: parent
                            text: AppTheming.loaded ? I18n.t("guide.theme.apps.empty") : I18n.t("guide.theme.apps.loading")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(12)
                            color: appsTabRoot.brutalUi ? appsTabRoot.brutalInk : ThemeBackend.subtext0
                        }
                    }
                }
            }
        }
    }
}