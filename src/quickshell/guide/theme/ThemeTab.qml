import QtQuick
import QtQuick.Layouts
import "../../"

ThemeTabState {
    id: themeTabRoot

    property alias fontDropdown: appearanceSection.fontDropdown
    property alias khmerFontDropdown: appearanceSection.khmerFontDropdown

    property real gridAvailableWidth: Math.max(0, settingsCol.width - rootObj.s(24))
    property real tileWidth: Math.max(rootObj.s(80), (gridAvailableWidth - 2 * rootObj.s(10)) / 3)

    onVisibleChanged: {
        if (!visible) {
            if (fontDropdown.isOpen) fontDropdown.closePopup();
            if (khmerFontDropdown.isOpen) khmerFontDropdown.closePopup();
            if (themeEditorLoader.item) themeEditorLoader.item.close();
        }
    }

    function openThemeEditorForNew() {
        themeEditorLoader.active = true;
        themeEditorLoader.item.openForNew();
    }

    Loader {
        id: themeEditorLoader
        active: false
        sourceComponent: ThemeEditor {
            rootObj: themeTabRoot.rootObj
            tileWidth: themeTabRoot.tileWidth
            onSaveRequested: function(themeObj) {
                themeTabRoot.saveCustomTheme(themeObj);
                themeTabRoot.applyPreset(themeObj);
            }
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(12)
        contentHeight: settingsCol.implicitHeight + rootObj.s(20)
        contentWidth: width
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: rootObj.s(6)

            // Quick Neo-Brutal UI toggle bar synced with GuideSidebar & general.brutalUi
            Item {
                Layout.fillWidth: true
                readonly property int shadowShift: themeTabRoot.brutalUi ? Math.max(2, Math.round(rootObj.s(2.5))) : 0
                readonly property int cardH: Math.round(rootObj.s(38))
                implicitHeight: cardH + shadowShift

                Rectangle {
                    visible: themeTabRoot.brutalUi
                    x: parent.shadowShift
                    y: parent.shadowShift
                    width: parent.width - parent.shadowShift
                    height: parent.cardH
                    radius: Math.round(rootObj.s(8))
                    color: themeTabRoot.brutalInk
                }

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width - parent.shadowShift
                    height: parent.cardH
                    radius: themeTabRoot.brutalUi ? Math.round(rootObj.s(8)) : ThemeBackend.borderRadius
                    color: themeTabRoot.brutalUi
                        ? themeTabRoot.brutalCream
                        : (ThemeBackend.macosBlur ? ThemeBackend.macosChipColor : Qt.alpha(ThemeBackend.surface0, 0.55))
                    border.width: themeTabRoot.brutalUi ? themeTabRoot.brutalBorder : 1
                    border.color: themeTabRoot.brutalUi
                        ? themeTabRoot.brutalInk
                        : (ThemeBackend.macosBlur ? ThemeBackend.macosChipBorderColor : Qt.alpha(ThemeBackend.surface2, 0.35))

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: rootObj.s(12)
                        anchors.rightMargin: rootObj.s(10)
                        spacing: rootObj.s(8)

                        Rectangle {
                            width: rootObj.s(24)
                            height: rootObj.s(24)
                            radius: themeTabRoot.brutalUi ? rootObj.s(6) : rootObj.s(7)
                            color: themeTabRoot.brutalUi ? themeTabRoot.brutalYellow : Qt.alpha(ThemeBackend.mauve, 0.2)
                            border.width: themeTabRoot.brutalUi ? 1.5 : 0
                            border.color: themeTabRoot.brutalInk

                            Text {
                                anchors.centerIn: parent
                                text: "󰏘"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: rootObj.s(13)
                                color: themeTabRoot.brutalUi ? themeTabRoot.brutalInk : ThemeBackend.mauve
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: themeTabRoot.brutalUi
                                ? "Theme UI: Neo-Brutalism Active"
                                : "Theme UI: Standard Mode"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: rootObj.s(11.5)
                            font.weight: themeTabRoot.brutalUi ? Font.Black : Font.DemiBold
                            color: themeTabRoot.brutalUi ? themeTabRoot.brutalInk : ThemeBackend.text
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            height: rootObj.s(26)
                            implicitWidth: toggleRow.implicitWidth + rootObj.s(14)
                            radius: themeTabRoot.brutalUi ? rootObj.s(6) : rootObj.s(8)
                            color: themeTabRoot.brutalUi
                                ? (uiToggleMa.containsMouse ? themeTabRoot.brutalPurple : themeTabRoot.brutalYellow)
                                : (uiToggleMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.surface1)
                            border.width: themeTabRoot.brutalUi ? 1.8 : 1
                            border.color: themeTabRoot.brutalUi ? themeTabRoot.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.4)
                            Behavior on color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                id: toggleRow
                                anchors.centerIn: parent
                                spacing: rootObj.s(5)

                                Text {
                                    text: themeTabRoot.brutalUi ? "󰕮" : "󰐕"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: rootObj.s(12)
                                    color: themeTabRoot.brutalUi
                                        ? themeTabRoot.brutalInk
                                        : (uiToggleMa.containsMouse ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text))
                                }

                                Text {
                                    text: themeTabRoot.brutalUi ? "Standard UI" : "Neo-Brutal UI"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: rootObj.s(10.5)
                                    font.weight: themeTabRoot.brutalUi ? Font.Black : Font.DemiBold
                                    color: themeTabRoot.brutalUi
                                        ? themeTabRoot.brutalInk
                                        : (uiToggleMa.containsMouse ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text))
                                }
                            }

                            MouseArea {
                                id: uiToggleMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: themeTabRoot.toggleBrutalUi()
                            }
                        }
                    }
                }
            }

            ThemeAppearanceSection { id: appearanceSection; tab: themeTabRoot }

            DesktopMenuStyleSection { tab: themeTabRoot }

            ThemeChristmasRow { tab: themeTabRoot }

            ThemePresetsSection { tab: themeTabRoot }
        }
    }
}