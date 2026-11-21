import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property int workspaceCount: {
        let bs = (typeof Config !== "undefined") ? Config.getSetting("bar", {}) : {};
        let n = (bs && bs.workspaceCount !== undefined) ? Number(bs.workspaceCount) : 9;
        return Math.max(2, Math.min(9, isNaN(n) ? 9 : n));
    }

    property bool isOpen: false
    property int activeWorkspaceId: 1
    property var workspaceList: []
    property string searchQuery: ""
    property real monitorWidth: 1920
    property real monitorHeight: 1080
    property real monitorX: 0
    property real monitorY: 0

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    function open() {
        root.searchQuery = "";
        root.refreshData();
        root.isOpen = true;
    }

    function close() {
        root.isOpen = false;
        root.searchQuery = "";
    }

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    function runHyprDispatch(luaCmd, legacyCmd) {
        Quickshell.execDetached([
            "bash", "-c",
            "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
            "hyprctl dispatch " + luaCmd + " >/dev/null 2>&1 || hyprctl dispatch " + legacyCmd + " >/dev/null 2>&1"
        ]);
    }

    function focusWorkspace(wsId) {
        root.runHyprDispatch("'hl.dsp.focus({ workspace = " + wsId + " })'", "workspace " + wsId);
        root.close();
    }

    function focusWindow(address) {
        if (!address) return;
        root.runHyprDispatch("'hl.dsp.focus({ window = \"address:" + address + "\" })'", "focuswindow address:" + address);
        root.close();
    }

    function closeWindow(address) {
        if (!address) return;
        root.runHyprDispatch("'hl.dsp.window.close({ window = \"address:" + address + "\" })'", "closewindow address:" + address);
        refreshDelayTimer.restart();
    }

    function refreshData() {
        if (dataProc.running) dataProc.running = false;
        dataProc.buf = "";
        dataProc.running = true;
    }

    Timer {
        id: refreshDelayTimer
        interval: 180
        repeat: false
        onTriggered: root.refreshData()
    }

    Process {
        id: dataProc
        property string buf: ""
        command: [
            "bash", "-c",
            "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
            "echo '{\"active\":'$(hyprctl activeworkspace -j 2>/dev/null || echo '{}')',\"monitors\":'$(hyprctl monitors -j 2>/dev/null || echo '[]')',\"workspaces\":'$(hyprctl workspaces -j 2>/dev/null || echo '[]')',\"clients\":'$(hyprctl clients -j 2>/dev/null || echo '[]')'}'"
        ]
        stdout: SplitParser {
            splitMarker: ""
            onRead: data => { dataProc.buf += data; }
        }
        onExited: (code) => {
            try {
                let parsed = JSON.parse(dataProc.buf || "{}");
                let actId = (parsed.active && parsed.active.id !== undefined) ? Number(parsed.active.id) : 1;
                root.activeWorkspaceId = actId;

                let mons = Array.isArray(parsed.monitors) ? parsed.monitors : [];
                let actMon = mons.find(m => m.focused) || mons[0];
                if (actMon) {
                    root.monitorWidth = Math.max(640, Number(actMon.width || 1920));
                    root.monitorHeight = Math.max(480, Number(actMon.height || 1080));
                    root.monitorX = Number(actMon.x || 0);
                    root.monitorY = Number(actMon.y || 0);
                }

                let wsMap = {};
                let wss = Array.isArray(parsed.workspaces) ? parsed.workspaces : [];
                for (let i = 0; i < wss.length; i++) {
                    let w = wss[i];
                    if (w && w.id !== undefined && w.id > 0 && w.id !== 99) {
                        wsMap[w.id] = { id: Number(w.id), name: String(w.name || w.id), windows: [] };
                    }
                }
                if (!wsMap[actId] && actId > 0 && actId !== 99) {
                    wsMap[actId] = { id: actId, name: String(actId), windows: [] };
                }

                let clients = Array.isArray(parsed.clients) ? parsed.clients : [];
                for (let j = 0; j < clients.length; j++) {
                    let c = clients[j];
                    if (!c || !c.workspace || c.workspace.id === undefined) continue;
                    let wid = Number(c.workspace.id);
                    if (wid <= 0 || wid === 99) continue;
                    if (!wsMap[wid]) wsMap[wid] = { id: wid, name: String(c.workspace.name || wid), windows: [] };
                    let atArr = Array.isArray(c.at) ? c.at : [0, 0];
                    let szArr = Array.isArray(c.size) ? c.size : [root.monitorWidth, root.monitorHeight];
                    wsMap[wid].windows.push({
                        address: String(c.address || ""),
                        title: String(c.title || c.class || "Window"),
                        appClass: String(c.class || ""),
                        ax: Number(atArr[0] || 0),
                        ay: Number(atArr[1] || 0),
                        aw: Math.max(80, Number(szArr[0] || 400)),
                        ah: Math.max(80, Number(szArr[1] || 300)),
                        floating: Boolean(c.floating),
                        fullscreen: Boolean(c.fullscreen && c.fullscreen > 0)
                    });
                }

                // Show every configured workspace (1..count), even when empty,
                // so the overview always exposes all 9 workspaces.
                let out = [];
                for (let id = 1; id <= root.workspaceCount; id++) {
                    if (wsMap[id]) out.push(wsMap[id]);
                    else out.push({ id: id, name: String(id), windows: [] });
                }
                root.workspaceList = out;
            } catch (e) {
                root.workspaceList = [];
            }
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }

    Loader {
        active: root.isOpen
        sourceComponent: PanelWindow {
            id: win
            WlrLayershell.namespace: "qs-overview"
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
                color: Qt.rgba(0.02, 0.03, 0.04, 0.72)

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                Keys.onEscapePressed: root.close()

                ColumnLayout {
                    anchors.centerIn: parent
                    width: Math.min(parent.width - root.s(80), root.s(1320))
                    spacing: root.s(22)

                    // Top Search Pill
                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: Math.min(parent.width, root.s(460))
                        Layout.preferredHeight: root.s(44)
                        radius: root.s(22)
                        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.90)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        MouseArea { anchors.fill: parent; onClicked: function(m) { m.accepted = true; } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(16)
                            anchors.rightMargin: root.s(12)
                            spacing: root.s(10)

                            Text {
                                text: "󰍉"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(16)
                                color: ThemeBackend.mauve
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                focus: true
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(13)
                                color: ThemeBackend.text
                                clip: true
                                text: root.searchQuery
                                onTextChanged: root.searchQuery = text
                                Keys.onEscapePressed: root.close()

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Search windows or press 1-9..."
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(13)
                                    color: ThemeBackend.subtext0
                                    visible: searchInput.text.length === 0
                                }

                                Keys.onPressed: function(event) {
                                    if (searchInput.text.length === 0 && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                                        let wsNum = event.key - Qt.Key_0;
                                        root.focusWorkspace(wsNum);
                                        event.accepted = true;
                                    }
                                }
                            }

                            Rectangle {
                                implicitWidth: escText.implicitWidth + root.s(14)
                                implicitHeight: root.s(24)
                                radius: root.s(12)
                                color: Qt.rgba(1, 1, 1, 0.08)
                                Text {
                                    id: escText
                                    anchors.centerIn: parent
                                    text: "ESC"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10)
                                    font.bold: true
                                    color: ThemeBackend.subtext0
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.close()
                                }
                            }
                        }
                    }

                    // Centered Workspaces Strip / Grid
                    Flickable {
                        id: wsFlick
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(win.height - root.s(180), wsFlow.implicitHeight)
                        contentWidth: width
                        contentHeight: wsFlow.implicitHeight
                        clip: true

                        Flow {
                            id: wsFlow
                            width: wsFlick.width
                            spacing: root.s(18)

                            // Center items horizontally when they fit on one row
                            readonly property int itemW: root.s(360)
                            readonly property int visibleCount: {
                                let c = 0;
                                let q = root.searchQuery.trim().toLowerCase();
                                for (let i = 0; i < root.workspaceList.length; i++) {
                                    let ws = root.workspaceList[i];
                                    if (q === "" || (ws.windows || []).some(w => w.title.toLowerCase().includes(q) || w.appClass.toLowerCase().includes(q))) c++;
                                }
                                if (q === "") c++; // + empty workspace card
                                return c;
                            }
                            readonly property int totalRowW: visibleCount * itemW + Math.max(0, visibleCount - 1) * spacing
                            leftPadding: totalRowW < width ? Math.floor((width - totalRowW) / 2) : 0

                            Repeater {
                                model: root.workspaceList
                                delegate: Rectangle {
                                    id: wsCard
                                    required property var modelData
                                    readonly property bool isActiveWs: modelData.id === root.activeWorkspaceId
                                    readonly property var filteredWindows: {
                                        let q = root.searchQuery.trim().toLowerCase();
                                        let wins = modelData.windows || [];
                                        if (q === "") return wins;
                                        return wins.filter(w => w.title.toLowerCase().includes(q) || w.appClass.toLowerCase().includes(q));
                                    }

                                    visible: root.searchQuery.trim() === "" || filteredWindows.length > 0
                                    width: wsFlow.itemW
                                    height: root.s(248)
                                    radius: root.s(16)
                                    color: Qt.rgba(ThemeBackend.mantle.r, ThemeBackend.mantle.g, ThemeBackend.mantle.b, 0.90)
                                    border.width: isActiveWs ? 2 : 1
                                    border.color: isActiveWs ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.12)

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.focusWorkspace(wsCard.modelData.id)
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: root.s(10)
                                        spacing: root.s(8)

                                        // Workspace Header
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.leftMargin: root.s(4)
                                            Layout.rightMargin: root.s(4)
                                            spacing: root.s(8)

                                            Rectangle {
                                                implicitWidth: root.s(24)
                                                implicitHeight: root.s(24)
                                                radius: root.s(7)
                                                color: wsCard.isActiveWs ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.10)
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: String(wsCard.modelData.id)
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(12)
                                                    font.bold: true
                                                    color: wsCard.isActiveWs ? ThemeBackend.crust : ThemeBackend.text
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: "Workspace " + wsCard.modelData.name
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: root.s(12)
                                                font.bold: true
                                                color: ThemeBackend.text
                                            }

                                            Rectangle {
                                                visible: wsCard.isActiveWs
                                                implicitWidth: actLabel.implicitWidth + root.s(12)
                                                implicitHeight: root.s(20)
                                                radius: root.s(10)
                                                color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18)
                                                Text {
                                                    id: actLabel
                                                    anchors.centerIn: parent
                                                    text: "Active"
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(10)
                                                    font.bold: true
                                                    color: ThemeBackend.mauve
                                                }
                                            }
                                        }

                                        // Proportional 16:9 Mini-Screen Canvas
                                        Rectangle {
                                            id: miniScreen
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: root.s(10)
                                            color: Qt.rgba(0.04, 0.05, 0.06, 0.85)
                                            border.width: 1
                                            border.color: Qt.rgba(1, 1, 1, 0.06)
                                            clip: true

                                            Text {
                                                visible: wsCard.filteredWindows.length === 0
                                                anchors.centerIn: parent
                                                text: "Empty Workspace"
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: root.s(11)
                                                color: Qt.alpha(ThemeBackend.subtext0, 0.65)
                                            }

                                            Repeater {
                                                model: wsCard.filteredWindows
                                                delegate: Rectangle {
                                                    id: winTile
                                                    required property var modelData
                                                    property bool hovered: false

                                                    readonly property real pad: root.s(4)
                                                    readonly property real rawX: ((modelData.ax - root.monitorX) / root.monitorWidth) * miniScreen.width
                                                    readonly property real rawY: ((modelData.ay - root.monitorY) / root.monitorHeight) * miniScreen.height
                                                    readonly property real rawW: (modelData.aw / root.monitorWidth) * miniScreen.width
                                                    readonly property real rawH: (modelData.ah / root.monitorHeight) * miniScreen.height

                                                    x: Math.max(pad, Math.min(miniScreen.width - width - pad, rawX + pad / 2))
                                                    y: Math.max(pad, Math.min(miniScreen.height - height - pad, rawY + pad / 2))
                                                    width: Math.max(root.s(56), Math.min(miniScreen.width - pad * 2, rawW - pad))
                                                    height: Math.max(root.s(44), Math.min(miniScreen.height - pad * 2, rawH - pad))
                                                    z: hovered ? 10 : (modelData.floating ? 5 : 1)

                                                    radius: root.s(8)
                                                    color: hovered
                                                        ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.96)
                                                        : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.86)
                                                    border.width: hovered ? 1.5 : 1
                                                    border.color: hovered ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.14)

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onEntered: winTile.hovered = true
                                                        onExited: winTile.hovered = false
                                                        onClicked: function(mouse) {
                                                            mouse.accepted = true;
                                                            root.focusWindow(winTile.modelData.address);
                                                        }
                                                    }

                                                    ColumnLayout {
                                                        anchors.centerIn: parent
                                                        width: parent.width - root.s(14)
                                                        spacing: root.s(5)

                                                        Image {
                                                            id: appIco
                                                            Layout.alignment: Qt.AlignHCenter
                                                            Layout.preferredWidth: Math.min(root.s(30), Math.max(root.s(18), winTile.height * 0.28))
                                                            Layout.preferredHeight: Layout.preferredWidth
                                                            source: winTile.modelData.appClass ? Quickshell.iconPath(winTile.modelData.appClass.toLowerCase(), true) : ""
                                                            fillMode: Image.PreserveAspectFit
                                                            visible: status === Image.Ready
                                                        }

                                                        Text {
                                                            visible: !appIco.visible
                                                            Layout.alignment: Qt.AlignHCenter
                                                            text: "󰖯"
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: root.s(22)
                                                            color: ThemeBackend.mauve
                                                        }

                                                        Text {
                                                            Layout.fillWidth: true
                                                            horizontalAlignment: Text.AlignHCenter
                                                            text: winTile.modelData.title
                                                            elide: Text.ElideRight
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: root.s(11)
                                                            font.bold: true
                                                            color: ThemeBackend.text
                                                        }

                                                        Text {
                                                            visible: winTile.height >= root.s(86)
                                                            Layout.fillWidth: true
                                                            horizontalAlignment: Text.AlignHCenter
                                                            text: winTile.modelData.appClass
                                                            elide: Text.ElideRight
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: root.s(9)
                                                            color: ThemeBackend.subtext0
                                                        }
                                                    }

                                                    // Close Button on hover
                                                    Rectangle {
                                                        visible: winTile.hovered
                                                        anchors.top: parent.top
                                                        anchors.right: parent.right
                                                        anchors.margins: root.s(5)
                                                        width: root.s(20)
                                                        height: root.s(20)
                                                        radius: root.s(10)
                                                        color: Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.24)
                                                        border.width: 1
                                                        border.color: Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.5)

                                                        Text {
                                                            anchors.centerIn: parent
                                                            text: "󰅖"
                                                            font.family: ThemeBackend.fontFamily
                                                            font.pixelSize: root.s(10)
                                                            color: ThemeBackend.red
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.PointingHandCursor
                                                            onClicked: function(mouse) {
                                                                mouse.accepted = true;
                                                                root.closeWindow(winTile.modelData.address);
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            // + Empty Workspace Card (matching exact card size)
                            Rectangle {
                                id: emptyWsCard
                                visible: root.searchQuery.trim() === ""
                                width: wsFlow.itemW
                                height: root.s(248)
                                radius: root.s(16)
                                property bool hovered: false
                                color: hovered ? Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.60) : Qt.rgba(ThemeBackend.mantle.r, ThemeBackend.mantle.g, ThemeBackend.mantle.b, 0.52)
                                border.width: 1
                                border.color: hovered ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.10)

                                ColumnLayout {
                                    anchors.centerIn: parent
                                    spacing: root.s(8)
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        width: root.s(42)
                                        height: root.s(42)
                                        radius: root.s(21)
                                        color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.16)
                                        Text {
                                            anchors.centerIn: parent
                                            text: "󰐕"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(22)
                                            color: ThemeBackend.mauve
                                        }
                                    }
                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        text: "New Workspace"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        font.bold: true
                                        color: ThemeBackend.subtext0
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: emptyWsCard.hovered = true
                                    onExited: emptyWsCard.hovered = false
                                    onClicked: {
                                        root.runHyprDispatch("'hl.dsp.focus({ workspace = \"empty\" })'", "workspace empty");
                                        root.close();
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
