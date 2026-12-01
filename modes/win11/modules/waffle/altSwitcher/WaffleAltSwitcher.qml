pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import qs
import qs.modules.common
import qs.modules.waffle.state

Scope {
    id: root

    property bool isOpen: false
    property bool isLoading: false
    property var windows: []
    property int selectedIndex: 0

    onIsOpenChanged: {
        WaffleState.altSwitcherOpen = isOpen
    }

    function openSwitcher(step) {
        let delta = (step === undefined) ? 1 : step
        if (root.isOpen) {
            if (root.windows.length > 0) {
                root.selectedIndex = (root.selectedIndex + delta + root.windows.length) % root.windows.length
            }
            return
        }
        root.refreshWindows(delta)
        root.isOpen = true
    }

    function next() { root.openSwitcher(1) }
    function prev() { root.openSwitcher(-1) }
    function toggle() { if (root.isOpen) root.closeSwitcher(); else root.openSwitcher(1) }
    function closeSwitcher() { root.isOpen = false }

    function confirmSelection() {
        if (root.windows.length > 0 && root.selectedIndex >= 0 && root.selectedIndex < root.windows.length) {
            let winObj = root.windows[root.selectedIndex]
            if (winObj && winObj.address) {
                Quickshell.execDetached([
                    "bash", "-c",
                    "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; " +
                    "hyprctl dispatch 'hl.dsp.focus({ window = \"address:" + winObj.address + "\" })' >/dev/null 2>&1 || " +
                    "hyprctl dispatch focuswindow address:" + winObj.address + " >/dev/null 2>&1"
                ])
            }
        }
        root.closeSwitcher()
    }

    function refreshWindows(initialStep) {
        root.isLoading = true
        clientsProc.pendingStep = initialStep || 1
        if (clientsProc.running) clientsProc.running = false
        clientsProc.buf = ""
        clientsProc.running = true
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
            onRead: d => { clientsProc.buf += d }
        }
        onExited: (code) => {
            try {
                let list = JSON.parse(clientsProc.buf || "[]")
                if (!Array.isArray(list)) list = []
                let filtered = list.filter(c => c && c.workspace && c.workspace.id > 0 && c.workspace.id !== 99)
                filtered.sort((a, b) => Number(a.focusHistoryID || 999) - Number(b.focusHistoryID || 999))
                root.windows = filtered.map(c => ({
                    address: String(c.address || ""),
                    title: String(c.title || c.class || "Window"),
                    appClass: String(c.class || "App"),
                    wsName: String(c.workspace.name || c.workspace.id || "")
                }))
                if (root.windows.length > 1) {
                    root.selectedIndex = (clientsProc.pendingStep >= 0) ? 1 : (root.windows.length - 1)
                } else {
                    root.selectedIndex = 0
                }
            } catch (e) {
                root.windows = []
                root.selectedIndex = 0
            }
            root.isLoading = false
        }
    }

    IpcHandler {
        target: "waffleAltSwitcher"
        function open(): void { root.openSwitcher(1) }
        function close(): void { root.closeSwitcher() }
        function toggle(): void { root.toggle() }
        function next(): void { root.next() }
        function previous(): void { root.prev() }
        function prev(): void { root.prev() }
    }

    Loader {
        active: root.isOpen
        onActiveChanged: if (!active) Qt.callLater(gc)

        sourceComponent: PanelWindow {
            id: switcherWin
            screen: GlobalStates.focusedScreen ?? GlobalStates.primaryScreen ?? Quickshell.screens[0]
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
                _shown = true
                card.forceActiveFocus()
            })

            readonly property color colCrust: Appearance.m3colors.m3surfaceContainerLowest
            readonly property color colSurface: Appearance.m3colors.m3surfaceContainerLow
            readonly property color colAccent: Appearance.m3colors.m3primary
            readonly property color colText: Appearance.m3colors.m3onSurface
            readonly property color colSubtext: Appearance.m3colors.m3onSurfaceVariant
            readonly property string fontMain: Appearance.font.family.main || "Segoe UI"

            readonly property real tileWidth: 220
            readonly property real tileSpacing: 12
            readonly property real pad: 16
            readonly property real contentW: root.windows.length === 0
                ? 240
                : (root.windows.length * tileWidth + Math.max(0, root.windows.length - 1) * tileSpacing)

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0.02, 0.03, 0.04, switcherWin._ready ? 0.42 : 0.0)
                Behavior on color { ColorAnimation { duration: 130 } }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.closeSwitcher()
                }

                Rectangle {
                    id: card
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 64, switcherWin.contentW + switcherWin.pad * 2)
                    height: 196
                    radius: 22
                    color: Qt.rgba(switcherWin.colCrust.r, switcherWin.colCrust.g, switcherWin.colCrust.b, 0.80)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.14)
                    focus: true

                    opacity: switcherWin._ready ? 1.0 : 0.0
                    scale: switcherWin._ready ? 1.0 : 0.94
                    Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    MouseArea { anchors.fill: parent; onClicked: function(m) { m.accepted = true } }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            root.closeSwitcher()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                            root.confirmSelection()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                            root.next()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                            root.prev()
                            event.accepted = true
                        }
                    }

                    Keys.onReleased: function(event) {
                        if (event.key === Qt.Key_Alt || event.key === Qt.Key_Meta) {
                            root.confirmSelection()
                            event.accepted = true
                        }
                    }

                    Flickable {
                        id: flick
                        anchors.fill: parent
                        anchors.margins: switcherWin.pad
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
                            scrollAnim.stop()
                            let maxScroll = Math.max(0, flick.contentWidth - flick.width)
                            if (maxScroll <= 1) {
                                flick.contentX = 0
                                return
                            }
                            let step = switcherWin.tileWidth + switcherWin.tileSpacing
                            let target = root.selectedIndex * step - (flick.width - switcherWin.tileWidth) / 2
                            target = Math.max(0, Math.min(maxScroll, target))
                            if (immediate || root.isLoading || !switcherWin._ready) {
                                flick.contentX = target
                            } else {
                                scrollAnim.to = target
                                scrollAnim.restart()
                            }
                        }

                        onWidthChanged: syncScroll(true)
                        onContentWidthChanged: syncScroll(true)
                        onContentXChanged: {
                            if (flick.contentWidth <= flick.width + 1 && flick.contentX !== 0) {
                                scrollAnim.stop()
                                flick.contentX = 0
                            }
                        }

                        Connections {
                            target: root
                            function onSelectedIndexChanged() { flick.syncScroll(false) }
                            function onWindowsChanged() { Qt.callLater(() => flick.syncScroll(true)) }
                            function onIsLoadingChanged() { if (!root.isLoading) Qt.callLater(() => flick.syncScroll(true)) }
                        }

                        Text {
                            visible: !root.isLoading && root.windows.length === 0
                            anchors.centerIn: parent
                            text: "No open windows"
                            font.family: switcherWin.fontMain
                            font.pixelSize: 13
                            color: switcherWin.colSubtext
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
                                    radius: 15
                                    color: isSelected
                                        ? Qt.rgba(switcherWin.colAccent.r, switcherWin.colAccent.g, switcherWin.colAccent.b, 0.18)
                                        : Qt.rgba(switcherWin.colSurface.r, switcherWin.colSurface.g, switcherWin.colSurface.b, 0.55)
                                    border.width: isSelected ? 2 : 1
                                    border.color: isSelected ? switcherWin.colAccent : Qt.rgba(1, 1, 1, 0.10)
                                    scale: isSelected ? 1.0 : 0.97

                                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: root.selectedIndex = itemTile.index
                                        onClicked: root.confirmSelection()
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 10
                                        spacing: 8

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6

                                            Image {
                                                Layout.preferredWidth: 16
                                                Layout.preferredHeight: 16
                                                source: itemTile.modelData.appClass ? Quickshell.iconPath(itemTile.modelData.appClass.toLowerCase(), true) : ""
                                                fillMode: Image.PreserveAspectFit
                                                visible: status === Image.Ready
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: itemTile.modelData.appClass
                                                elide: Text.ElideRight
                                                font.family: switcherWin.fontMain
                                                font.pixelSize: 11
                                                font.bold: true
                                                color: itemTile.isSelected ? switcherWin.colText : switcherWin.colSubtext
                                            }

                                            Rectangle {
                                                implicitWidth: wsTxt.implicitWidth + 10
                                                implicitHeight: 18
                                                radius: 9
                                                color: itemTile.isSelected
                                                    ? Qt.rgba(switcherWin.colAccent.r, switcherWin.colAccent.g, switcherWin.colAccent.b, 0.25)
                                                    : Qt.rgba(1, 1, 1, 0.08)
                                                Text {
                                                    id: wsTxt
                                                    anchors.centerIn: parent
                                                    text: "WS " + itemTile.modelData.wsName
                                                    font.family: switcherWin.fontMain
                                                    font.pixelSize: 9
                                                    font.bold: true
                                                    color: itemTile.isSelected ? switcherWin.colAccent : switcherWin.colSubtext
                                                }
                                            }
                                        }

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 10
                                            color: Qt.rgba(0.05, 0.06, 0.08, 0.72)
                                            border.width: 1
                                            border.color: Qt.rgba(1, 1, 1, 0.07)

                                            ColumnLayout {
                                                anchors.fill: parent
                                                anchors.margins: 8
                                                spacing: 6

                                                Item { Layout.fillHeight: true }

                                                Image {
                                                    id: bigIco
                                                    Layout.alignment: Qt.AlignHCenter
                                                    Layout.preferredWidth: 42
                                                    Layout.preferredHeight: 42
                                                    source: itemTile.modelData.appClass ? Quickshell.iconPath(itemTile.modelData.appClass.toLowerCase(), true) : ""
                                                    fillMode: Image.PreserveAspectFit
                                                    visible: status === Image.Ready
                                                }

                                                Text {
                                                    visible: !bigIco.visible
                                                    Layout.alignment: Qt.AlignHCenter
                                                    text: "󰖯"
                                                    font.family: switcherWin.fontMain
                                                    font.pixelSize: 34
                                                    color: switcherWin.colAccent
                                                }

                                                Text {
                                                    Layout.fillWidth: true
                                                    horizontalAlignment: Text.AlignHCenter
                                                    text: itemTile.modelData.title
                                                    elide: Text.ElideRight
                                                    font.family: switcherWin.fontMain
                                                    font.pixelSize: 10
                                                    color: itemTile.isSelected ? switcherWin.colText : switcherWin.colSubtext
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
    }
}
