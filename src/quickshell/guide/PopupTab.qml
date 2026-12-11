import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"
import "../reusables/guide"

GuideTab {
    id: popupTabRoot

    property var defaultPopupSettings: ({
        "popupScale": 1.0,
        "panelBelowBar": true,
        "detachPopups": true,
        "panelGapPx": 10
    })

    property real popupScale: {
        let v = generalSettings.popupScale !== undefined ? Number(generalSettings.popupScale) : 1.0;
        return (isNaN(v) || v <= 0) ? 1.0 : Math.max(0.6, Math.min(1.3, v));
    }
    property bool panelBelowBar: generalSettings.panelBelowBar !== undefined ? Boolean(generalSettings.panelBelowBar) : true
    property bool detachPopups: generalSettings.detachPopups !== undefined ? Boolean(generalSettings.detachPopups) : true
    property int panelGapPx: {
        let v = generalSettings.panelGapPx !== undefined ? Number(generalSettings.panelGapPx) : 10;
        if (isNaN(v) || v < 0 || v > 36) return 10;
        return Math.round(v);
    }
    property var generalSettings: Config.getSetting("general", defaultPopupSettings)

    function updateGeneralSettings() {
        if (typeof Config !== "undefined" && !Config.dataReady) return;
        let current = Object.assign({}, Config.getSetting("general", defaultPopupSettings));
        current.popupScale = popupTabRoot.popupScale;
        current.panelBelowBar = popupTabRoot.panelBelowBar;
        current.detachPopups = popupTabRoot.detachPopups;
        current.panelGapPx = popupTabRoot.panelGapPx;
        Config.setSetting("general", current);
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: settingsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: rootObj.s(6)

            SettingsBlob {
                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_popupScale"
                    searchKeywords: "popup scale size floating popups"
                    icon: "󰈟"
                    title: "Popup size / Scale"
                    description: "Scale of floating popups (Wi-Fi, Volume, Music, Brightness, Calendar)"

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
                        value: popupScale * 100
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(val) {
                            let rounded = Math.round(val / 5) * 5;
                            let v = rounded / 100.0;
                            if (popupScale !== v) {
                                popupScale = v;
                                updateGeneralSettings();
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_detachPopups"
                    searchKeywords: "detach popups from bar floating panels"
                    icon: "󰘖"
                    title: "Detach popups from bar"
                    description: "Keep calendar and bar popups floating with a gap below the bar"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: detachPopups
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) {
                            detachPopups = c;
                            updateGeneralSettings();
                        }
                    }
                }

                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_panelBelowBar"
                    searchKeywords: "panels stop below the bar system notifications"
                    icon: "󰌾"
                    title: "Panels stop below the bar"
                    description: "System and notification panels start below the bar instead of covering it"

                    Toggle {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: panelBelowBar
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(c) {
                            panelBelowBar = c;
                            updateGeneralSettings();
                        }
                    }
                }

                SettingsRow {
                    rootObj: popupTabRoot.rootObj
                    settingId: "general_panelGapPx"
                    searchKeywords: "panel spacing gap between floating panels and the bar"
                    icon: "󰘖"
                    title: "Panel spacing"
                    description: "Gap between floating panels and the bar (px)"

                    Draggable {
                        Layout.rightMargin: rootObj.s(8)
                        implicitWidth: rootObj.s(180)
                        implicitHeight: rootObj.s(18)
                        from: 0
                        to: 36
                        stepSize: 1
                        defaultValue: 10
                        showValueBubble: true
                        valueFormatter: function(v) { return Math.round(v).toString() + "px" }
                        value: panelGapPx
                        backgroundColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        handleColor: ThemeBackend.text
                        handleBorderColor: ThemeBackend.mantle
                        onMoved: function(v) {
                            let nv = Math.round(v);
                            if (panelGapPx !== nv) {
                                panelGapPx = nv;
                                updateGeneralSettings();
                            }
                        }
                    }
                }
            }
        }
    }
}