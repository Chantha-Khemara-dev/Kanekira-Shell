import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsBlob {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj
    property alias fontDropdown: fontDropdown
    property alias khmerFontDropdown: khmerFontDropdown

    readonly property bool isBrutal: Boolean(section.tab && section.tab.brutalUi)
    readonly property color brutalInk: (section.tab && section.tab.brutalInk) ? section.tab.brutalInk : "#141417"
    readonly property color brutalCream: (section.tab && section.tab.brutalCream) ? section.tab.brutalCream : ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: (section.tab && section.tab.brutalCreamAlt) ? section.tab.brutalCreamAlt : ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: (section.tab && section.tab.brutalYellow) ? section.tab.brutalYellow : "#fee440"
    readonly property color brutalPurple: (section.tab && section.tab.brutalPurple) ? section.tab.brutalPurple : "#a370f7"
    readonly property color brutalTeal: (section.tab && section.tab.brutalTeal) ? section.tab.brutalTeal : "#4ecdc4"
    readonly property int brutalBorder: (section.tab && section.tab.brutalBorder)
        ? section.tab.brutalBorder
        : Math.max(2, Math.round(rootObj.s(2)))

    // Non-brutal used to force a transparent fill (GlassFill drew the card),
    // but GlassFill is hidden in macOS mode, leaving this section see-through
    // to the black panel while grouped rows below render as proper cards.
    color: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosCardColor : "transparent")
    border.width: section.isBrutal ? section.brutalBorder : (ThemeBackend.macosBlur ? 1 : 0)
    border.color: section.isBrutal ? section.brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosCardBorderColor : "transparent")
    radius: section.isBrutal ? rootObj.s(10) : (typeof blobRadius !== "undefined" ? blobRadius : ThemeBackend.borderRadius)

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "color_mode"
        icon: "󰔎"
        title: I18n.t("guide.theme.mode.title", "Color mode")
        description: section.tab.useMatugen
            ? I18n.t("guide.theme.mode.desc", "Switch the shell, GTK, Qt and other themed apps between light and dark")
            : I18n.t("guide.theme.mode.fixed", "Fixed by the selected color theme. Choose Matugen to switch modes")
        searchKeywords: "color mode dark light theme night day white black gtk qt appearance"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        Switch {
            id: modeSwitch
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(200)
            implicitHeight: rootObj.s(32)
            cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)
            enabled: section.tab.useMatugen
            options: [
                I18n.t("guide.theme.mode.light", "Light"),
                I18n.t("guide.theme.mode.dark", "Dark")
            ]
            currentIndex: section.tab.effectiveMode === "light" ? 0 : 1
            Binding {
                target: modeSwitch
                property: "currentIndex"
                value: section.tab.effectiveMode === "light" ? 0 : 1
            }
            accentColor: section.isBrutal ? section.brutalYellow : ThemeBackend.mauve
            baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface1)
            textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.onColor(ThemeBackend.mauve)
            onValueChanged: function(index, value) {
                let mode = index === 0 ? "light" : "dark";
                if (mode !== section.tab.currentMode) {
                    section.tab.updateModeSetting(mode);
                }
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "font"
        icon: "󰛖"
        title: I18n.t("guide.theme.font.title")
        description: I18n.t("guide.theme.font.desc")
        searchKeywords: "font typeface family typography text"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: rootObj.s(6)

            IconButton {
                Layout.preferredWidth: rootObj.s(32)
                Layout.preferredHeight: rootObj.s(32)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: rootObj.s(6)
                buttonIcon: "󰉋"
                iconFontSize: rootObj.s(14)
                accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.surface0
                textColor: section.isBrutal
                    ? section.brutalInk
                    : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2)
                onClicked: {
                    let userFontsPath = Caching.stateDir ? (Caching.stateDir + "/fonts") : (Caching.home + "/.local/state/serpantinum/fonts");
                    let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };
                    Quickshell.execDetached(["bash", "-c", "mkdir -p \"" + escapeBash(userFontsPath) + "\" && xdg-open \"" + escapeBash(userFontsPath) + "\""]);
                }
            }

            IconButton {
                Layout.preferredWidth: rootObj.s(32)
                Layout.preferredHeight: rootObj.s(32)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: rootObj.s(6)
                buttonIcon: "󰐕"
                iconFontSize: rootObj.s(14)
                accentColor: section.isBrutal ? section.brutalYellow : ThemeBackend.surface0
                textColor: section.isBrutal
                    ? section.brutalInk
                    : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2)
                onClicked: section.tab.openFontPicker()
            }

            Dropdown {
                id: fontDropdown
                Layout.preferredWidth: rootObj.s(220)
                Layout.preferredHeight: rootObj.s(32)
                Layout.alignment: Qt.AlignVCenter
                options: section.tab.availableFonts
                currentIndex: options.indexOf(section.tab.currentFontFamily) >= 0 ? options.indexOf(section.tab.currentFontFamily) : 0
                placeholderText: I18n.t("guide.theme.font.select")
                fontFamily: ThemeBackend.fontFamily
                useOptionAsFontFamily: true
                accentColor: section.isBrutal ? section.brutalPurple : ThemeBackend.mauve
                baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface0)
                hoverColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface1
                dropdownColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface0
                borderColor: section.isBrutal ? section.brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosChipBorderColor : Qt.alpha(ThemeBackend.surface2, 0.6))
                textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
                cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    section.tab.currentFontFamily = value;
                    section.tab.updateFontSetting();
                }
                onClicked: {
                    section.tab.loadAvailableFonts();
                }
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "khmer_font"
        icon: "󰗊"
        title: I18n.t("guide.theme.khmer_font.title", "Khmer font")
        description: I18n.t("guide.theme.khmer_font.desc", "Choose the Khmer font used by serpantinum (restart shell to apply)")
        searchKeywords: "khmer font typeface family typography text ខ្មែរ"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: rootObj.s(8)

            IconButton {
                Layout.preferredWidth: rootObj.s(32)
                Layout.preferredHeight: rootObj.s(32)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: rootObj.s(6)
                buttonIcon: "󰑓"
                iconFontSize: rootObj.s(14)
                accentColor: section.tab.khmerFontNeedsRestart
                    ? (section.isBrutal ? section.brutalYellow : ThemeBackend.mauve)
                    : (section.isBrutal ? section.brutalCream : ThemeBackend.surface0)
                textColor: section.tab.khmerFontNeedsRestart
                    ? (section.isBrutal ? section.brutalInk : ThemeBackend.crust)
                    : (section.isBrutal ? section.brutalInk : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2))
                onClicked: section.tab.restartShellForKhmerFont()
            }

            Dropdown {
                id: khmerFontDropdown
                Layout.preferredWidth: rootObj.s(220)
                Layout.preferredHeight: rootObj.s(32)
                Layout.alignment: Qt.AlignVCenter
                options: section.tab.availableKhmerFonts
                currentIndex: options.indexOf(section.tab.currentKhmerFontFamily) >= 0 ? options.indexOf(section.tab.currentKhmerFontFamily) : 0
                placeholderText: I18n.t("guide.theme.khmer_font.select", "Select...")
                fontFamily: ThemeBackend.fontFamily
                useOptionAsFontFamily: true
                accentColor: section.isBrutal ? section.brutalPurple : ThemeBackend.mauve
                baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface0)
                hoverColor: section.isBrutal ? section.brutalCreamAlt : ThemeBackend.surface1
                dropdownColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface0
                borderColor: section.isBrutal ? section.brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosChipBorderColor : Qt.alpha(ThemeBackend.surface2, 0.6))
                textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
                cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(11)
                onValueChanged: function(index, value) {
                    if (value && value !== section.tab.currentKhmerFontFamily) {
                        section.tab.currentKhmerFontFamily = value;
                        section.tab.updateKhmerFontSetting();
                    }
                }
                onClicked: {
                    section.tab.loadAvailableKhmerFonts();
                }
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "border_radius"
        icon: "󰞁"
        title: I18n.t("guide.theme.radius.title")
        description: I18n.t("guide.theme.radius.desc")
        searchKeywords: "border radius corner round curvature rounding px"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        NumberSelector {
            id: radiusSelector
            implicitWidth: rootObj.s(150)
            implicitHeight: rootObj.s(32)
            from: 0
            to: 64
            stepSize: 1
            decimals: 0
            suffix: "px"
            value: section.tab.currentBorderRadius
            baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface0)
            accentColor: section.isBrutal ? section.brutalYellow : ThemeBackend.mauve
            buttonColor: section.isBrutal ? section.brutalCreamAlt : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface1)
            buttonTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            subTextColor: section.isBrutal ? "#3d352e" : ThemeBackend.subtext0
            borderColor: section.isBrutal ? section.brutalInk : (ThemeBackend.macosBlur ? ThemeBackend.macosChipBorderColor : Qt.alpha(ThemeBackend.surface2, 0.6))
            cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
            fontFamily: ThemeBackend.fontFamily
            fontPixelSize: rootObj.s(11)
            onValueChanged: function(val) {
                let num = (typeof val === "number" && !isNaN(val)) ? val : value;
                let rounded = Math.round(num);
                let snapped = section.tab.getSnappedRadius(rounded);
                if (!isNaN(snapped) && snapped >= 0 && snapped <= 64 && section.tab.currentBorderRadius !== snapped) {
                    section.tab.currentBorderRadius = snapped;
                    section.tab.borderRadiusDebounceTimer.restart();
                }
            }
            onTriggered: {
                let rounded = Math.round(radiusSelector.value);
                let snapped = section.tab.getSnappedRadius(rounded);
                section.tab.currentBorderRadius = snapped;
                section.tab.updateBorderRadiusSetting();
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "element_opacity"
        visible: true
        icon: "󰃟"
        title: I18n.t("guide.theme.element_opacity.title", "Element opacity")
        description: ThemeBackend.macosBlur
            ? I18n.t("guide.theme.element_opacity.macos_desc", "Adjust macOS blur tint density across bar, dock, widgets and popups")
            : I18n.t("guide.theme.element_opacity.desc", "Opacity of the bar, dock, widgets and every other shell element")
        searchKeywords: "element opacity transparency transparent translucent alpha bar dock widgets"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        Draggable {
            id: elementOpacitySlider
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            Layout.rightMargin: rootObj.s(8)
            implicitWidth: rootObj.s(220)
            implicitHeight: rootObj.s(18)
            from: 0
            to: 100
            stepSize: 1
            defaultValue: 100
            showValueBubble: true
            valueFormatter: function(v) { return Math.round(v) + "%" }
            value: section.tab.currentElementOpacity
            backgroundColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface0
            accentColor: section.isBrutal ? section.brutalPurple : ThemeBackend.mauve
            handleColor: section.isBrutal ? section.brutalYellow : ThemeBackend.text
            handleBorderColor: section.isBrutal ? section.brutalInk : ThemeBackend.mantle
            onMoved: function(val) {
                let rounded = Math.round(val);
                if (section.tab.currentElementOpacity !== rounded) {
                    section.tab.currentElementOpacity = rounded;
                    section.tab.elementOpacityDebounceTimer.restart();
                }
            }
            onDragFinished: {
                section.tab.elementOpacityDebounceTimer.stop();
                section.tab.updateElementOpacitySetting();
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "blur_background"
        icon: "󰂵"
        title: I18n.t("guide.theme.blur_background.title", "Add a blurred wallpaper background")
        description: I18n.t("guide.theme.blur_background.desc", "Blur the wallpaper behind every element that uses transparency")
        searchKeywords: "blur blurred wallpaper background frosted glass liquid glass apple transparency opacity"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        RowLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: rootObj.s(10)

            Switch {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: rootObj.s(300)
                implicitHeight: rootObj.s(32)
                cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
                fontPixelSize: rootObj.s(10.5)
                // Always clickable: picking a style while blur is off turns
                // blur on (see onValueChanged) instead of dead-clicking.
                options: [
                    I18n.t("guide.theme.blur_background.style.blur", "Blur"),
                    I18n.t("guide.theme.blur_background.style.liquid", "Liquid glass"),
                    I18n.t("guide.theme.blur_background.style.macos", "macOS Blur")
                ]
                currentIndex: section.tab.currentBlurStyle === "liquid" ? 1 : ((section.tab.currentBlurStyle === "macos" || section.tab.currentBlurStyle === "liquid-native") ? 2 : 0)
                accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
                baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface1)
                textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.onColor(ThemeBackend.mauve)
                onValueChanged: function(index, value) {
                    section.tab.updateBlurStyleSetting(index === 1 ? "liquid" : (index === 2 ? "macos" : "blur"));
                    if (!section.tab.currentBlurBackground) {
                        section.tab.updateBlurBackgroundSetting(true);
                    }
                }
                onClicked: {
                    if (!section.tab.currentBlurBackground) {
                        section.tab.updateBlurBackgroundSetting(true);
                    }
                }
            }

            Toggle {
                Layout.alignment: Qt.AlignVCenter
                checked: section.tab.currentBlurBackground
                accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
                baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface1)
                handleColor: section.isBrutal ? section.brutalInk : ThemeBackend.onColor(ThemeBackend.mauve)
                handleOffColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
                onToggled: function(val) {
                    section.tab.updateBlurBackgroundSetting(val);
                }
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "macos_blur_style"
        hiddenByConfig: !section.tab.currentBlurBackground || (section.tab.currentBlurStyle !== "macos" && section.tab.currentBlurStyle !== "liquid-native")
        unavailableReason: I18n.t("guide.theme.macos_style.unavailable", "Select macOS Blur above to switch Sonoma, Tahoe, Smoke, or Mist presets")
        icon: "󰀵"
        title: I18n.t("guide.theme.macos_style.title", "macOS blur style")
        description: I18n.t("guide.theme.macos_style.desc", "Native compositor blur over apps & widgets with zero extra RAM (Sonoma, Tahoe, Smoke, Mist)")
        searchKeywords: "macos blur style sonoma tahoe clear smoke dark mist visionos vibrancy frosted native compositor"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        Switch {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(300)
            implicitHeight: rootObj.s(32)
            cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(10.5)
            options: [
                I18n.t("guide.theme.macos_style.sonoma", "Sonoma"),
                I18n.t("guide.theme.macos_style.tahoe", "Tahoe"),
                I18n.t("guide.theme.macos_style.smoke", "Smoke"),
                I18n.t("guide.theme.macos_style.mist", "Mist")
            ]
            currentIndex: section.tab.currentMacosBlurStyle === "tahoe" ? 1 : (section.tab.currentMacosBlurStyle === "smoke" ? 2 : (section.tab.currentMacosBlurStyle === "mist" ? 3 : 0))
            accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
            baseColor: section.isBrutal ? section.brutalCream : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : ThemeBackend.surface1)
            textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.onColor(ThemeBackend.mauve)
            onValueChanged: function(index, value) {
                const styles = ["sonoma", "tahoe", "smoke", "mist"];
                section.tab.updateMacosBlurStyleSetting(styles[index] || "sonoma");
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "liquid_glass_style"
        hiddenByConfig: !section.tab.currentBlurBackground || section.tab.currentBlurStyle !== "liquid"
        unavailableReason: I18n.t("guide.theme.liquid_style.unavailable", "Select Liquid glass above to configure refractive water lens styles")
        icon: "󰖌"
        title: I18n.t("guide.theme.liquid_style.title", "Liquid glass style")
        description: I18n.t("guide.theme.liquid_style.desc", "Choose soft navbar glass, clear crystal lens, or rainbow prism water")
        searchKeywords: "liquid glass style navbar soft frosted crystal clear prism rainbow water color"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        Switch {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(270)
            implicitHeight: rootObj.s(32)
            cornerRadius: section.isBrutal ? rootObj.s(7) : ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(10.5)
            options: [
                I18n.t("guide.theme.liquid_style.soft", "Navbar"),
                I18n.t("guide.theme.liquid_style.crystal", "Crystal"),
                I18n.t("guide.theme.liquid_style.prism", "Prism")
            ]
            currentIndex: section.tab.currentLiquidGlassStyle === "crystal" ? 1 : (section.tab.currentLiquidGlassStyle === "prism" ? 2 : 0)
            accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
            baseColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface1
            textColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            activeTextColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
            onValueChanged: function(index, value) {
                section.tab.updateLiquidGlassStyleSetting(index === 1 ? "crystal" : (index === 2 ? "prism" : "soft"));
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "liquid_glass_merge"
        hiddenByConfig: !section.tab.currentBlurBackground || section.tab.currentBlurStyle !== "liquid"
        unavailableReason: I18n.t("guide.theme.liquid_style.unavailable", "Select Liquid glass above to enable liquid merging")
        icon: "󰘔"
        title: I18n.t("guide.theme.liquid_merge.title", "Liquid glass merge")
        description: I18n.t("guide.theme.liquid_merge.desc", "Smoothly merge nearby desktop widgets into one liquid shape")
        searchKeywords: "liquid glass merge join metaball widgets pull connect ទាញចូលគ្នា"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: section.tab.currentLiquidGlassMerge
            accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
            baseColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface1
            handleColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
            handleOffColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            onToggled: function(val) {
                section.tab.updateLiquidGlassMergeSetting(val);
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "liquid_glass_bar_dock_merge"
        hiddenByConfig: !section.tab.currentBlurBackground || section.tab.currentBlurStyle !== "liquid"
        unavailableReason: I18n.t("guide.theme.liquid_style.unavailable", "Select Liquid glass above to enable navbar & dock merging")
        icon: "󰯌"
        title: I18n.t("guide.theme.liquid_bar_dock_merge.title", "Merge with navbar & dock")
        description: I18n.t("guide.theme.liquid_bar_dock_merge.desc", "Allow widgets to merge into the navbar and dock background when dragged close")
        searchKeywords: "liquid glass merge navbar bar dock topbar panel connect ទាញចូលគ្នា"
        onLightBackground: section.isBrutal
        baseColor: section.isBrutal ? section.brutalCreamAlt : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.52))
        hoverColor: section.isBrutal ? "#ffffff" : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? Qt.alpha(ThemeBackend.surface1, 0.22) : ThemeBackend.surface1)
        borderWidth: 0
        borderColor: "transparent"

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            enabled: section.tab.currentLiquidGlassMerge
            checked: section.tab.currentLiquidGlassBarDockMerge
            accentColor: section.isBrutal ? section.brutalTeal : ThemeBackend.mauve
            baseColor: section.isBrutal ? section.brutalCream : ThemeBackend.surface1
            handleColor: section.isBrutal ? section.brutalInk : ThemeBackend.crust
            handleOffColor: section.isBrutal ? section.brutalInk : ThemeBackend.text
            onToggled: function(val) {
                section.tab.updateLiquidGlassBarDockMergeSetting(val);
            }
        }
    }

}