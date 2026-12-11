import QtQuick
import QtQuick.Layouts
import "../"

GuideTab {
    id: hubRoot

    property int activeSub: 0 // 0: Notifications, 1: Styles, 2: OSD

    function selectSubKey(k) {
        const key = String(k || "").toLowerCase();
        if (key === "notifications_styles" || key === "styles") activeSub = 1;
        else if (key === "osd") activeSub = 2;
        else activeSub = 0;
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: s(8)
        anchors.rightMargin: s(8)
        anchors.topMargin: s(4)
        spacing: s(10)

        // M3 Expressive Segmented Sub-Tab Switcher
        RowLayout {
            Layout.fillWidth: true
            spacing: s(8)

            Repeater {
                model: [
                    { idx: 0, label: "Notifications",    icon: "󰂚", accent: "#f5c2e7" },
                    { idx: 1, label: "Styles",           icon: "󰏘", accent: "#cba6f7" },
                    { idx: 2, label: "On-Screen Display",icon: "󰕾", accent: "#74c7ec" }
                ]
                Rectangle {
                    id: pill
                    required property var modelData
                    readonly property bool active: hubRoot.activeSub === modelData.idx
                    Layout.fillWidth: true
                    height: s(36)
                    radius: s(12)
                    color: ThemeBackend.brutalUi ? (active ? modelData.accent : (pHov.containsMouse ? ThemeBackend.brutalCream : ThemeBackend.brutalCreamAlt)) : (active ? modelData.accent : (pHov.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0))
                    border.width: ThemeBackend.brutalUi ? ThemeBackend.brutalBorderWidth : 1
                    border.color: ThemeBackend.brutalUi ? ThemeBackend.brutalInk : (active ? modelData.accent : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1))

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: s(6)
                        Text {
                            text: pill.modelData.icon
                            color: ThemeBackend.brutalUi ? (pill.active ? ThemeBackend.brutalInk : Qt.darker(pill.modelData.accent, 1.35)) : (pill.active ? ThemeBackend.crust : pill.modelData.accent)
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(14)
                        }
                        Text {
                            text: pill.modelData.label
                            color: pill.active ? (ThemeBackend.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.crust) : (ThemeBackend.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.text)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(11.5)
                            font.bold: pill.active
                        }
                    }

                    MouseArea {
                        id: pHov
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: hubRoot.activeSub = pill.modelData.idx
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Loader {
                id: notifLoader
                anchors.fill: parent
                visible: hubRoot.activeSub === 0
                Component.onCompleted: {
                    setSource("notifications/NotificationsTab.qml", {
                        "rootObj": hubRoot.rootObj,
                        "tabIndex": hubRoot.tabIndex,
                        "subTabIndex": -1
                    });
                }
            }

            Loader {
                id: stylesLoader
                anchors.fill: parent
                visible: hubRoot.activeSub === 1
                property bool loadedOnce: false
                onVisibleChanged: {
                    if (visible && !loadedOnce) {
                        loadedOnce = true;
                        setSource("notifications/NotificationsStylesTab.qml", {
                            "rootObj": hubRoot.rootObj,
                            "tabIndex": hubRoot.tabIndex,
                            "subTabIndex": -1
                        });
                    }
                }
            }

            Loader {
                id: osdLoader
                anchors.fill: parent
                visible: hubRoot.activeSub === 2
                property bool loadedOnce: false
                onVisibleChanged: {
                    if (visible && !loadedOnce) {
                        loadedOnce = true;
                        setSource("OnScreenDisplayTab.qml", {
                            "rootObj": hubRoot.rootObj,
                            "tabIndex": hubRoot.tabIndex,
                            "subTabIndex": -1
                        });
                    }
                }
            }
        }
    }
}
