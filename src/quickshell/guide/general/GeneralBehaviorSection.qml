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
        icon: "󰁁"
        title: I18n.t("guide.general.popupscale.title", "Popup size")
        description: I18n.t("guide.general.popupscale.desc", "Scale of floating popups (Wi-Fi, Volume, Music)")

        Draggable {
            id: popupScaleSlider
            Layout.rightMargin: rootObj.s(8)
            implicitWidth: rootObj.s(180)
            implicitHeight: rootObj.s(18)
            from: 60
            to: 130
            stepSize: 5
            defaultValue: 100
            showValueBubble: true
            valueFormatter: function(v) { return Math.round(v) + "%" }
            value: section.tab.popupScale * 100
            backgroundColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            handleColor: ThemeBackend.text
            handleBorderColor: ThemeBackend.mantle
            onMoved: function(val) {
                let rounded = Math.round(val / 5) * 5;
                let v = rounded / 100.0;
                if (section.tab.popupScale !== v) {
                    section.tab.popupScale = v;
                    section.tab.updateGeneralSettings();
                }
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        icon: "󰋖"
        title: I18n.t("guide.general.panelbelowbar.title", "Panels stop below the bar")
        description: I18n.t("guide.general.panelbelowbar.desc", "System and notification panels start below the bar instead of covering it")

        Toggle {
            checked: section.tab.panelBelowBar
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.panelBelowBar = c;
                section.tab.updateGeneralSettings();
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        icon: "󰘖"
        title: I18n.t("guide.general.detachpopups.title", "Detach popups from bar")
        description: I18n.t("guide.general.detachpopups.desc", "Keep calendar and bar popups floating with a gap below the bar")

        Toggle {
            checked: section.tab.detachPopups
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.detachPopups = c;
                section.tab.updateGeneralSettings();
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        icon: "󰋸"
        title: I18n.t("guide.general.panelgap.title", "Panel spacing")
        description: I18n.t("guide.general.panelgap.desc", "Gap between floating panels and the bar (px)")

        Draggable {
            Layout.rightMargin: rootObj.s(8)
            implicitWidth: rootObj.s(180)
            implicitHeight: rootObj.s(18)
            from: 0
            to: 24
            stepSize: 1
            defaultValue: 10
            showValueBubble: true
            valueFormatter: function(v) { return Math.round(v).toString() + "px" }
            value: section.tab.panelGapPx
            backgroundColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            handleColor: ThemeBackend.text
            handleBorderColor: ThemeBackend.mantle
            onMoved: function(v) {
                let nv = Math.round(v);
                if (section.tab.panelGapPx !== nv) {
                    section.tab.panelGapPx = nv;
                    section.tab.updateGeneralSettings();
                }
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
