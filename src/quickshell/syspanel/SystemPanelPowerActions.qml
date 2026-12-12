import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../"
import "../reusables"

RowLayout {
    id: root
    required property var panel
    property var container: null

    Layout.fillWidth: true
    Layout.fillHeight: true
    spacing: panel.s(6)

    Repeater {
        model: ListModel {
            ListElement { cmd: "lock";      label: "Lock";      icon: ""; weight: 1.0; tone: "blue" }
            ListElement { cmd: "sleep";     label: "Sleep";     icon: "󰤄"; weight: 1.0; tone: "teal" }
            ListElement { cmd: "hibernate"; label: "Hibernate"; icon: "󰋊"; weight: 1.5; tone: "mauve" }
            ListElement { cmd: "reboot";    label: "Reboot";    icon: "󰑓"; weight: 2.5; tone: "peach" }
            ListElement { cmd: "poweroff";  label: "Shutdown";  icon: ""; weight: 3.5; tone: "red" }
        }

        delegate: Rectangle {
            id: actionCapsule
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: panel.cardRadius
            clip: !capsuleGlass.active

            readonly property bool isHibernate: cmd === "hibernate"
            readonly property bool isDisabled: isHibernate && !panel.canHibernate
            readonly property color accentTone: {
                if (tone === "red") return ThemeBackend.red;
                if (tone === "peach") return ThemeBackend.peach;
                if (tone === "mauve") return ThemeBackend.mauve;
                if (tone === "teal") return ThemeBackend.teal;
                return ThemeBackend.blue;
            }

            property bool showError: false
            property int chargingSoundHandle: -1

            opacity: panel.introActions
            transform: [
                Translate { id: shakeTranslate; x: 0 },
                Translate { x: (panel.isLeftAnchored ? -panel.rowSlideDistance : panel.rowSlideDistance) * (1.0 - panel.introActions) }
            ]

            color: capsuleGlass.active
                ? "transparent"
                : Qt.alpha(
                    (actionMa.containsMouse && !isDisabled) ? ThemeBackend.surface2 : ThemeBackend.surface1,
                    Math.max(0.90, ThemeBackend.elementOpacity)
                )
            border.width: 1
            border.color: isDisabled
                ? ThemeBackend.subtleBorder(0.05)
                : ((actionMa.containsMouse || actionCapsule.fillLevel > 0.01)
                    ? Qt.alpha(accentTone, 0.55)
                    : Qt.alpha(accentTone, 0.22))

            GlassFill {
                id: capsuleGlass
                anchors.fill: parent
                radius: parent.radius
                tintColor: (actionMa.containsMouse && !isDisabled) ? ThemeBackend.surface2 : ThemeBackend.surface1
                tintAmount: 0.32
                press: (actionMa.pressed && !isDisabled) ? 0.6 + 0.4 * actionCapsule.fillLevel : ((actionMa.containsMouse && !isDisabled) ? 0.25 : 0)
                pulse: Math.min(1, actionCapsule.flashOpacity * 2.5)
                Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
            }
            Behavior on color {
                enabled: panel.visible
                ColorAnimation { duration: 200 }
            }
            Behavior on border.color {
                enabled: panel.visible
                ColorAnimation { duration: 180 }
            }

            scale: (actionMa.pressed && !isDisabled) ? (0.97 - (0.01 * weight)) : ((actionMa.containsMouse && !isDisabled) ? 1.02 : 1.0)
            Behavior on scale {
                enabled: panel.visible
                NumberAnimation { duration: 320; easing.type: Easing.OutQuart }
            }

            property real fillLevel: 0.0
            property bool triggered: false
            property real flashOpacity: 0.0

            Connections {
                target: panel
                function onVisibleChanged() {
                    if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                        actionCapsule.chargingSoundHandle = -1;
                    }
                    actionCapsule.fillLevel = 0.0;
                    actionCapsule.triggered = false;
                    actionCapsule.flashOpacity = 0.0;
                    fillAnim.stop();
                    drainAnim.stop();
                }
            }

            SequentialAnimation {
                id: shakeAnim
                NumberAnimation { target: shakeTranslate; property: "x"; to: -panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: -panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: panel.s(3); duration: 50 }
                NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 50 }
                onStarted: actionCapsule.showError = true
                onStopped: actionCapsule.showError = false
            }

            function triggerError() {
                shakeAnim.stop();
                shakeAnim.start();
            }

            FluidWave {
                id: actionWaveCanvas
                anchors.fill: parent
                visible: panel.visible && actionCapsule.fillLevel > 0.001 && !capsuleGlass.active

                property real wavePhase: 0.0
                NumberAnimation on wavePhase {
                    running: panel.visible && actionCapsule.fillLevel > 0.0 && actionCapsule.fillLevel < 1.0
                    loops: Animation.Infinite
                    from: 0; to: Math.PI * 2; duration: 800
                }

                radius: actionCapsule.radius
                fillLevel: actionCapsule.fillLevel
                waveAmp: actionCapsule.fillLevel < 0.99 ? (panel.s(10) * Math.sin(actionCapsule.fillLevel * Math.PI)) : 0
                phase: wavePhase
                vertical: 1.0
                color1: actionCapsule.accentTone
                color2: actionCapsule.accentTone
            }

            LiquidFill {
                anchors.centerIn: parent
                width: parent.height
                height: parent.width
                rotation: -90
                radius: actionCapsule.radius
                fillLevel: actionCapsule.fillLevel
                waveAmp: actionWaveCanvas.waveAmp
                phase: actionWaveCanvas.wavePhase
                color1: Qt.lighter(actionCapsule.accentTone, 1.1)
                color2: actionCapsule.accentTone
                bodyAlpha: 0.45
                visible: capsuleGlass.active && actionCapsule.fillLevel > 0.001
                property real lift: (actionCapsule.fillLevel > 0.001 && actionCapsule.fillLevel < 0.999) ? 1.0 : 0.0
                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                scale: 1.0 + 0.06 * lift
            }

            Loader {
                anchors.fill: parent
                active: Festive.onFor("syspanel")
                sourceComponent: Component {
                    SystemPanelPowerChristmasDecor {
                        panel: root.panel
                        cornerRadius: actionCapsule.radius
                        hovered: actionMa.containsMouse
                        disabled: actionCapsule.isDisabled
                        danger: tone === "red"
                        fillLevel: actionCapsule.fillLevel
                        glassActive: capsuleGlass.active
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: actionCapsule.radius
                color: "#ffffff"
                opacity: actionCapsule.flashOpacity
                visible: !capsuleGlass.active
                PropertyAnimation on opacity { id: cardFlashAnim; to: 0; duration: 500; easing.type: Easing.OutExpo }
            }

            Rectangle {
                anchors.fill: parent
                color: ThemeBackend.red
                opacity: actionCapsule.showError ? 0.18 : 0.0
                radius: actionCapsule.radius
                Behavior on opacity {
                    enabled: panel.visible
                    NumberAnimation { duration: 250 }
                }
                z: 4
            }

            // Accent icon badge + label
            ColumnLayout {
                id: baseContent
                anchors.centerIn: parent
                width: parent.width - panel.s(6)
                spacing: panel.s(7)

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: panel.s(36)
                    height: panel.s(36)
                    radius: panel.s(11)
                    color: isDisabled
                        ? ThemeBackend.subtleFill(0.05)
                        : Qt.alpha(actionCapsule.accentTone, actionMa.containsMouse ? 0.26 : 0.16)
                    Behavior on color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: panel.s(18)
                        color: isDisabled ? ThemeBackend.overlay0 : actionCapsule.accentTone
                        text: icon
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: label
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: panel.s(10.5)
                    color: isDisabled
                        ? ThemeBackend.overlay0
                        : (actionMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext1)
                    elide: Text.ElideRight
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
            }

            // Contrast overlay while holding the button
            Item {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: actionCapsule.height * actionCapsule.fillLevel
                clip: true

                ColumnLayout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: baseContent.y - (actionCapsule.height - parent.height)
                    width: baseContent.width
                    spacing: panel.s(7)

                    Rectangle {
                        Layout.alignment: Qt.AlignHCenter
                        width: panel.s(36)
                        height: panel.s(36)
                        radius: panel.s(11)
                        color: capsuleGlass.active ? ThemeBackend.subtleFill(0.18) : Qt.alpha(ThemeBackend.onColor(actionCapsule.accentTone), 0.22)

                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: panel.s(18)
                            color: capsuleGlass.active ? ThemeBackend.text : ThemeBackend.onColor(actionCapsule.accentTone)
                            text: icon
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: label
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: panel.s(10.5)
                        color: capsuleGlass.active ? ThemeBackend.text : ThemeBackend.onColor(actionCapsule.accentTone)
                        elide: Text.ElideRight
                    }
                }
            }

            MouseArea {
                id: actionMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: isDisabled ? Qt.ForbiddenCursor : (actionCapsule.triggered ? Qt.ArrowCursor : Qt.PointingHandCursor)

                onPressed: {
                    if (isDisabled) {
                        actionCapsule.triggerError();
                        Quickshell.execDetached([
                            "serpantinum-core", "notify",
                            "--app", I18n.t("syspanel.actions.system_name"),
                            "--urgency", "normal",
                            "--icon", "dialog-warning",
                            "--",
                            I18n.t("syspanel.actions.hibernate_error_title"),
                            I18n.t("syspanel.actions.hibernate_error_body")
                        ]);
                    } else if (!actionCapsule.triggered) {
                        if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                            Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                            actionCapsule.chargingSoundHandle = -1;
                        }
                        if (typeof Sounds !== "undefined") {
                            actionCapsule.chargingSoundHandle = Sounds.playUntilStopped("reusables/fillbutton/charge_loop.wav", 0.6, false);
                        }
                        drainAnim.stop();
                        fillAnim.start();
                    }
                }
                onReleased: {
                    if (!isDisabled && !actionCapsule.triggered && actionCapsule.fillLevel < 1.0) {
                        if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                            Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                            actionCapsule.chargingSoundHandle = -1;
                        }
                        fillAnim.stop();
                        drainAnim.start();
                    }
                }
                onCanceled: {
                    if (!isDisabled && !actionCapsule.triggered) {
                        if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                            Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                            actionCapsule.chargingSoundHandle = -1;
                        }
                        fillAnim.stop();
                        drainAnim.start();
                    }
                }
            }

            NumberAnimation {
                id: fillAnim
                target: actionCapsule
                property: "fillLevel"
                to: 1.0
                duration: (550 * weight) * (1.0 - actionCapsule.fillLevel)
                easing.type: Easing.InSine
                onFinished: {
                    actionCapsule.triggered = true;
                    actionCapsule.flashOpacity = 0.6;
                    if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                        actionCapsule.chargingSoundHandle = -1;
                    }
                    if (typeof Sounds !== "undefined") {
                        Sounds.playSfx("reusables/fillbutton/button.wav");
                    }
                    cardFlashAnim.start();
                    drainAnim.start();
                    panel.closeAnim.start();
                    exitTimer.start();
                }
            }

            NumberAnimation {
                id: drainAnim
                target: actionCapsule
                property: "fillLevel"
                to: 0.0
                duration: 1500 * actionCapsule.fillLevel
                easing.type: Easing.OutQuad
            }

            Timer {
                id: exitTimer
                interval: 500
                onTriggered: {
                    if (actionCapsule.chargingSoundHandle !== -1 && typeof Sounds !== "undefined") {
                        Sounds.stopSfx(actionCapsule.chargingSoundHandle);
                        actionCapsule.chargingSoundHandle = -1;
                    }
                    let scriptPath = cmd === "lock"
                        ? Caching.serpantinumDir + "/scripts/lock.sh"
                        : Caching.serpantinumDir + "/scripts/system/" + (cmd === "sleep" ? "suspend.sh" : cmd + ".sh");
                    Quickshell.execDetached(["bash", scriptPath]);

                    actionCapsule.fillLevel = 0.0;
                    actionCapsule.triggered = false;
                }
            }
        }
    }
}
