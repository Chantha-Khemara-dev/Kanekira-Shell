import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

Rectangle {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { section.brutalCfgRev++; }
        function onSettingsLoaded() { section.brutalCfgRev++; }
        function onRawSettingsChanged() { section.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void section.brutalCfgRev;
        if (section.tab && section.tab.brutalUi !== undefined) return Boolean(section.tab.brutalUi);
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: (section.tab && section.tab.brutalInk) ? section.tab.brutalInk : "#141417"
    readonly property color brutalCream: (section.tab && section.tab.brutalCream) ? section.tab.brutalCream : ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: (section.tab && section.tab.brutalCreamAlt) ? section.tab.brutalCreamAlt : ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: (section.tab && section.tab.brutalYellow) ? section.tab.brutalYellow : "#fee440"
    readonly property color brutalPurple: (section.tab && section.tab.brutalPurple) ? section.tab.brutalPurple : "#a370f7"
    readonly property color brutalTeal: (section.tab && section.tab.brutalTeal) ? section.tab.brutalTeal : "#4ecdc4"
    readonly property int brutalBorder: (section.tab && section.tab.brutalBorder)
        ? section.tab.brutalBorder
        : Math.max(2, Math.round(rootObj.s(2)))

    Layout.fillWidth: true
    implicitHeight: themesSectionCol.implicitHeight + rootObj.s(14)
    radius: section.isBrutal ? rootObj.s(10) : ThemeBackend.borderRadius
    color: section.isBrutal
        ? section.brutalCream
        : (gf2.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4))
    border.width: section.isBrutal ? section.brutalBorder : 0
    border.color: section.isBrutal ? section.brutalInk : "transparent"

    GlassFill {
        id: gf2
        visible: !section.isBrutal
        anchors.fill: parent
        radius: parent.radius
        tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
        tintAmount: 0.25
    }
    clip: !section.isBrutal

    ColumnLayout {
        id: themesSectionCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0

        SettingsRow {
            id: colorSchemesRow
            rootObj: section.tab.rootObj
            settingId: "colors"
            icon: "󰏘"
            onLightBackground: section.isBrutal
            title: I18n.t("guide.theme.colors.title")
            description: I18n.t("guide.theme.colors.desc")
            searchKeywords: "colors theme presets scheme palette matugen catppuccin"
            baseColor: "transparent"
            hoverColor: "transparent"
            borderWidth: 0
            color: highlightFlash > 0.001
                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, highlightFlash * 0.18)
                : "transparent"

            RowLayout {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                spacing: rootObj.s(8)

                IconButton {
                    Layout.alignment: Qt.AlignVCenter
                    size: rootObj.s(32)
                    Layout.preferredWidth: rootObj.s(32)
                    Layout.preferredHeight: rootObj.s(32)
                    cornerRadius: section.isBrutal ? rootObj.s(7) : rootObj.s(8)
                    buttonIcon: "󰐕"
                    iconFontSize: rootObj.s(14)
                    accentColor: section.isBrutal ? section.brutalYellow : ThemeBackend.surface0
                    textColor: section.isBrutal
                        ? section.brutalInk
                        : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2)
                    onClicked: {
                        if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/clickbutton/click.wav");
                        section.tab.openThemeEditorForNew();
                    }
                }

                Input {
                    id: themeSearchInput
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: rootObj.s(180)
                    placeholderText: I18n.t("guide.theme.colors.search")
                    baseColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface0
                    accentColor: section.isBrutal ? section.brutalPurple : ThemeBackend.mauve
                    textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                    subTextColor: section.isBrutal ? "#3d352e" : ThemeBackend.subtext0
                    borderColor: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    charSpacing: 1
                    onTextEdited: newText => section.tab.themeSearchText = newText
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: section.isBrutal ? section.brutalBorder : 1
            color: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.surface1, 0.3)
        }

        GridLayout {
            id: themesGrid
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(12)
            Layout.rightMargin: rootObj.s(12)
            Layout.topMargin: rootObj.s(12)
            Layout.bottomMargin: rootObj.s(12)
            columns: 3
            rowSpacing: rootObj.s(10)
            columnSpacing: rootObj.s(10)

            Repeater {
                model: section.tab.filteredUserPresets
                delegate: ThemePresetDelegate { tab: section.tab }
            }

            Repeater {
                model: section.tab.filteredSystemPresets
                delegate: ThemePresetDelegate { tab: section.tab }
            }
        }
    }
}