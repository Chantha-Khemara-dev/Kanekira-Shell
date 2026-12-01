import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property bool isOpen: false
    property string pendingActionId: ""
    property int focusIndex: 0
    property bool keyboardNav: false
    property string clockTime: ""
    property string clockDate: ""

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    function updateClock() {
        let now = new Date();
        root.clockTime = Qt.formatTime(now, "HH:mm");
        root.clockDate = Qt.formatDate(now, "dddd, d MMMM");
    }

    function open() {
        root.pendingActionId = "";
        root.focusIndex = 0;
        root.keyboardNav = false;
        root.updateClock();
        root.isOpen = true;
    }

    function close() {
        root.pendingActionId = "";
        root.isOpen = false;
    }

    function toggle() {
        if (root.isOpen) root.close();
        else root.open();
    }

    function executeAction(actionId) {
        root.close();
        if (actionId === "lock") {
            Quickshell.execDetached(["serpantinum", "lock"]);
        } else if (actionId === "suspend") {
            Quickshell.execDetached(["systemctl", "suspend"]);
        } else if (actionId === "reboot") {
            Quickshell.execDetached(["systemctl", "reboot"]);
        } else if (actionId === "poweroff") {
            Quickshell.execDetached(["systemctl", "poweroff"]);
        } else if (actionId === "logout") {
            Quickshell.execDetached(["bash", "-c", "if [ -n \"${NIRI_SOCKET:-}\" ] || pgrep -x niri >/dev/null 2>&1; then niri msg action quit --skip-confirmation; elif [ -n \"${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] || pgrep -x Hyprland >/dev/null 2>&1; then export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1 || hyprctl dispatch exit >/dev/null 2>&1; else loginctl terminate-session \"$XDG_SESSION_ID\"; fi"]);
        }
    }

    function trigger(idx) {
        if (idx < 0 || idx >= root.actions.length) return;
        let act = root.actions[idx];
        root.focusIndex = idx;
        if (act.confirm && root.pendingActionId !== act.id) {
            root.pendingActionId = act.id;
            pendingTimer.restart();
            return;
        }
        root.executeAction(act.id);
    }

    Timer {
        id: pendingTimer
        interval: 5000
        onTriggered: root.pendingActionId = ""
    }

    Timer {
        interval: 1000
        running: root.isOpen
        repeat: true
        onTriggered: root.updateClock()
    }

    readonly property var actions: [
        { id: "suspend",  key: "S", icon: "󰤄", label: "Sleep",     confirm: false },
        { id: "reboot",   key: "R", icon: "󰜉", label: "Restart",   confirm: true  },
        { id: "poweroff", key: "P", icon: "󰐥", label: "Shut Down", confirm: true  },
        { id: "lock",     key: "L", icon: "󰌾", label: "Lock",      confirm: false },
        { id: "logout",   key: "E", icon: "󰍃", label: "Log Out",   confirm: true  }
    ]

    IpcHandler {
        target: "session"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }

    Loader {
        active: root.isOpen
        sourceComponent: PanelWindow {
            WlrLayershell.namespace: "qs-session"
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
                color: Qt.rgba(0.04, 0.05, 0.07, 0.80)
                focus: true

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (root.pendingActionId !== "") root.pendingActionId = "";
                        else root.close();
                    }
                }

                Keys.onPressed: function(event) {
                    let count = root.actions.length;
                    if (event.key === Qt.Key_Escape) {
                        if (root.pendingActionId !== "") root.pendingActionId = "";
                        else root.close();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                        root.keyboardNav = true;
                        root.pendingActionId = "";
                        root.focusIndex = (root.focusIndex + 1) % count;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                        root.keyboardNav = true;
                        root.pendingActionId = "";
                        root.focusIndex = (root.focusIndex + count - 1) % count;
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        root.keyboardNav = true;
                        root.trigger(root.focusIndex);
                        event.accepted = true;
                    } else if (event.key === Qt.Key_S) { root.trigger(0); event.accepted = true; }
                    else if (event.key === Qt.Key_R) { root.trigger(1); event.accepted = true; }
                    else if (event.key === Qt.Key_P) { root.trigger(2); event.accepted = true; }
                    else if (event.key === Qt.Key_L) { root.trigger(3); event.accepted = true; }
                    else if (event.key === Qt.Key_E) { root.trigger(4); event.accepted = true; }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 0

                    // Big Iris Clock
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.clockTime
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(72)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.text
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: root.s(2)
                        text: root.clockDate
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(15)
                        color: Qt.alpha(ThemeBackend.text, 0.65)
                    }

                    // Iris Circular Disc Row
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: root.s(42)
                        spacing: root.s(30)

                        Repeater {
                            model: root.actions
                            delegate: Item {
                                id: actItem
                                required property var modelData
                                required property int index
                                readonly property bool armed: root.pendingActionId === modelData.id
                                readonly property bool focused: root.keyboardNav && root.focusIndex === index

                                width: root.s(76)
                                height: disc.height + lbl.anchors.topMargin + lbl.height

                                Rectangle {
                                    id: disc
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width
                                    height: width
                                    radius: width / 2
                                    color: actItem.armed
                                        ? ThemeBackend.red
                                        : (actMa.containsMouse || actItem.focused
                                            ? Qt.rgba(1, 1, 1, 0.20)
                                            : Qt.rgba(1, 1, 1, 0.10))
                                    border.width: 1
                                    border.color: actItem.armed
                                        ? ThemeBackend.red
                                        : (actMa.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.10))
                                    scale: actMa.pressed ? 0.92 : (actMa.containsMouse ? 1.05 : 1.0)

                                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 140 } }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: parent.width + root.s(8)
                                        height: width
                                        radius: width / 2
                                        color: "transparent"
                                        border.width: 2
                                        border.color: actItem.armed ? ThemeBackend.red : ThemeBackend.mauve
                                        visible: actItem.focused
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: actItem.modelData.icon
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(28)
                                        color: actItem.armed ? ThemeBackend.crust : ThemeBackend.text
                                    }
                                }

                                Text {
                                    id: lbl
                                    anchors.top: disc.bottom
                                    anchors.topMargin: root.s(10)
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: actItem.armed ? "Confirm" : actItem.modelData.label
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12)
                                    font.weight: Font.Medium
                                    color: actItem.armed ? ThemeBackend.red : Qt.alpha(ThemeBackend.text, 0.90)
                                }

                                MouseArea {
                                    id: actMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: root.keyboardNav = false
                                    onClicked: function(m) {
                                        m.accepted = true;
                                        root.trigger(actItem.index);
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: root.s(28)
                        text: {
                            if (root.pendingActionId !== "") {
                                let act = root.actions.find(a => a.id === root.pendingActionId);
                                return act ? ("Press " + act.label + " again to continue") : "Click again to confirm";
                            }
                            return "Press S / R / P / L / E or ESC to cancel";
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        color: root.pendingActionId !== "" ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.48)
                    }
                }
            }
        }
    }
}
