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
                    // Niri windows JSON
                    list.sort((a, b) => (b.is_focused ? 1 : 0) - (a.is_focused ? 1 : 0));
                    root.windows = list.map(c => ({
                        niriId: String(c.id || ""),
                        address: "",
                        title: String(c.title || c.app_id || "Window"),
                        appClass: String(c.app_id || "App"),
                        displayApp: cleanApp(c.app_id),
                        wsName: String(c.ws_idx !== undefined ? c.ws_idx : (c.workspace_id || ""))
                    }));
                } else {
                    let filtered = list.filter(c => c && c.workspace && c.workspace.id > 0 && c.workspace.id !== 99);
                    filtered.sort((a, b) => Number(a.focusHistoryID || 999) - Number(b.focusHistoryID || 999));
                    root.windows = filtered.map(c => ({
                        niriId: "",
                        address: String(c.address || ""),
                        title: String(c.title || c.class || "Window"),
                        appClass: String(c.class || "App"),
                        displayApp: cleanApp(c.class),
                        wsName: String(c.workspace.name || c.workspace.id || "")
                    }));
                }
                if (root.windows.length > 1) {
                    root.selectedIndex = (clientsProc.pendingStep >= 0) ? 1 : (root.windows.length - 1);
                } else {
                    root.selectedIndex = 0;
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

            readonly property real tileWidth: root.s(420)
            readonly property real tileHeight: root.s(290)
            readonly property real tileSpacing: root.s(18)
            readonly property real pad: root.s(22)
            readonly property real contentW: root.windows.length === 0
                ? root.s(300)
                : (root.windows.length * tileWidth + Math.max(0, root.windows.length - 1) * tileSpacing)

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.02, 0.03, 0.05, switcherWin._ready ? 0.45 : 0.0)
                Behavior on color { ColorAnimation { duration: 140 } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: Math.max(root.s(360), Math.min(parent.width - root.s(48), switcherWin.contentW + switcherWin.pad * 2))
                    height: switcherWin.tileHeight + root.s(76)
                    radius: root.s(24)
                    color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.84)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)
                    focus: true

                    opacity: switcherWin._ready ? 1.0 : 0.0
                    scale: switcherWin._ready ? 1.0 : 0.94
                    Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.05 } }

                    // Subtle top glass sheen
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 1
                        height: root.s(54)
                        radius: parent.radius - 1
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: function(m) { m.accepted = true; }
                        onWheel: function(wheel) {
                            let d = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
                            if (d > 0) root.prev();
                            else if (d < 0) root.next();
                            wheel.accepted = true;
                        }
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

                    // Header bar
                    RowLayout {
                        id: headerRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: switcherWin.pad + root.s(4)
                        anchors.rightMargin: switcherWin.pad + root.s(4)
                        anchors.topMargin: root.s(14)
                        height: root.s(24)
                        spacing: root.s(8)

                        Text {
                            text: "󰖯"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(15)
                            color: ThemeBackend.sapphire
                        }

                        Text {
                            text: "Windows"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            font.bold: true
                            color: ThemeBackend.text
                        }

                        Rectangle {
                            implicitWidth: countTxt.implicitWidth + root.s(12)
                            implicitHeight: root.s(18)
                            radius: root.s(9)
                            color: Qt.rgba(ThemeBackend.sapphire.r, ThemeBackend.sapphire.g, ThemeBackend.sapphire.b, 0.18)
                            Text {
                                id: countTxt
                                anchors.centerIn: parent
                                text: root.windows.length
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                font.bold: true
                                color: ThemeBackend.sapphire
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "Scroll · Click · Enter"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            color: Qt.rgba(ThemeBackend.subtext0.r, ThemeBackend.subtext0.g, ThemeBackend.subtext0.b, 0.65)
                        }
                    }

                    Flickable {
                        id: flick
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: headerRow.bottom
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: switcherWin.pad
                        anchors.rightMargin: switcherWin.pad
                        anchors.topMargin: root.s(10)
                        anchors.bottomMargin: switcherWin.pad
                        contentWidth: Math.max(width, rowList.width)
                        contentHeight: height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        NumberAnimation {
                            id: scrollAnim
                            target: flick
                            property: "contentX"
                            duration: 160
                            easing.type: Easing.OutCubic
                        }

                        function syncScroll(immediate) {
                            scrollAnim.stop();
                            let maxScroll = Math.max(0, flick.contentWidth - flick.width);
                            if (maxScroll <= 1) {
                                flick.contentX = 0;
                                return;
                            }
                            let step = switcherWin.tileWidth + switcherWin.tileSpacing;
                            let target = root.selectedIndex * step - (flick.width - switcherWin.tileWidth) / 2;
                            target = Math.max(0, Math.min(maxScroll, target));
                            if (immediate || root.isLoading || !switcherWin._ready) {
                                flick.contentX = target;
                            } else {
                                scrollAnim.to = target;
                                scrollAnim.restart();
                            }
                        }

                        onWidthChanged: syncScroll(true)
                        onContentWidthChanged: syncScroll(true)
                        onContentXChanged: {
                            if (flick.contentWidth <= flick.width + 1 && flick.contentX !== 0) {
                                scrollAnim.stop();
                                flick.contentX = 0;
                            }
                        }

                        Connections {
                            target: root
                            function onSelectedIndexChanged() { flick.syncScroll(false); }
                            function onWindowsChanged() { Qt.callLater(() => flick.syncScroll(true)); }
                            function onIsLoadingChanged() { if (!root.isLoading) Qt.callLater(() => flick.syncScroll(true)); }
                        }

                        Text {
                            visible: !root.isLoading && root.windows.length === 0
                            anchors.centerIn: parent
                            text: "No open windows"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(13)
                            color: ThemeBackend.subtext0
                        }

                        Row {
                            id: rowList
                            height: parent.height
                            x: Math.max(0, (flick.width - width) / 2)
                            spacing: switcherWin.tileSpacing
                            onWidthChanged: flick.syncScroll(true)

                            Repeater {
                                model: root.windows
                                delegate: Rectangle {
                                    id: itemTile
                                    required property var modelData
                                    required property int index
                                    readonly property bool isSelected: index === root.selectedIndex

                                    width: switcherWin.tileWidth
                                    height: rowList.height
                                    radius: root.s(16)
                                    color: isSelected
                                        ? Qt.rgba(ThemeBackend.sapphire.r, ThemeBackend.sapphire.g, ThemeBackend.sapphire.b, 0.16)
                                        : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.45)
                                    border.width: isSelected ? 2 : 1
                                    border.color: isSelected ? ThemeBackend.sapphire : Qt.rgba(1, 1, 1, 0.08)
                                    scale: isSelected ? 1.0 : 0.96

                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.selectedIndex = itemTile.index
                                        onClicked: {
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

                                        // Center Live Window Preview (with Icon fallback while loading)
                                        Rectangle {
                                            id: previewFrame
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: root.s(12)
                                            clip: true
                                            color: itemTile.isSelected
                                                ? Qt.rgba(ThemeBackend.sapphire.r, ThemeBackend.sapphire.g, ThemeBackend.sapphire.b, 0.08)
                                                : Qt.rgba(1, 1, 1, 0.03)
                                            border.width: 1
                                            border.color: itemTile.isSelected
                                                ? Qt.rgba(ThemeBackend.sapphire.r, ThemeBackend.sapphire.g, ThemeBackend.sapphire.b, 0.25)
                                                : Qt.rgba(1, 1, 1, 0.06)

                                            readonly property string shotPath: (itemTile.modelData.niriId && itemTile.modelData.niriId !== "")
                                                ? ((Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/serp-altshot-" + itemTile.modelData.niriId + ".png")
                                                : ""
                                            property int shotRev: 0

                                            Process {
                                                id: shotProc
                                                command: [
                                                    "/home/kanekira/.config/quickshell/serpantinum/src/scripts/niri-window-shot",
                                                    String(itemTile.modelData.niriId || ""),
                                                    previewFrame.shotPath,
                                                    "560"
                                                ]
                                                onExited: (code) => {
                                                    if (code === 0) previewFrame.shotRev++;
                                                }
                                            }

                                            Component.onCompleted: {
                                                if (shotPath !== "" && root.isOpen) shotProc.running = true;
                                            }

                                            Image {
                                                id: livePreviewImg
                                                anchors.fill: parent
                                                anchors.margins: root.s(2)
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: false
                                                smooth: true
                                                source: (previewFrame.shotRev > 0 && previewFrame.shotPath !== "") ? ("file://" + previewFrame.shotPath + "?rev=" + previewFrame.shotRev) : ""
                                                visible: status === Image.Ready
                                            }

                                            ColumnLayout {
                                                visible: !livePreviewImg.visible
                                                anchors.fill: parent
                                                anchors.margins: root.s(12)
                                                spacing: root.s(8)

                                                Item { Layout.fillHeight: true }

                                                Image {
                                                    id: bigIco
                                                    Layout.alignment: Qt.AlignHCenter
                                                    Layout.preferredWidth: root.s(54)
                                                    Layout.preferredHeight: root.s(54)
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

                                            // Subtle bottom title overlay when live preview is shown
                                            Rectangle {
                                                visible: livePreviewImg.visible
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.bottom: parent.bottom
                                                height: root.s(28)
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: "transparent" }
                                                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.72) }
                                                }
                                                Text {
                                                    anchors.left: parent.left
                                                    anchors.right: parent.right
                                                    anchors.bottom: parent.bottom
                                                    anchors.leftMargin: root.s(8)
                                                    anchors.rightMargin: root.s(8)
                                                    anchors.bottomMargin: root.s(5)
                                                    text: itemTile.modelData.title
                                                    elide: Text.ElideRight
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: root.s(10)
                                                    color: "#f4f6fb"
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
