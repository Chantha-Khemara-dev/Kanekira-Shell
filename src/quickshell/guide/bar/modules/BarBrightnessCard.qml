import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"
import "../../../reusables/guide"

BarModuleCard {
    id: card
    title: I18n.t("guide.bar.modules.brightness", "Brightness")
    moduleId: "bri"
    styles: card.tab.briStyles
    currentStyle: card.tab.briStyle
    styleSettingId: "bar_bri_style"
    styleKeywords: "brightness display backlight style look button text layout"
    styleIcon: "󰃟"
    styleTitle: I18n.t("guide.bar.bri.style.title", "Style")
    styleDescription: I18n.t("guide.bar.bri.style.desc", "Choose the visual appearance of the brightness module")
    onStyleSelected: id => card.tab.setBriStyle(id)

    widgetComponent: Component {
        BarPreviewWidget {
            property string briStyle: variantId !== "" ? variantId : tab.briStyle
            property bool briShowIcon: tab.briShowIcon
            property bool briShowPercent: tab.briShowPercent
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_bri_show_icon"
        searchKeywords: "brightness display backlight icon symbol indicator"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰃟"
        title: I18n.t("guide.bar.bri.show_icon.title", "Show icon")
        description: I18n.t("guide.bar.bri.show_icon.desc", "Display the brightness sun icon")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.briShowIcon
            enabled: !checked || card.tab.briShowPercent
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                card.tab.setBriShowIcon(c);
            }
        }
    }

    SettingsRow {
        rootObj: card.rootObj
        settingId: "bar_bri_show_percent"
        searchKeywords: "brightness percentage percent level display backlight"
        baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
        icon: "󰚥"
        title: I18n.t("guide.bar.bri.show_percent.title", "Show percentage")
        description: I18n.t("guide.bar.bri.show_percent.desc", "Display the numeric screen brightness percentage")

        Toggle {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            checked: card.tab.briShowPercent
            enabled: !checked || card.tab.briShowIcon
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                card.tab.setBriShowPercent(c);
            }
        }
    }
}
