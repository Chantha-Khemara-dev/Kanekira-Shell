import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../"

Scope {
    id: root

    property bool isOpen: false
    property string dialogTitle: "Confirm Action"
    property string dialogMessage: "Unsaved changes may be lost."
    property string dialogIcon: "󰀨"
    property color accentColor: ThemeBackend.red
    property var pendingCommand: []

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    function openConfirm(title, message, icon, cmdArray, accent) {
        root.dialogTitle = title || "Confirm Action";
        root.dialogMessage = message || "Unsaved changes may be lost.";
        root.dialogIcon = icon || "󰀨";
        root.pendingCommand = Array.isArray(cmdArray) ? cmdArray : [];
        root.accentColor = accent || ThemeBackend.red;
        root.isOpen = true;
    }

    function close() {
        root.isOpen = false;
        root.pendingCommand = [];
    }

    function confirm() {
        let cmd = root.pendingCommand;
        root.close();
        if (cmd && cmd.length > 0) {
            Quickshell.execDetached(cmd);
        }
    }

    function askPower(action) {
        let a = String(action || "").toLowerCase();
        if (a === "reboot") {
            openConfirm("Restart?", "Unsaved work in open applications may be lost.", "󰜉", ["systemctl", "reboot"], ThemeBackend.peach);
        } else if (a === "poweroff" || a === "shutdown") {
            openConfirm("Shut Down?", "Power off your computer now?", "󰐥", ["systemctl", "poweroff"], ThemeBackend.red);
        } else if (a === "logout") {
            openConfirm("Log Out?", "End your session and return to login?", "󰍃", ["bash", "-c", "if [ -n \"${NIRI_SOCKET:-}\" ] || pgrep -x niri >/dev/null 2>&1; then niri msg action quit --skip-confirmation; elif [ -n \"${HYPRLAND_INSTANCE_SIGNATURE:-}\" ] || pgrep -x Hyprland >/dev/null 2>&1; then export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; hyprctl dispatch 'hl.dsp.exit()' >/dev/null 2>&1 || hyprctl dispatch exit >/dev/null 2>&1; else loginctl terminate-session \"$XDG_SESSION_ID\"; fi"], ThemeBackend.yellow);
        } else if (a === "hibernate") {
            openConfirm("Hibernate?", "Save session to disk and power off?", "󰒲", ["systemctl", "hibernate"], ThemeBackend.mauve);
        }
    }

    function askCloseActiveWindow() {
        openConfirm("Close Window?", "The active window will close. Unsaved changes may be lost.", "󰅖", ["bash", "-c", "export HYPRLAND_INSTANCE_SIGNATURE=\"${HYPRLAND_INSTANCE_SIGNATURE:-$(ls -1t /run/user/$(id -u)/hypr/ 2>/dev/null | head -n1)}\"; hyprctl dispatch 'hl.dsp.window.close()' >/dev/null 2>&1 || hyprctl dispatch killactive >/dev/null 2>&1"], ThemeBackend.red);
    }

    IpcHandler {
        target: "closeConfirm"
        function power(action: string): void { root.askPower(action); }
        function closeWindow(): void { root.askCloseActiveWindow(); }
        function close(): void { root.close(); }
    }

    Loader {
        active: root.isOpen
        sourceComponent: PanelWindow {
            WlrLayershell.namespace: "qs-closeconfirm"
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
                color: Qt.rgba(0, 0, 0, 0.45)
                focus: true

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                Keys.onEscapePressed: root.close()
                Keys.onReturnPressed: root.confirm()
                Keys.onEnterPressed: root.confirm()

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(root.s(320), parent.width - root.s(40))
                    height: alertCol.implicitHeight + root.s(40)
                    radius: root.s(22)
                    color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
                    border.width: 1
                    border.color: Qt.rgba(1, 1, 1, 0.12)

                    MouseArea { anchors.fill: parent; onClicked: function(m) { m.accepted = true; } }

                    ColumnLayout {
                        id: alertCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: root.s(22)
                        anchors.rightMargin: root.s(22)
                        spacing: 0

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: root.s(54)
                            height: root.s(54)
                            radius: root.s(27)
                            color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
                            border.width: 1
                            border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.35)

                            Text {
                                anchors.centerIn: parent
                                text: root.dialogIcon
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(24)
                                color: root.accentColor
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: root.s(14)
                            horizontalAlignment: Text.AlignHCenter
                            text: root.dialogTitle
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(16)
                            font.weight: Font.DemiBold
                            color: ThemeBackend.text
                            wrapMode: Text.Wrap
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: root.s(6)
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            text: root.dialogMessage
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                            color: ThemeBackend.subtext0
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: root.s(18)
                            spacing: root.s(8)

                            Rectangle {
                                Layout.fillWidth: true
                                height: root.s(36)
                                radius: root.s(18)
                                color: cancelMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)

                                Text {
                                    anchors.centerIn: parent
                                    text: "Cancel"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12)
                                    font.weight: Font.Medium
                                    color: ThemeBackend.text
                                }

                                MouseArea {
                                    id: cancelMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.close()
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                height: root.s(36)
                                radius: root.s(18)
                                color: confirmMa.containsMouse
                                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 1.0)
                                    : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.85)

                                Text {
                                    anchors.centerIn: parent
                                    text: "Confirm"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12)
                                    font.weight: Font.DemiBold
                                    color: ThemeBackend.crust
                                }

                                MouseArea {
                                    id: confirmMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.confirm()
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
