import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsRow {
    id: row
    required property var tab

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { row.brutalCfgRev++; }
        function onSettingsLoaded() { row.brutalCfgRev++; }
        function onRawSettingsChanged() { row.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void row.brutalCfgRev;
        if (row.tab && row.tab.isBrutal !== undefined) return Boolean(row.tab.isBrutal);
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
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    readonly property string mode: row.tab.transition.mode

    rootObj: row.tab.rootObj
    settingId: "wallpaper_transition"
    icon: "󰒝"
    iconAccentColor: row.isBrutal ? Qt.alpha(row.brutalPurple, 0.28) : Qt.alpha(ThemeBackend.mauve, 0.16)
    iconTextColor: row.isBrutal ? Qt.darker(row.brutalPurple, 1.55) : ThemeBackend.mauve
    baseColor: row.isBrutal ? row.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
    hoverColor: row.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
    borderColor: row.isBrutal ? row.brutalInk : ThemeBackend.subtleBorder(0.06)
    borderWidth: row.isBrutal ? row.brutalBorder : 1
    cornerRadius: row.isBrutal ? rootObj.s(9) : rootObj.s(12)
    onLightBackground: row.isBrutal
    title: I18n.t("guide.theme.wallpaper.transition.mode.title", "Transition")
    description: I18n.t("guide.theme.wallpaper.transition.mode.desc_" + row.mode)
    searchKeywords: "wallpaper transition animation effect random custom set fade wipe circle swipe paint wave blinds clock hex ink"

    Switch {
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        implicitWidth: rootObj.s(200)
        implicitHeight: rootObj.s(32)
        cornerRadius: row.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
        fontPixelSize: rootObj.s(11)
        options: Wallpaper.transitionModes.map(m => I18n.t("guide.theme.wallpaper.transition.mode." + m))
        currentIndex: Math.max(0, Wallpaper.transitionModes.indexOf(row.mode))
        accentColor: row.isBrutal ? row.brutalPurple : ThemeBackend.mauve
        baseColor: row.isBrutal ? row.brutalCream : ThemeBackend.surface1
        textColor: row.isBrutal ? row.brutalInkSub : ThemeBackend.text
        activeTextColor: row.isBrutal ? row.brutalInk : ThemeBackend.crust
        onValueChanged: function(index, value) {
            row.tab.updateTransition("mode", Wallpaper.transitionModes[index]);
        }
    }

    bottomContent: GridLayout {
        id: tilesGrid
        Layout.fillWidth: true
        columns: Math.max(1, Math.min(3, Math.floor(width / rootObj.s(160))))
        columnSpacing: row.isBrutal ? rootObj.s(8) : rootObj.s(10)
        rowSpacing: row.isBrutal ? rootObj.s(8) : rootObj.s(10)

        Repeater {
            model: Wallpaper.transitionIds

            delegate: TransitionTile {
                required property string modelData
                tab: row.tab
                transitionId: modelData
                selected: row.mode !== "random" && row.tab.isInRotation(modelData)
                interactive: row.mode !== "random"
                onPicked: row.tab.pickTransition(modelData)
            }
        }

        Repeater {
            model: (tilesGrid.columns - Wallpaper.transitionIds.length % tilesGrid.columns) % tilesGrid.columns

            delegate: Item {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
            }
        }
    }
}