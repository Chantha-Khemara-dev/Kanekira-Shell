import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "modules"

BarModulesSettings {
    id: barModulesRoot
    deferredStages: 12

    readonly property var configurableModules: ["left", "workspaces", "focus", "dock", "timedate", "vis", "sysmon", "wellbeing", "bat", "wifi", "bt", "vol", "mic", "kb", "media", "weather", "tray"]
    readonly property var moduleOrder: {
        let regIds = BarModuleRegistry.moduleIds();
        return configurableModules.filter(id => regIds.indexOf(id) !== -1);
    }
    property string selectedModule: "left"
    property bool selectionRestored: false

    function selectModule(id) {
        if (selectedModule === id) return;
        selectedModule = id;
        modulesFlick.contentY = 0;
        selectedModuleFile.setText(id + "\n");
    }

    function handleHorizontalKey(dir) {
        const n = moduleOrder.length;
        if (n === 0) return false;
        const i = moduleOrder.indexOf(selectedModule);
        selectModule(moduleOrder[(i + dir + n) % n]);
        return true;
    }

    FileView {
        id: selectedModuleFile
        path: Caching.getCacheDir("guide") + "/bar_module.txt"
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        const id = selectedModuleFile.text().trim();
        if (moduleOrder.indexOf(id) !== -1) selectedModule = id;
        selectionRestored = true;
    }

    function inView(item) {
        if (!item || !visible) return false;
        void modulesFlick.contentY;
        void modulesFlick.contentHeight;
        void modulesFlick.height;
        void item.y;
        void item.height;
        const top = item.mapToItem(modulesFlick.contentItem, 0, 0).y;
        const margin = modulesFlick.height * 0.5;
        return top + item.height > modulesFlick.contentY - margin && top < modulesFlick.contentY + modulesFlick.height + margin;
    }

    Flickable {
        id: modulesFlick
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(4)
        contentHeight: modulesCol.implicitHeight + rootObj.s(16)
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ScrollBar.vertical: ScrollBar {
            active: parent.moving || parent.movingVertically
            width: rootObj.s(4)
            policy: ScrollBar.AsNeeded
            contentItem: Rectangle {
                implicitWidth: rootObj.s(4)
                radius: rootObj.s(2)
                color: ThemeBackend.surface2
            }
        }

        ColumnLayout {
            id: modulesCol
            width: parent.width - (parent.contentHeight > parent.height ? rootObj.s(6) : 0)
            spacing: rootObj.s(12)

        ModuleSlot { moduleId: "left"; sourceComponent: BarMenuCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "workspaces"; stage: 1; sourceComponent: BarWorkspacesCard { tab: barModulesRoot } }
        ModuleSlot {
            moduleId: "focus"
            stage: 1
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "focus"
                title: I18n.t("guide.bar.modules.focus", "Focus")
                styleSettingId: "bar_focus_style"
                styleKeywords: "focus window title active style look default prism shader"
                styleIcon: "󰈈"
                styleTitle: I18n.t("guide.bar.focus.style.title", "Focus style")
                styleDescription: I18n.t("guide.bar.focus.style.desc", "Choose the visual appearance of the active window module")
            }
        }
        ModuleSlot { moduleId: "dock"; stage: 13; sourceComponent: BarDockCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "timedate"; stage: 2; sourceComponent: BarTimeDateCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "vis"; stage: 3; sourceComponent: BarVisualizerCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "sysmon"; stage: 4; sourceComponent: BarSysmonCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "wellbeing"; stage: 4; sourceComponent: BarWellbeingCard { tab: barModulesRoot } }
        ModuleSlot {
            moduleId: "bat"
            stage: 5
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "bat"
                title: I18n.t("guide.bar.modules.battery", "Battery")
                styleSettingId: "bar_bat_style"
                styleKeywords: "battery style look visual classic minimal text button ios android capsule"
                styleIcon: "󰂄"
                styleTitle: I18n.t("guide.bar.bat.style.title", "Battery style")
                styleDescription: I18n.t("guide.bar.bat.style.desc", "Choose the visual appearance of the battery indicator")
                toggles: [
                    {
                        key: "batShowPercent",
                        peerKey: "batShowIcon",
                        settingId: "bar_bat_show_percent",
                        keywords: "battery charge percentage percent number",
                        icon: "󰚥",
                        title: I18n.t("guide.bar.bat.show_percent.title", "Show percentage"),
                        desc: I18n.t("guide.bar.bat.show_percent.desc", "Display the numeric battery charge percentage"),
                        hideOnSideBar: true
                    },
                    {
                        key: "batShowIcon",
                        peerKey: "batShowPercent",
                        settingId: "bar_bat_show_icon",
                        keywords: "battery icon symbol indicator",
                        icon: "󰁹",
                        title: I18n.t("guide.bar.bat.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.bat.show_icon.desc", "Display the battery icon or graphic indicator")
                    }
                ]
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 2
                sourceComponent: BarTimeDateCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 3
                sourceComponent: BarVisualizerCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 4
                sourceComponent: BarSysmonCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 5
                sourceComponent: BarBatteryCard { tab: barModulesRoot }
            }
        }
        ModuleSlot {
            moduleId: "vol"
            stage: 8
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "vol"
                title: I18n.t("guide.bar.modules.volume", "Volume")
                styleSettingId: "bar_vol_style"
                styleKeywords: "volume audio style look button text layout"
                styleIcon: "󰕾"
                styleTitle: I18n.t("guide.bar.vol.style.title", "Style")
                styleDescription: I18n.t("guide.bar.vol.style.desc", "Choose the visual appearance of the volume module")
                toggles: [
                    {
                        key: "volShowIcon",
                        peerKey: "volShowPercent",
                        settingId: "bar_vol_show_icon",
                        keywords: "volume audio sound icon symbol indicator",
                        icon: "󰕾",
                        title: I18n.t("guide.bar.vol.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.vol.show_icon.desc", "Display the volume speaker icon")
                    },
                    {
                        key: "volShowPercent",
                        peerKey: "volShowIcon",
                        settingId: "bar_vol_show_percent",
                        keywords: "volume percentage percent level audio sound",
                        icon: "󰚥",
                        title: I18n.t("guide.bar.vol.show_percent.title", "Show percentage"),
                        desc: I18n.t("guide.bar.vol.show_percent.desc", "Display the numeric audio volume percentage")
                    }
                ]

                SettingsRow {
                    readonly property bool hideRow: barModulesRoot.volStyle !== "circle"

                    rootObj: barModulesRoot.rootObj
                    settingId: "bar_vol_line_thickness"
                    searchKeywords: "volume audio ring circle line thickness width stroke"
                    baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                    icon: "󰝦"
                    title: I18n.t("guide.bar.ring_thickness.title", "Ring thickness")
                    description: I18n.t("guide.bar.ring_thickness.desc", "Width of the progress ring line")
                    visible: !hideRow
                    searchable: !hideRow
                    hiddenByConfig: hideRow

                    NumberSelector {
                        id: volLineThicknessSelector
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: barModulesRoot.rootObj.s(140)
                        implicitHeight: barModulesRoot.rootObj.s(32)
                        from: 1
                        to: 5
                        stepSize: 0.5
                        decimals: 1
                        value: barModulesRoot.volLineThickness
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        buttonColor: ThemeBackend.surface1
                        buttonTextColor: ThemeBackend.text
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontFamily: ThemeBackend.fontFamily
                        fontPixelSize: barModulesRoot.rootObj.s(12)
                        onTriggered: barModulesRoot.setBarProp("volLineThickness", Math.round(volLineThicknessSelector.value * 10) / 10)
                    }
                }
            }
        }
        ModuleSlot {
            moduleId: "mic"
            stage: 8
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "mic"
                title: I18n.t("guide.bar.modules.microphone", "Microphone")
                styleSettingId: "bar_mic_style"
                styleKeywords: "microphone mic input style look button text circle layout"
                styleIcon: "󰕾"
                styleTitle: I18n.t("guide.bar.mic.style.title", "Style")
                styleDescription: I18n.t("guide.bar.mic.style.desc", "Choose the visual appearance of the microphone module")
                toggles: [
                    {
                        key: "micShowIcon",
                        peerKey: "micShowPercent",
                        settingId: "bar_mic_show_icon",
                        keywords: "microphone mic input icon symbol indicator",
                        icon: "󰍬",
                        title: I18n.t("guide.bar.mic.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.mic.show_icon.desc", "Display the microphone icon")
                    },
                    {
                        key: "micShowPercent",
                        peerKey: "micShowIcon",
                        settingId: "bar_mic_show_percent",
                        keywords: "microphone mic input percentage percent level",
                        icon: "󰚥",
                        title: I18n.t("guide.bar.mic.show_percent.title", "Show percentage"),
                        desc: I18n.t("guide.bar.mic.show_percent.desc", "Display the numeric microphone volume percentage")
                    }
                ]

                SettingsRow {
                    readonly property bool hideRow: barModulesRoot.micStyle !== "circle"

                    rootObj: barModulesRoot.rootObj
                    settingId: "bar_mic_line_thickness"
                    searchKeywords: "microphone mic input ring circle line thickness width stroke"
                    baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                    icon: "󰝦"
                    title: I18n.t("guide.bar.ring_thickness.title", "Ring thickness")
                    description: I18n.t("guide.bar.ring_thickness.desc", "Width of the progress ring line")
                    visible: !hideRow
                    searchable: !hideRow
                    hiddenByConfig: hideRow

                    NumberSelector {
                        id: micLineThicknessSelector
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: barModulesRoot.rootObj.s(140)
                        implicitHeight: barModulesRoot.rootObj.s(32)
                        from: 1
                        to: 5
                        stepSize: 0.5
                        decimals: 1
                        value: barModulesRoot.micLineThickness
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        buttonColor: ThemeBackend.surface1
                        buttonTextColor: ThemeBackend.text
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontFamily: ThemeBackend.fontFamily
                        fontPixelSize: barModulesRoot.rootObj.s(12)
                        onTriggered: barModulesRoot.setBarProp("micLineThickness", Math.round(micLineThicknessSelector.value * 10) / 10)
                    }
                }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 7
                sourceComponent: BarBluetoothCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 8
                sourceComponent: BarVolumeCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 9
                sourceComponent: BarKeyboardCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 10
                sourceComponent: BarMediaCard { tab: barModulesRoot }
            }

            Loader {
                Layout.fillWidth: true
                active: barModulesRoot.deferredStage >= 11
                sourceComponent: BarBrightnessCard { tab: barModulesRoot }
            }
        }
    }
}
