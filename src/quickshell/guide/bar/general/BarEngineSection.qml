import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"
import "../../../reusables/guide"

SettingsBlob {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj
    property alias waybarThemeDropdown: waybarThemeDropdown

    readonly property var themeIds: [
        "default",
        "catppuccin-mocha",
        "catppuccin-macchiato",
        "catppuccin-frappe",
        "catppuccin-latte",
        "gruvbox-dark",
        "gruvbox-light"
    ]
    readonly property var themeLabels: [
        "Default (Warm)",
        "Catppuccin Mocha",
        "Catppuccin Macchiato",
        "Catppuccin Frappe",
        "Catppuccin Latte",
        "Gruvbox Dark",
        "Gruvbox Light"
    ]

    SettingsGroup {
        rootObj: section.tab.rootObj
        icon: "󰖲"
        title: "Bar UI"
        description: "Switch between Serpantinum Bar and Waybar Powerline UI"
        expanded: section.tab.barEngine === "waybar"

        Switch {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(190)
            implicitHeight: rootObj.s(32)
            options: ["Serpantinum", "Waybar"]
            currentIndex: section.tab.barEngine === "waybar" ? 1 : 0
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            textColor: ThemeBackend.subtext0
            activeTextColor: ThemeBackend.crust
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)
            onToggled: function(index) {
                section.tab.clearPendingGroup();
                section.tab.barEngine = (index === 1) ? "waybar" : "serpantinum";
                section.tab.updateBarSettings();
            }
        }

        subSettings: [
            SettingsRow {
                rootObj: section.tab.rootObj
                icon: "󰏘"
                title: "Waybar Theme"
                description: "Choose color palette for Waybar"

                Dropdown {
                    id: waybarThemeDropdown
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    implicitWidth: rootObj.s(190)
                    implicitHeight: rootObj.s(32)
                    options: section.themeLabels
                    currentIndex: {
                        let idx = section.themeIds.indexOf(section.tab.waybarTheme);
                        return idx >= 0 ? idx : 0;
                    }
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface0
                    hoverColor: ThemeBackend.surface1
                    dropdownColor: ThemeBackend.surface0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: function(index, value) {
                        section.tab.clearPendingGroup();
                        if (index >= 0 && index < section.themeIds.length) {
                            section.tab.waybarTheme = section.themeIds[index];
                            section.tab.updateBarSettings();
                        }
                    }
                }
            }
        ]
    }
}
