import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property bool isOpen: false
    property var windows: []
    property int selectedIndex: 0

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    function open(step) {
        let delta = (step === undefined) ? 1 : step;
        if (root.isOpen) {
            if (root.windows.length > 0) {
                root.selectedIndex = (root.selectedIndex + delta + root.windows.length) % root.windows.length;
            }
            return;
        }
        root.refreshWindows(delta);
        root.isOpen = true;
    }

    function next() { root.open(1); }
    function prev() { root.open(-1); }
    function toggle() { if (root.isOpen) root.close(); else root.open(1); }
    function close() { root.isOpen = false; }

    function confirmSelection() {
        if (root.windows.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.windows.length) {
            let winObj = root.windows[root.selectedIndex];
            if (winObj && winObj.address) {
                Quickshell.execDetached([
                    "bash", "-c",
                    "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
                    "hyprctl dispatch 'hl.dsp.focus({ window = \"address:" + winObj.address + "\" })' >/dev/null 2>&1 || " +
                    "hyprctl dispatch focuswindow address:" + winObj.address + " >/dev/null 2>&1"
                ]);
            }
        }
        root.close();
    }

    function refreshWindows(initialStep) {
        clientsProc.pendingStep = initialStep || 1;
        if (clientsProc.running) clientsProc.running = false;
        clientsProc.buf = "";
        clientsProc.running = true;
    }

    Process {
        id: clientsProc
        property string buf: ""
        property int pendingStep: 1
        command: [
            "bash", "-c",
            "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
            "hyprctl clients -j 2>/dev/null || echo '[]'"
        ]
        stdout: SplitParser {
            splitMarker: ""
            onRead: d => { clientsProc.buf += d; }
        }
        onExited: (code) => {
            try {
                let list = JSON.parse(clientsProc.buf || "[]");
                if (!Array.isArray(list)) list = [];
                let filtered = list.filter(c => c && c.workspace && c.workspace.id > 0 && c.workspace.id !== 99);
                filtered.sort((a, b) => Number(a.focusHistoryID || 999) - Number(b.focusHistoryID || 999));
                root.windows = filtered.map(c => ({
                    address: String(c.address || ""),
                    title: String(c.title || c.class || "Window"),
                    appClass: String(c.class || "App"),
                    wsName: String(c.workspace.name || c.workspace.id || "")
                }));
                if (root.windows.length > 1) {
                    root.selectedIndex = (clientsProc.pendingStep >= 0) ? 1 : (root.windows.length - 1);
                } else {
                    root.selectedIndex = 0;
                }
            } catch (e) {
                root.windows = [];
                root.selectedIndex = 0;
            }
        }
    }

    IpcHandler {
        target: "altSwitcher"
        function next(): void { root.next(); }
        function prev(): void { root.prev(); }
        function toggle(): void { root.toggle(); }
        function close(): void { root.close(); }
    }

    Loader {
        active: root.isOpen
        sourceComponent: PanelWindow {
            WlrLayershell.namespace: "qs-altswitcher"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.02, 0.03, 0.04, 0.48)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: Math.min(parent.width - root.s(64), Math.max(root.s(420), rowList.implicitWidth + root.s(44)))
                    height: root.s(194)
                    radius: root.s(24)
                    color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.92)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)
                    focus: true

                    MouseArea { anchors.fill: parent; onClicked: function(m) { m.accepted = true; } }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            root.close();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            root.confirmSelection();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                            root.next();
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                            root.prev();
                            event.accepted = true;
                        }
                    }

                    Keys.onReleased: function(event) {
                        if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) {
                            root.confirmSelection();
                            event.accepted = true;
                        }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: root.s(18)
                        spacing: root.s(12)

                        Flickable {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            contentWidth: rowList.implicitWidth
                            contentHeight: height
                            clip: true

                            Text {
                                visible: root.windows.length === 0
                                anchors.centerIn: parent
                                text: "No open windows"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(13)
                                color: ThemeBackend.subtext0
                            }

                            RowLayout {
                                id: rowList
                                height: parent.height
                                spacing: root.s(14)

                                Repeater {
                                    model: root.windows
                                    delegate: Rectangle {
                                        id: itemTile
                                        required property var modelData
                                        required property int index
                                        readonly property bool isSelected: index === root.selectedIndex

                                        Layout.preferredWidth: root.s(224)
                                        Layout.fillHeight: true
                                        radius: root.s(16)
                                        color: isSelected
                                            ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.16)
                                            : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
                                        border.width: isSelected ? 2 : 1
                                        border.color: isSelected ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.10)
                                        scale: isSelected ? 1.0 : 0.97

                                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                        Behavior on color { ColorAnimation { duration: 140 } }

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onEntered: root.selectedIndex = itemTile.index
                                            onClicked: root.confirmSelection()
                                        }

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: root.s(10)
                                            spacing: root.s(8)

                                            // Header: Small App Icon + Class + WS Pill
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: root.s(6)

                                                Image {
                                                    Layout.preferredWidth: root.s(16)
                                                    Layout.preferredHeight: root.s(16)
                                                    source: itemTile.modelData.appClass ? Quickshell.iconPath(itemTile.modelData.appClass.toLowerCase(), true) : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    visible: status === Image.Ready
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    text: itemTile.modelData.appClass
                                                    elide: Text.ElideRight
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(11)
                                                    font.bold: true
                                                    color: itemTile.isSelected ? ThemeBackend.text : ThemeBackend.subtext0
                                                }

                                                Rectangle {
                                                    implicitWidth: wsTxt.implicitWidth + root.s(10)
                                                    implicitHeight: root.s(18)
                                                    radius: root.s(9)
                                                    color: itemTile.isSelected
                                                        ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.25)
                                                        : Qt.rgba(1, 1, 1, 0.08)
                                                    Text {
                                                        id: wsTxt
                                                        anchors.centerIn: parent
                                                        text: "WS " + itemTile.modelData.wsName
                                                        font.family: ThemeBackend.fontFamily
                                                        font.pixelSize: root.s(9)
                                                        font.bold: true
                                                        color: itemTile.isSelected ? ThemeBackend.mauve : ThemeBackend.subtext0
                                                    }
                                                }
                                            }

                                            // Center Mini Window Preview Frame
                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                radius: root.s(10)
                                                color: Qt.rgba(0.05, 0.06, 0.08, 0.80)
                                                border.width: 1
                                                border.color: Qt.rgba(1, 1, 1, 0.07)

                                                Image {
                                                    id: bigIco
                                                    anchors.centerIn: parent
                                                    width: root.s(46)
                                                    height: root.s(46)
                                                    source: itemTile.modelData.appClass ? Quickshell.iconPath(itemTile.modelData.appClass.toLowerCase(), true) : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    visible: status === Image.Ready
                                                }

                                                Text {
                                                    visible: !bigIco.visible
                                                    anchors.centerIn: parent
                                                    text: "󰖯"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(34)
                                                    color: ThemeBackend.mauve
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
