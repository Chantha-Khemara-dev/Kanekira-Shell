import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

ColumnLayout {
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
        if (section.tab && section.tab.isBrutal !== undefined) return Boolean(section.tab.isBrutal);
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
    readonly property int brutalBorder: Math.max(2, Math.round(rootObj ? rootObj.s(2) : 2))

    function brutalGlyph(col) {
        return col ? Qt.darker(col, 1.55) : section.brutalInk;
    }

    Layout.fillWidth: true
    spacing: section.isBrutal ? rootObj.s(8) : rootObj.s(6)

    component DurationSelector: NumberSelector {
        id: selector
        required property var tab
        required property string transitionId

        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        implicitWidth: tab.rootObj.s(130)
        implicitHeight: tab.rootObj.s(32)
        from: 0.1
        to: 10.0
        stepSize: 0.1
        decimals: 1
        suffix: "s"
        value: (Number(tab.effect(transitionId).duration) || 1000) / 1000
        baseColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface0
        accentColor: section.isBrutal ? section.brutalYellow : ThemeBackend.mauve
        buttonColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface1
        buttonTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
        textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
        subTextColor: section.isBrutal ? section.brutalInkSub : ThemeBackend.subtext0
        borderColor: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
        cornerRadius: section.isBrutal ? tab.rootObj.s(7) : ThemeBackend.borderRadius
        fontFamily: ThemeBackend.fontFamily
        fontPixelSize: tab.rootObj.s(11)
        onValueChanged: {
            let ms = Math.round(selector.value * 1000);
            if (!isNaN(ms) && ms >= 100 && ms !== Number(tab.effect(transitionId).duration)) {
                tab.updateEffect(transitionId, "duration", ms);
            }
        }
    }

    component OptionSwitch: Switch {
        id: optionSwitch
        required property var tab
        required property string transitionId
        required property string key
        required property var values

        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        implicitWidth: tab.rootObj.s(80) * values.length
        implicitHeight: tab.rootObj.s(32)
        cornerRadius: section.isBrutal ? tab.rootObj.s(7) : ThemeBackend.borderRadius
        fontPixelSize: tab.rootObj.s(11)
        options: values.map(v => I18n.t("guide.theme.wallpaper.transition." + key + "." + v))
        currentIndex: Math.max(0, values.indexOf(tab.effect(transitionId)[key]))
        accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
        baseColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface1
        textColor: section.isBrutal ? section.brutalInkSub : ThemeBackend.text
        activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
        onValueChanged: function(index, value) {
            tab.updateEffect(optionSwitch.transitionId, optionSwitch.key, optionSwitch.values[index]);
        }
    }

    SettingsRow {
        rootObj: section.rootObj
        settingId: "wallpaper_transition_fade"
        icon: "󰃟"
        iconAccentColor: section.isBrutal ? Qt.alpha("#89b4fa", 0.28) : Qt.alpha("#89b4fa", 0.16)
        iconTextColor: section.isBrutal ? section.brutalGlyph("#89b4fa") : "#89b4fa"
        baseColor: section.isBrutal ? section.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
        hoverColor: section.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
        borderColor: section.isBrutal ? section.brutalInk : ThemeBackend.subtleBorder(0.06)
        borderWidth: section.isBrutal ? section.brutalBorder : 1
        cornerRadius: section.isBrutal ? section.rootObj.s(9) : section.rootObj.s(12)
        onLightBackground: section.isBrutal
        title: section.tab.transitionName("fade")
        description: I18n.t("guide.theme.wallpaper.transition.fade.desc", "Cross-fade smoothly into the new wallpaper")
        searchKeywords: "wallpaper transition fade crossfade dissolve duration speed"

        DurationSelector { tab: section.tab; transitionId: "fade" }
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰡎"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalPurple, 0.28) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalPurple) : ThemeBackend.text
        title: section.tab.transitionName("wipe")
        description: I18n.t("guide.theme.wallpaper.transition.wipe.desc", "Split open from the middle of the screen")

        DurationSelector { tab: section.tab; transitionId: "wipe" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_wipe_orientation"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰡎"
                iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalPurple, 0.26) : Qt.alpha(ThemeBackend.mauve, 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalPurple) : ThemeBackend.mauve
                title: I18n.t("guide.theme.wallpaper.transition.orientation.title", "Orientation")
                description: I18n.t("guide.theme.wallpaper.transition.orientation.desc", "Axis the wipe opens along")
                searchKeywords: "wallpaper transition wipe orientation horizontal vertical split"

                OptionSwitch {
                    tab: section.tab
                    transitionId: "wipe"
                    key: "orientation"
                    values: Wallpaper.wipeOrientations
                }
            }
        ]
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰝦"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalTeal, 0.28) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalTeal) : ThemeBackend.text
        title: section.tab.transitionName("circle")
        description: I18n.t("guide.theme.wallpaper.transition.circle.desc", "Grow a circle outward until it covers the screen")

        DurationSelector { tab: section.tab; transitionId: "circle" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_circle_origin"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰓾"
                iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalTeal, 0.26) : Qt.alpha(ThemeBackend.teal, 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalTeal) : ThemeBackend.teal
                title: I18n.t("guide.theme.wallpaper.transition.origin.title", "Origin")
                description: I18n.t("guide.theme.wallpaper.transition.origin.desc", "Where the circle starts. The desktop menu always starts it where you clicked")
                searchKeywords: "wallpaper transition circle origin center random point"

                OptionSwitch {
                    tab: section.tab
                    transitionId: "circle"
                    key: "origin"
                    values: Wallpaper.circleOrigins
                }
            }
        ]
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰓡"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalYellow, 0.30) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalYellow) : ThemeBackend.text
        title: section.tab.transitionName("swipe")
        description: I18n.t("guide.theme.wallpaper.transition.swipe.desc", "Sweep across the screen from an edge or a corner")

        DurationSelector { tab: section.tab; transitionId: "swipe" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_swipe_direction"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰆌"
                iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalYellow, 0.30) : Qt.alpha(ThemeBackend.yellow, 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalYellow) : ThemeBackend.yellow
                title: I18n.t("guide.theme.wallpaper.transition.direction.title", "Direction")
                description: I18n.t("guide.theme.wallpaper.transition.direction.desc", "Edge or corner the swipe starts from")
                searchKeywords: "wallpaper transition swipe direction edge corner left right top bottom"

                Dropdown {
                    id: swipeDirectionDropdown
                    readonly property var values: ["random"].concat(Wallpaper.swipeDirections)
                    Layout.preferredWidth: section.rootObj.s(200)
                    Layout.preferredHeight: section.rootObj.s(32)
                    Layout.alignment: Qt.AlignVCenter
                    options: values.map(v => I18n.t("guide.theme.wallpaper.transition.direction." + v))
                    currentIndex: Math.max(0, values.indexOf(section.tab.effect("swipe").direction))
                    fuzzySearch: false
                    fontFamily: ThemeBackend.fontFamily
                    accentColor: section.isBrutal ? section.brutalPurple : ThemeBackend.mauve
                    baseColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: section.isBrutal ? "#ffffff" : ThemeBackend.surface1
                    dropdownColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface0
                    borderColor: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                    activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
                    cornerRadius: section.isBrutal ? section.rootObj.s(7) : ThemeBackend.borderRadius
                    fontPixelSize: section.rootObj.s(11)
                    onValueChanged: function(index, value) {
                        if (index >= 0 && index < values.length) section.tab.updateEffect("swipe", "direction", values[index]);
                    }
                }
            }
        ]
    }

    SettingsRow {
        rootObj: section.rootObj
        settingId: "wallpaper_transition_paint"
        icon: "󰏘"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalCoral, 0.28) : Qt.alpha(ThemeBackend.red, 0.16)
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalCoral) : ThemeBackend.red
        baseColor: section.isBrutal ? section.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
        hoverColor: section.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
        borderColor: section.isBrutal ? section.brutalInk : ThemeBackend.subtleBorder(0.06)
        borderWidth: section.isBrutal ? section.brutalBorder : 1
        cornerRadius: section.isBrutal ? section.rootObj.s(9) : section.rootObj.s(12)
        onLightBackground: section.isBrutal
        title: section.tab.transitionName("paint")
        description: I18n.t("guide.theme.wallpaper.transition.paint.desc", "Paint the new wallpaper in, cell by cell, from colonies that grow across the screen")
        searchKeywords: "wallpaper transition paint grow organic cells pixels colonies spread duration speed"

        DurationSelector { tab: section.tab; transitionId: "paint" }
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰞌"
        iconAccentColor: section.isBrutal ? Qt.alpha("#89b4fa", 0.28) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph("#89b4fa") : ThemeBackend.text
        title: section.tab.transitionName("wave")
        description: I18n.t("guide.theme.wallpaper.transition.wave.desc", "Sweep a curved liquid wave across the screen")

        DurationSelector { tab: section.tab; transitionId: "wave" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_wave_direction"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰆌"
                iconAccentColor: section.isBrutal ? Qt.alpha("#89b4fa", 0.26) : Qt.alpha("#89b4fa", 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph("#89b4fa") : "#89b4fa"
                title: I18n.t("guide.theme.wallpaper.transition.direction.title", "Direction")
                description: I18n.t("guide.theme.wallpaper.transition.wave.direction_desc", "Edge or corner the wave sweeps from")
                searchKeywords: "wallpaper transition wave fluid direction edge corner left right top bottom"

                Dropdown {
                    id: waveDirectionDropdown
                    readonly property var values: ["random"].concat(Wallpaper.swipeDirections)
                    Layout.preferredWidth: section.rootObj.s(200)
                    Layout.preferredHeight: section.rootObj.s(32)
                    Layout.alignment: Qt.AlignVCenter
                    options: values.map(v => I18n.t("guide.theme.wallpaper.transition.direction." + v))
                    currentIndex: Math.max(0, values.indexOf(section.tab.effect("wave").direction))
                    fuzzySearch: false
                    fontFamily: ThemeBackend.fontFamily
                    accentColor: section.isBrutal ? section.brutalPurple : ThemeBackend.mauve
                    baseColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface0
                    hoverColor: section.isBrutal ? "#ffffff" : ThemeBackend.surface1
                    dropdownColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface0
                    borderColor: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                    activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
                    cornerRadius: section.isBrutal ? section.rootObj.s(7) : ThemeBackend.borderRadius
                    fontPixelSize: section.rootObj.s(11)
                    onValueChanged: function(index, value) {
                        if (index >= 0 && index < values.length) section.tab.updateEffect("wave", "direction", values[index]);
                    }
                }
            }
        ]
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰂬"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalPurple, 0.28) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalPurple) : ThemeBackend.text
        title: section.tab.transitionName("blinds")
        description: I18n.t("guide.theme.wallpaper.transition.blinds.desc", "Open parallel slats across the screen in a staggered wave")

        DurationSelector { tab: section.tab; transitionId: "blinds" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_blinds_orientation"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰡎"
                iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalPurple, 0.26) : Qt.alpha(ThemeBackend.mauve, 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalPurple) : ThemeBackend.mauve
                title: I18n.t("guide.theme.wallpaper.transition.orientation.title", "Orientation")
                description: I18n.t("guide.theme.wallpaper.transition.blinds.orientation_desc", "Axis the blinds open along")
                searchKeywords: "wallpaper transition blinds venetian slats orientation horizontal vertical"

                OptionSwitch {
                    tab: section.tab
                    transitionId: "blinds"
                    key: "orientation"
                    values: Wallpaper.wipeOrientations
                }
            }
        ]
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰅐"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalTeal, 0.28) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalTeal) : ThemeBackend.text
        title: section.tab.transitionName("clock")
        description: I18n.t("guide.theme.wallpaper.transition.clock.desc", "Sweep clockwise around a point like a radar beam")

        DurationSelector { tab: section.tab; transitionId: "clock" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_clock_origin"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰓾"
                iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalTeal, 0.26) : Qt.alpha(ThemeBackend.teal, 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalTeal) : ThemeBackend.teal
                title: I18n.t("guide.theme.wallpaper.transition.origin.title", "Origin")
                description: I18n.t("guide.theme.wallpaper.transition.clock.origin_desc", "Where the sweep pivots from")
                searchKeywords: "wallpaper transition clock sweep radar origin center random point"

                OptionSwitch {
                    tab: section.tab
                    transitionId: "clock"
                    key: "origin"
                    values: Wallpaper.circleOrigins
                }
            }
        ]
    }

    SettingsGroup {
        rootObj: section.rootObj
        icon: "󰋙"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalYellow, 0.30) : ThemeBackend.surface0
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalYellow) : ThemeBackend.text
        title: section.tab.transitionName("hex")
        description: I18n.t("guide.theme.wallpaper.transition.hex.desc", "Reveal the new wallpaper through a rippling honeycomb of hexagons")

        DurationSelector { tab: section.tab; transitionId: "hex" }

        subSettings: [
            SettingsRow {
                rootObj: section.rootObj
                settingId: "wallpaper_transition_hex_size"
                baseColor: section.isBrutal ? section.brutalCream : Qt.alpha(ThemeBackend.surface1, 0.35)
                borderColor: section.isBrutal ? section.brutalInk : "transparent"
                borderWidth: section.isBrutal ? Math.max(1.5, Math.round(section.rootObj.s(1.6))) : 0
                cornerRadius: section.isBrutal ? section.rootObj.s(8) : section.rootObj.s(12)
                onLightBackground: section.isBrutal
                icon: "󰩨"
                iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalYellow, 0.30) : Qt.alpha(ThemeBackend.yellow, 0.16)
                iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalYellow) : ThemeBackend.yellow
                title: I18n.t("guide.theme.wallpaper.transition.hex.size_title", "Hex size")
                description: I18n.t("guide.theme.wallpaper.transition.hex.size_desc", "Size of each hexagon tile in the grid")
                searchKeywords: "wallpaper transition hex grid hexagon honeycomb tile cell size scale"

                NumberSelector {
                    id: hexSizeSelector
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: section.rootObj.s(130)
                    implicitHeight: section.rootObj.s(32)
                    from: 20
                    to: 240
                    stepSize: 10
                    decimals: 0
                    suffix: "px"
                    value: Number(section.tab.effect("hex").size) || 80
                    baseColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface0
                    accentColor: section.isBrutal ? section.brutalYellow : ThemeBackend.mauve
                    buttonColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface1
                    buttonTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                    textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                    subTextColor: section.isBrutal ? section.brutalInkSub : ThemeBackend.subtext0
                    borderColor: section.isBrutal ? section.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: section.isBrutal ? section.rootObj.s(7) : ThemeBackend.borderRadius
                    fontFamily: ThemeBackend.fontFamily
                    fontPixelSize: section.rootObj.s(11)
                    onValueChanged: {
                        let px = Math.round(hexSizeSelector.value);
                        if (!isNaN(px) && px >= 20 && px <= 240 && px !== Number(section.tab.effect("hex").size)) {
                            section.tab.updateEffect("hex", "size", px);
                        }
                    }
                }
            }
        ]
    }

    SettingsRow {
        rootObj: section.rootObj
        settingId: "wallpaper_transition_ink"
        icon: "󰖌"
        iconAccentColor: section.isBrutal ? Qt.alpha(section.brutalPurple, 0.28) : Qt.alpha(ThemeBackend.mauve, 0.16)
        iconTextColor: section.isBrutal ? section.brutalGlyph(section.brutalPurple) : ThemeBackend.mauve
        baseColor: section.isBrutal ? section.brutalCreamAlt : Qt.alpha(ThemeBackend.surface0, 0.52)
        hoverColor: section.isBrutal ? "#ffffff" : Qt.alpha(ThemeBackend.surface1, 0.5)
        borderColor: section.isBrutal ? section.brutalInk : ThemeBackend.subtleBorder(0.06)
        borderWidth: section.isBrutal ? section.brutalBorder : 1
        cornerRadius: section.isBrutal ? section.rootObj.s(9) : section.rootObj.s(12)
        onLightBackground: section.isBrutal
        title: section.tab.transitionName("ink")
        description: I18n.t("guide.theme.wallpaper.transition.ink.desc", "Bloom organically across the screen like watercolor ink")
        searchKeywords: "wallpaper transition ink bleed watercolor organic bloom fluid duration speed"

        DurationSelector { tab: section.tab; transitionId: "ink" }
    }
}