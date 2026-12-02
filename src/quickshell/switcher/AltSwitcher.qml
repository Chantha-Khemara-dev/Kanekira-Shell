import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property bool isOpen: false
    property bool isLoading: false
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
            if (winObj && winObj.niriId !== undefined && winObj.niriId !== "") {
                Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(winObj.niriId)]);
            } else if (winObj && winObj.address) {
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
        root.isLoading = true;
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
            "if [ -n \"$NIRI_SOCKET\" ]; then " +
            "python3 -c 'import json,subprocess; " +
            "ws={w[\"id\"]:w.get(\"idx\",w[\"id\"]) for w in json.loads(subprocess.check_output([\"niri\",\"msg\",\"-j\",\"workspaces\"]))}; " +
            "wins=json.loads(subprocess.check_output([\"niri\",\"msg\",\"-j\",\"windows\"])); " +
            "print(json.dumps([{**c,\"ws_idx\":ws.get(c.get(\"workspace_id\"),c.get(\"workspace_id\",\"\"))} for c in wins]))' 2>/dev/null || echo '[]'; " +
            "else export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
            "hyprctl clients -j 2>/dev/null || echo '[]'; fi"
        ]
        stdout: SplitParser {
            splitMarker: ""
            onRead: d => { clientsProc.buf += d; }
        }
        onExited: (code) => {
            try {
                let list = JSON.parse(clientsProc.buf || "[]");
                if (!Array.isArray(list)) list = [];
                let cleanApp = function(raw) {
                    let s = String(raw || "App");
                    if (s.indexOf("chrome-") === 0) return "Chrome";
                    let parts = s.split(".");
                    if (parts.length >= 3) return parts[parts.length - 1];
                    return s;
                };
                if (list.length > 0 && list[0] && list[0].app_id !== undefined) {
                    // Niri windows JSON — sort by workspace index ascending, then window id
                    list.sort((a, b) => {
                        let wa = Number(a.ws_idx !== undefined ? a.ws_idx : 999);
                        let wb = Number(b.ws_idx !== undefined ? b.ws_idx : 999);
                        if (wa !== wb) return wa - wb;
                        return Number(a.id || 0) - Number(b.id || 0);
                    });
                    let focusedIdx = list.findIndex(c => Boolean(c.is_focused));
                    if (focusedIdx < 0) focusedIdx = 0;
                    root.windows = list.map(c => ({
                        niriId: String(c.id || ""),
                        address: "",
                        title: String(c.title || c.app_id || "Window"),
                        appClass: String(c.app_id || "App"),
                        displayApp: cleanApp(c.app_id),
                        wsName: String(c.ws_idx !== undefined ? c.ws_idx : (c.workspace_id || ""))
                    }));
                    if (root.windows.length > 1) {
                        let step = clientsProc.pendingStep >= 0 ? 1 : -1;
                        root.selectedIndex = (focusedIdx + step + root.windows.length) % root.windows.length;
                    } else {
                        root.selectedIndex = 0;
                    }
                } else {
                    let filtered = list.filter(c => c && c.workspace && c.workspace.id > 0 && c.workspace.id !== 99);
                    filtered.sort((a, b) => {
                        let wa = Number(a.workspace.id || 999);
                        let wb = Number(b.workspace.id || 999);
                        if (wa !== wb) return wa - wb;
                        return Number(a.focusHistoryID || 999) - Number(b.focusHistoryID || 999);
                    });
                    let focusedIdx = filtered.findIndex(c => Number(c.focusHistoryID) === 0);
                    if (focusedIdx < 0) focusedIdx = 0;
                    root.windows = filtered.map(c => ({
                        niriId: "",
                        address: String(c.address || ""),
                        title: String(c.title || c.class || "Window"),
                        appClass: String(c.class || "App"),
                        displayApp: cleanApp(c.class),
                        wsName: String(c.workspace.name || c.workspace.id || "")
                    }));
                    if (root.windows.length > 1) {
                        let step = clientsProc.pendingStep >= 0 ? 1 : -1;
                        root.selectedIndex = (focusedIdx + step + root.windows.length) % root.windows.length;
                    } else {
                        root.selectedIndex = 0;
                    }
                }
            } catch (e) {
                root.windows = [];
                root.selectedIndex = 0;
            }
            root.isLoading = false;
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
        onActiveChanged: if (!active) Qt.callLater(gc)

        sourceComponent: PanelWindow {
            id: switcherWin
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

            property bool _shown: false
            readonly property bool _ready: _shown && !root.isLoading
            Component.onCompleted: Qt.callLater(() => {
                _shown = true;
                card.forceActiveFocus();
            })

            readonly property real tileWidth: root.s(250)
            readonly property real tileHeight: root.s(205)
            readonly property real tileSpacing: root.s(18)
            readonly property real pad: root.s(16)
            readonly property int maxVisibleTiles: Math.max(1, Math.min(5, root.windows.length))

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: "transparent"

                property real lastWheelTime: 0
                function handleWheelEvent(wheel) {
                    let d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                    if (d === 0) return;
                    let now = Date.now();
                    if (now - lastWheelTime < 90) return;
                    lastWheelTime = now;
                    if (d > 0) root.prev();
                    else root.next();
                    wheel.accepted = true;
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                    onWheel: wheel => backdrop.handleWheelEvent(wheel)
                }

                Item {
                    id: card
                    anchors.centerIn: parent
                    width: root.windows.length === 0
                        ? root.s(300)
                        : Math.min(parent.width - root.s(32), switcherWin.maxVisibleTiles * (switcherWin.tileWidth + switcherWin.tileSpacing) + root.s(80))
                    height: switcherWin.tileHeight + root.s(56)
                    focus: true

                    opacity: switcherWin._ready ? 1.0 : 0.0
                    scale: switcherWin._ready ? 1.0 : 0.94
                    Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.05 } }

                    WheelHandler {
                        onWheel: wheel => backdrop.handleWheelEvent(wheel)
                    }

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

                    Text {
                        visible: !root.isLoading && root.windows.length === 0
                        anchors.centerIn: parent
                        text: "No open windows"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13)
                        color: ThemeBackend.subtext0
                    }

                    PathView {
                        id: pathView
                        visible: root.windows.length > 0
                        anchors.fill: parent
                        model: root.windows
                        pathItemCount: Math.min(7, Math.max(1, root.windows.length))
                        preferredHighlightBegin: 0.5
                        preferredHighlightEnd: 0.5
                        highlightRangeMode: PathView.StrictlyEnforceRange
                        snapMode: PathView.SnapToItem
                        highlightMoveDuration: 260
                        flickDeceleration: 1800
                        maximumFlickVelocity: 2500
                        interactive: root.windows.length > 1
                        clip: false

                        WheelHandler {
                            onWheel: wheel => backdrop.handleWheelEvent(wheel)
                        }

                        Component.onCompleted: {
                            if (root.selectedIndex >= 0 && root.selectedIndex < root.windows.length)
                                currentIndex = root.selectedIndex;
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0 && currentIndex < root.windows.length && root.selectedIndex !== currentIndex)
                                root.selectedIndex = currentIndex;
                        }

                        Connections {
                            target: root
                            function onSelectedIndexChanged() {
                                if (pathView.currentIndex !== root.selectedIndex && root.selectedIndex >= 0 && root.selectedIndex < root.windows.length)
                                    pathView.currentIndex = root.selectedIndex;
                            }
                            function onWindowsChanged() {
                                Qt.callLater(() => {
                                    if (root.selectedIndex >= 0 && root.selectedIndex < root.windows.length)
                                        pathView.currentIndex = root.selectedIndex;
                                });
                            }
                        }

                        path: Path {
                            startX: 0
                            startY: pathView.height / 2
                            PathAttribute { name: "itemScale"; value: 0.78 }
                            PathAttribute { name: "itemOpacity"; value: 0.58 }
                            PathAttribute { name: "itemZ"; value: 1 }

                            PathLine {
                                x: pathView.width * 0.5
                                y: pathView.height / 2
                            }
                            PathAttribute { name: "itemScale"; value: 1.06 }
                            PathAttribute { name: "itemOpacity"; value: 1.0 }
                            PathAttribute { name: "itemZ"; value: 20 }

                            PathLine {
                                x: pathView.width
                                y: pathView.height / 2
                            }
                            PathAttribute { name: "itemScale"; value: 0.78 }
                            PathAttribute { name: "itemOpacity"; value: 0.58 }
                            PathAttribute { name: "itemZ"; value: 1 }
                        }

                        delegate: Rectangle {
                            id: itemTile
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: PathView.isCurrentItem

                            width: switcherWin.tileWidth
                            height: switcherWin.tileHeight
                            radius: root.s(18)
                            scale: PathView.itemScale !== undefined ? PathView.itemScale : 1.0
                            opacity: PathView.itemOpacity !== undefined ? PathView.itemOpacity : 1.0
                            z: PathView.itemZ !== undefined ? PathView.itemZ : 1

                            color: isSelected
                                ? Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
                                : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.78)
                            border.width: isSelected ? 2 : 1
                            border.color: isSelected
                                ? ThemeBackend.sapphire
                                : (tileHover.hovered ? Qt.rgba(ThemeBackend.sapphire.r, ThemeBackend.sapphire.g, ThemeBackend.sapphire.b, 0.45) : Qt.rgba(1, 1, 1, 0.14))

                            Behavior on color { ColorAnimation { duration: 150 } }

                            HoverHandler {
                                id: tileHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                onTapped: {
                                    root.selectedIndex = itemTile.index;
                                    root.confirmSelection();
                                }
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: root.s(12)
                                spacing: root.s(8)

                                // Header: App Class + WS Pill
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: root.s(6)

                                    Text {
                                        Layout.fillWidth: true
                                        text: itemTile.modelData.displayApp || itemTile.modelData.appClass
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
                                            ? Qt.rgba(ThemeBackend.sapphire.r, ThemeBackend.sapphire.g, ThemeBackend.sapphire.b, 0.25)
                                            : Qt.rgba(1, 1, 1, 0.08)
                                        Text {
                                            id: wsTxt
                                            anchors.centerIn: parent
                                            text: "WS " + itemTile.modelData.wsName
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(9)
                                            font.bold: true
                                            color: itemTile.isSelected ? ThemeBackend.sapphire : ThemeBackend.subtext0
                                        }
                                    }
                                }

                                // Center Icon + Title
                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: root.s(8)
                                        spacing: root.s(10)

                                        Item { Layout.fillHeight: true }

                                        Image {
                                            id: bigIco
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: root.s(58)
                                            Layout.preferredHeight: root.s(58)
                                            source: itemTile.modelData.appClass ? Quickshell.iconPath(itemTile.modelData.appClass.toLowerCase(), true) : ""
                                            fillMode: Image.PreserveAspectFit
                                            visible: status === Image.Ready
                                        }

                                        Text {
                                            visible: !bigIco.visible
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "󰖯"
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: root.s(42)
                                            color: ThemeBackend.sapphire
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: itemTile.modelData.title
                                            elide: Text.ElideRight
                                            maximumLineCount: 2
                                            wrapMode: Text.Wrap
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: root.s(11)
                                            color: itemTile.isSelected ? ThemeBackend.text : ThemeBackend.subtext0
                                        }

                                        Item { Layout.fillHeight: true }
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
