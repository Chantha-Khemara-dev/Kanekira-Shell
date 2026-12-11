import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: powerWin

    screen: ClavisPowerController.screen

    WlrLayershell.namespace: "clavis-power-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property bool isOpen: ClavisPowerController.isVisible
    readonly property bool brutalUi: ThemeBackend.brutalUi
    visible: powerWin.isOpen || backdrop.opacity > 0.01

    mask: Region {
        item: powerWin.isOpen ? backdrop : null
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    Shortcut {
        sequence: "Escape"
        enabled: powerWin.isOpen
        onActivated: ClavisPowerController.hide()
    }

    IpcHandler {
        target: "clavisPower"
        function toggle(): void { ClavisPowerController.toggle(); }
        function open(): void { ClavisPowerController.show(); }
        function close(): void { ClavisPowerController.hide(); }
    }

    component PowerActionBtn: ColumnLayout {
        id: btn
        required property string iconText
        required property string labelText
        required property color accentColor
        signal triggered()

        spacing: powerWin.s(8)

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: powerWin.s(64)
            height: powerWin.s(64)
            radius: btnMouse.containsMouse ? powerWin.s(20) : powerWin.s(32)
            color: powerWin.brutalUi
                ? (btnMouse.containsMouse ? btn.accentColor : ThemeBackend.brutalCreamAlt)
                : (btnMouse.containsMouse
                ? Qt.rgba(btn.accentColor.r, btn.accentColor.g, btn.accentColor.b, 0.28)
                : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65))
            border.width: powerWin.brutalUi ? ThemeBackend.brutalBorderWidth : 1
            border.color: powerWin.brutalUi ? ThemeBackend.brutalInk : (btnMouse.containsMouse
                ? btn.accentColor
                : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.12))
            scale: btnMouse.pressed ? 0.92 : (btnMouse.containsMouse ? 1.06 : 1.0)

            Behavior on radius { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            Behavior on color { ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                text: btn.iconText
                color: powerWin.brutalUi ? (btnMouse.containsMouse ? (((0.2126 * btn.accentColor.r + 0.7152 * btn.accentColor.g + 0.0722 * btn.accentColor.b) > 0.45) ? ThemeBackend.brutalInk : ThemeBackend.brutalCream) : ThemeBackend.brutalInk) : (btnMouse.containsMouse ? btn.accentColor : ThemeBackend.text)
                font.family: ThemeBackend.iconFont
                font.pixelSize: powerWin.s(24)
            }

            MouseArea {
                id: btnMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: btn.triggered()
            }
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: btn.labelText
            color: powerWin.brutalUi ? (btnMouse.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (btnMouse.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)
            font.family: ThemeBackend.fontFamily
            font.pixelSize: powerWin.s(11)
            font.bold: true
        }
    }

    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: powerWin.brutalUi ? "transparent" : Qt.rgba(0, 0, 0, 0.45)
        opacity: powerWin.isOpen ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            onClicked: ClavisPowerController.hide()
        }

        Rectangle {
            visible: powerWin.brutalUi
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: powerWin.s(5)
            anchors.verticalCenterOffset: powerWin.s(5)
            width: actionRow.implicitWidth + powerWin.s(48)
            height: actionRow.implicitHeight + powerWin.s(44)
            radius: powerWin.s(28)
            color: ThemeBackend.brutalInk
        }

        Rectangle {
            anchors.centerIn: parent
            width: actionRow.implicitWidth + powerWin.s(48)
            height: actionRow.implicitHeight + powerWin.s(44)
            radius: powerWin.s(28)
            color: powerWin.brutalUi ? ThemeBackend.brutalCream : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.95)
            border.width: powerWin.brutalUi ? ThemeBackend.brutalBorderWidth : 1
            border.color: powerWin.brutalUi ? ThemeBackend.brutalInk : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)
            scale: powerWin.isOpen ? 1.0 : 0.9
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 0.5 } }

            // Absorb clicks inside the card
            MouseArea { anchors.fill: parent }

            RowLayout {
                id: actionRow
                anchors.centerIn: parent
                spacing: powerWin.s(18)

                PowerActionBtn {
                    iconText: "󰌾"
                    labelText: "Lock"
                    accentColor: ThemeBackend.mauve
                    onTriggered: {
                        ClavisPowerController.hide();
                        Quickshell.execDetached(["bash", "-c", "loginctl lock-session"]);
                    }
                }

                PowerActionBtn {
                    iconText: "󰤄"
                    labelText: "Sleep"
                    accentColor: ThemeBackend.sapphire
                    onTriggered: {
                        ClavisPowerController.hide();
                        Quickshell.execDetached(["systemctl", "suspend"]);
                    }
                }

                PowerActionBtn {
                    iconText: "󰍃"
                    labelText: "Logout"
                    accentColor: ThemeBackend.peach
                    onTriggered: {
                        ClavisPowerController.hide();
                        Quickshell.execDetached(["bash", "-c", "niri msg action quit --skip-confirmation 2>/dev/null || hyprctl dispatch exit 2>/dev/null || loginctl terminate-user \"$USER\""]);
                    }
                }

                PowerActionBtn {
                    iconText: "󰜉"
                    labelText: "Reboot"
                    accentColor: ThemeBackend.yellow
                    onTriggered: {
                        ClavisPowerController.hide();
                        Quickshell.execDetached(["systemctl", "reboot"]);
                    }
                }

                PowerActionBtn {
                    iconText: "󰐥"
                    labelText: "Shutdown"
                    accentColor: ThemeBackend.red
                    onTriggered: {
                        ClavisPowerController.hide();
                        Quickshell.execDetached(["systemctl", "poweroff"]);
                    }
                }
            }
        }
    }
}
