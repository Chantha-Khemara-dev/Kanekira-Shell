import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../../reusables"

Popup {
    id: pickerPopup
    parent: rootObj ? rootObj : undefined
    x: parent && parent.width > 0 ? Math.max(0, Math.round((parent.width - width) / 2)) : 0
    y: parent && parent.height > 0 ? Math.max(0, Math.round((parent.height - height) / 2)) : 0
    modal: true
    dim: true
    width: rootObj ? Math.min(rootObj.width - rootObj.s(32), rootObj.s(480)) : 480
    padding: rootObj ? rootObj.s(12) : 12
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

    property var rootObj
    property string search: ""

    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { pickerPopup.brutalCfgRev++; }
        function onSettingsLoaded() { pickerPopup.brutalCfgRev++; }
        function onRawSettingsChanged() { pickerPopup.brutalCfgRev++; }
    }

    readonly property bool brutalUi: {
        void pickerPopup.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property int brutalBorder: Math.max(2, Math.round(pickerPopup.s(2)))

    readonly property int maxRows: 7
    readonly property var appById: {
        let map = {};
        for (let i = 0; i < AppTheming.apps.length; i++) map[AppTheming.apps[i].id] = AppTheming.apps[i];
        return map;
    }

    ListModel { id: idsModel }

    function s(v) {
        return rootObj ? rootObj.s(v) : v;
    }

    function rebuild() {
        let q = search.trim().toLowerCase();
        let ids = AppTheming.apps
            .filter(a => a.installed && (q === "" || a.name.toLowerCase().indexOf(q) !== -1 || a.id.indexOf(q) !== -1))
            .sort((a, b) => a.name.localeCompare(b.name))
            .map(a => a.id);
        let same = ids.length === idsModel.count;
        for (let i = 0; same && i < ids.length; i++) {
            if (idsModel.get(i).appId !== ids[i]) same = false;
        }
        if (same) return;
        idsModel.clear();
        for (let j = 0; j < ids.length; j++) idsModel.append({ appId: ids[j] });
    }

    function openPicker() {
        search = "";
        searchInput.text = "";
        rebuild();
        AppTheming.refresh();
        open();
        searchInput.forceInputFocus();
    }

    onSearchChanged: rebuild()

    Connections {
        target: AppTheming

        function onAppsChanged() {
            pickerPopup.rebuild();
        }
    }

    Connections {
        target: pickerPopup.rootObj ? pickerPopup.rootObj : null

        function onVisibleChanged() {
            if (pickerPopup.rootObj && !pickerPopup.rootObj.visible) pickerPopup.close();
        }
    }

    background: Rectangle {
        radius: pickerPopup.brutalUi
            ? pickerPopup.s(12)
            : (ThemeBackend.borderRadius <= 16 ? ThemeBackend.borderRadius * 1.5 : 24)
        color: pickerPopup.brutalUi
            ? pickerPopup.brutalCream
            : (pickerGlass.active ? "transparent" : ThemeBackend.base)
        border.width: pickerPopup.brutalUi ? pickerPopup.brutalBorder : 0
        border.color: pickerPopup.brutalUi ? pickerPopup.brutalInk : "transparent"

        GlassFill {
            id: pickerGlass
            visible: !pickerPopup.brutalUi
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.base
            tintAmount: 0.25
        }
    }

    contentItem: ColumnLayout {
        spacing: pickerPopup.s(10)

        RowLayout {
            Layout.fillWidth: true
            spacing: pickerPopup.s(8)

            Input {
                id: searchInput
                Layout.fillWidth: true
                Layout.preferredHeight: pickerPopup.s(34)
                placeholderText: I18n.t("guide.dock.picker.search")
                baseColor: pickerPopup.brutalUi ? pickerPopup.brutalCreamAlt : ThemeBackend.surface0
                accentColor: pickerPopup.brutalUi ? pickerPopup.brutalPurple : ThemeBackend.mauve
                textColor: pickerPopup.brutalUi ? pickerPopup.brutalInk : ThemeBackend.text
                subTextColor: pickerPopup.brutalUi ? "#3d352e" : ThemeBackend.subtext0
                borderColor: pickerPopup.brutalUi ? pickerPopup.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.6)
                cornerRadius: pickerPopup.brutalUi ? pickerPopup.s(7) : ThemeBackend.borderRadius
                fontPixelSize: pickerPopup.s(11)
                showClearButton: true
                onTextEdited: function(newText) { pickerPopup.search = newText; }
                onCleared: pickerPopup.search = ""
                Keys.onEscapePressed: function(event) {
                    pickerPopup.close();
                    event.accepted = true;
                }
            }

            ClickButton {
                implicitHeight: pickerPopup.s(34)
                maxWidth: pickerPopup.s(70)
                cornerRadius: pickerPopup.brutalUi ? pickerPopup.s(7) : ThemeBackend.borderRadius
                buttonText: I18n.t("guide.dock.picker.done")
                accentColor: pickerPopup.brutalUi ? pickerPopup.brutalPurple : ThemeBackend.mauve
                textColor: pickerPopup.brutalUi
                    ? pickerPopup.brutalInk
                    : (ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust)
                textFontSize: pickerPopup.s(11)
                onClicked: pickerPopup.close()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: pickerPopup.brutalUi ? pickerPopup.brutalBorder : 1
            color: pickerPopup.brutalUi ? pickerPopup.brutalInk : Qt.alpha(ThemeBackend.surface1, 0.3)
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: pickerPopup.maxRows * pickerPopup.s(48) - pickerPopup.s(4)
            clip: true

            ListView {
                id: pickerList
                anchors.fill: parent
                clip: true
                model: idsModel
                spacing: pickerPopup.s(4)
                boundsBehavior: Flickable.StopAtBounds
                property Item hoverItem: null

                GlassLens {
                    id: pickerLens
                    visible: !pickerPopup.brutalUi
                    z: -1
                    targetX: pickerList.hoverItem ? pickerList.hoverItem.x : 0
                    targetY: pickerList.hoverItem ? pickerList.hoverItem.y : 0
                    targetWidth: pickerList.hoverItem ? pickerList.hoverItem.width : 0
                    targetHeight: pickerList.hoverItem ? pickerList.hoverItem.height : 0
                    radius: ThemeBackend.borderRadius
                    tintColor: ThemeBackend.surface0
                    tintAmount: 0.3
                    shadow: 0
                    restPress: 0.2
                    magnify: pickerPopup.s(4)
                    press: pickerList.hoverItem && pickerList.hoverItem.pressed ? 0.8 : 0
                }

                ScrollBar.vertical: ScrollBar {
                    active: parent.moving || parent.movingVertically
                    width: pickerPopup.s(4)
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle {
                        implicitWidth: pickerPopup.s(4)
                        radius: pickerPopup.s(2)
                        color: pickerPopup.brutalUi ? pickerPopup.brutalInk : ThemeBackend.surface2
                    }
                }

                delegate: Rectangle {
                    id: row
                    required property string appId
                    required property int index

                    readonly property var modelData: pickerPopup.appById[appId] || ({ id: appId, name: appId, icon: "", outputs: [], enabled: false })
                    readonly property bool isAdded: modelData.enabled
                    readonly property bool pressed: rowMa.pressed
                    readonly property bool lensWanted: rowMa.containsMouse
                    readonly property color contentOnAdded: pickerPopup.brutalUi
                        ? pickerPopup.brutalInk
                        : (rowGlass.active ? ThemeBackend.text : ThemeBackend.crust)

                    width: pickerList.width - pickerPopup.s(6)
                    height: pickerPopup.s(44)
                    radius: pickerPopup.brutalUi ? pickerPopup.s(8) : ThemeBackend.borderRadius
                    color: pickerPopup.brutalUi
                        ? (isAdded
                            ? pickerPopup.brutalYellow
                            : (rowMa.containsMouse ? "#ffffff" : pickerPopup.brutalCreamAlt))
                        : (rowGlass.active
                            ? "transparent"
                            : (isAdded
                                ? ThemeBackend.mauve
                                : ((rowMa.containsMouse && !pickerLens.glassActive) ? Qt.alpha(ThemeBackend.surface1, 0.4) : Qt.alpha(ThemeBackend.surface0, 0.25))))
                    border.width: pickerPopup.brutalUi ? pickerPopup.brutalBorder : 0
                    border.color: pickerPopup.brutalUi ? pickerPopup.brutalInk : "transparent"

                    Behavior on color { ColorAnimation { duration: 150 } }

                    onLensWantedChanged: {
                        if (lensWanted) pickerList.hoverItem = row;
                        else if (pickerList.hoverItem === row) pickerList.hoverItem = null;
                    }
                    Component.onDestruction: {
                        if (pickerList.hoverItem === row) pickerList.hoverItem = null;
                    }

                    GlassFill {
                        id: rowGlass
                        visible: !pickerPopup.brutalUi
                        anchors.fill: parent
                        radius: parent.radius
                        allowed: row.isAdded || (rowMa.containsMouse && !pickerLens.glassActive)
                        forceClear: row.isAdded
                        tintColor: row.isAdded ? ThemeBackend.text : ThemeBackend.surface0
                        tintAmount: row.isAdded ? 0.1 : 0.3
                        tintStrength: row.isAdded ? 1.0 : 0.5
                        press: rowMa.pressed ? 0.8 : (row.isAdded ? 0.6 : 0.2)
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: pickerPopup.s(8)
                        anchors.rightMargin: pickerPopup.s(8)
                        spacing: pickerPopup.s(8)

                        Rectangle {
                            implicitWidth: pickerPopup.s(28)
                            implicitHeight: pickerPopup.s(28)
                            Layout.alignment: Qt.AlignVCenter
                            radius: pickerPopup.brutalUi ? pickerPopup.s(6) : Math.round(pickerPopup.s(28) * 0.28)
                            color: pickerPopup.brutalUi
                                ? (row.isAdded ? pickerPopup.brutalPurple : pickerPopup.brutalTeal)
                                : (iconGlass.active
                                    ? "transparent"
                                    : (row.isAdded ? Qt.tint(ThemeBackend.surface0, Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.2)) : ThemeBackend.surface0))
                            border.width: pickerPopup.brutalUi ? 1.6 : 0
                            border.color: pickerPopup.brutalInk

                            GlassFill {
                                id: iconGlass
                                visible: !pickerPopup.brutalUi
                                anchors.fill: parent
                                radius: parent.radius
                                forceClear: row.isAdded
                                tintColor: row.isAdded ? ThemeBackend.text : ThemeBackend.surface2
                                tintAmount: row.isAdded ? 0.1 : 0.3
                            }

                            Text {
                                anchors.centerIn: parent
                                text: row.modelData.icon !== "" ? row.modelData.icon : "󰏘"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: pickerPopup.s(14)
                                color: pickerPopup.brutalUi
                                    ? pickerPopup.brutalInk
                                    : (row.isAdded ? (rowGlass.active ? ThemeBackend.text : ThemeBackend.mauve) : ThemeBackend.text)
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: pickerPopup.s(1)

                            Text {
                                text: row.modelData.name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: pickerPopup.s(11)
                                font.weight: (row.isAdded || pickerPopup.brutalUi) ? Font.Bold : Font.Medium
                                color: pickerPopup.brutalUi
                                    ? pickerPopup.brutalInk
                                    : (row.isAdded ? row.contentOnAdded : ThemeBackend.text)
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            Text {
                                text: row.modelData.outputs.length > 0 ? row.modelData.outputs[0] : row.modelData.id
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: pickerPopup.s(9)
                                color: pickerPopup.brutalUi
                                    ? "#3d352e"
                                    : (row.isAdded ? row.contentOnAdded : ThemeBackend.subtext0)
                                opacity: row.isAdded ? 0.9 : 0.85
                                elide: Text.ElideMiddle
                                Layout.fillWidth: true
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }
                    }

                    MouseArea {
                        id: rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/iconbutton/click.wav");
                            AppTheming.setEnabled(row.modelData.id, !row.isAdded);
                        }
                    }
                }

                Item {
                    anchors.fill: parent
                    visible: idsModel.count === 0

                    Text {
                        anchors.centerIn: parent
                        text: AppTheming.loaded ? I18n.t("guide.dock.picker.empty") : I18n.t("guide.theme.apps.loading")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: pickerPopup.s(11)
                        color: pickerPopup.brutalUi ? pickerPopup.brutalInk : ThemeBackend.subtext0
                    }
                }
            }
        }
    }
}