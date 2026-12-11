import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsBlob {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    SettingsRow {
        rootObj: section.tab.rootObj
        icon: "󱓞"
        title: I18n.t("guide.general.quickactions.title") || "Quickactions"
        description: I18n.t("guide.general.quickactions.desc") || "Enable floating quickactions overlay"

        Toggle {
            checked: section.tab.quickactions
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.quickactions = c;
                section.tab.updateGeneralSettings();
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        fillControlWidth: true
        icon: "󰍍"
        title: I18n.t("guide.general.popuptest.title", "Popup size test")
        description: I18n.t("guide.general.popuptest.desc", "Open Wi-Fi/song popups to check popup size")

        GridLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: rootObj.s(420)
            Layout.preferredHeight: rootObj.s(30)
            clip: true
            columns: 2
            columnSpacing: rootObj.s(8)
            rowSpacing: rootObj.s(8)

            ClickButton {
                Layout.fillWidth: true
                Layout.minimumWidth: rootObj.s(80)
                Layout.maximumWidth: rootObj.s(200)
                Layout.preferredHeight: rootObj.s(30)
                buttonText: "Wi-Fi test"
                horizontalPadding: rootObj.s(8)
                cornerRadius: rootObj.s(10)
                onClicked: SettingsTestController.open("network")
            }
            ClickButton {
                Layout.fillWidth: true
                Layout.minimumWidth: rootObj.s(80)
                Layout.maximumWidth: rootObj.s(200)
                Layout.preferredHeight: rootObj.s(30)
                buttonText: "Song test"
                horizontalPadding: rootObj.s(8)
                cornerRadius: rootObj.s(10)
                onClicked: SettingsTestController.open("music")
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        fillControlWidth: true
        icon: "󰍋"
        title: I18n.t("guide.general.sidebartest.title", "Sidebar & system test")
        description: I18n.t("guide.general.sidebartest.desc", "Open sidebar and system panel to test slidebar spacing")

        GridLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: rootObj.s(420)
            Layout.preferredHeight: rootObj.s(30)
            clip: true
            columns: 2
            columnSpacing: rootObj.s(8)
            rowSpacing: rootObj.s(8)

            ClickButton {
                Layout.fillWidth: true
                Layout.minimumWidth: rootObj.s(80)
                Layout.maximumWidth: rootObj.s(200)
                Layout.preferredHeight: rootObj.s(30)
                buttonText: "Sidebar test"
                horizontalPadding: rootObj.s(8)
                cornerRadius: rootObj.s(10)
                onClicked: SidebarLeftController.show()
            }
            ClickButton {
                Layout.fillWidth: true
                Layout.minimumWidth: rootObj.s(80)
                Layout.maximumWidth: rootObj.s(200)
                Layout.preferredHeight: rootObj.s(30)
                buttonText: "System test"
                horizontalPadding: rootObj.s(8)
                cornerRadius: rootObj.s(10)
                onClicked: SettingsTestController.open("system")
            }
        }
    }
}
