import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent


    property var _wHost: null
    readonly property bool hostLiquidForced: _wHost && _wHost.liquidOverride === 1
    // Look tab plate/Corners overrides from host (Background cards).
    readonly property real widgetCornerRadius: (_wHost && _wHost.widgetCornerRadius !== undefined && _wHost.widgetCornerRadius !== null) ? Number(_wHost.widgetCornerRadius) : -1
    readonly property real hostBlur: (_wHost && _wHost.widgetBlurOverride !== undefined && _wHost.widgetBlurOverride !== null) ? Number(_wHost.widgetBlurOverride) : -1
    readonly property real hostGlass: (_wHost && _wHost.widgetGlassOverride !== undefined && _wHost.widgetGlassOverride !== null) ? Number(_wHost.widgetGlassOverride) : -1
    readonly property bool plateNone: root.hostBlur === 0 && root.hostGlass === 0 && root._wHost && root._wHost.liquidOverride === 0
    readonly property color effPlateColor: (root.hostGlass > 0 && !(root.hostBlur > 0)) ? ThemeBackend.mauve : ThemeBackend.surface0
    readonly property real effPlateAlpha: {
        let a = ThemeBackend.elementOpacity;
        if (root.hostGlass > 0) a = Math.max(0.10, Math.min(a, 0.58) * (1 - (root.hostGlass / 100) * 0.55));
        else if (root.hostBlur > 0) a = a * (1 - (root.hostBlur / 100) * 0.45);
        return a;
    }
    function _resolveWidgetHost() {
        var a = root.parent;
        var d = 0;
        while (a && d < 64) {
            if (a.isWidgetLiquidHost === true) { _wHost = a; return; }
            a = a.parent; d++;
        }
        _wHost = null;
    }
    Timer { interval: 1; running: true; repeat: false; onTriggered: root._resolveWidgetHost() }
    onParentChanged: root._resolveWidgetHost()
    clip: true

    property bool previewMode: false

    property real minWidth: 220
    property real minHeight: 130
    property real maxWidth: 500
    property real maxHeight: 300
    property real minAspect: 1.2
    property real maxAspect: 2.8
    property bool isRound: false
    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    Rectangle {
        id: cardBg
        anchors.fill: parent
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)
        radius: root.widgetCornerRadius >= 0 ? root.widgetCornerRadius : (ThemeBackend.clampedBorderRadius)
        clip: true

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            z: 0
            sourceComponent: Rectangle {
                radius: cardBg.radius
                enabled: false
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.07) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Scaler.s(10)
            spacing: Scaler.s(8)

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Scaler.s(10)

                Item {
                    Layout.preferredWidth: Scaler.s(70)
                    Layout.preferredHeight: Scaler.s(70)

                    ImageBox {
                        id: avatarBox
                        anchors.fill: parent
                        size: Scaler.s(70)
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(12)) : Scaler.s(12)
                        imageRadius: cornerRadius
                        source: SystemInfo.avatarPath !== "" ? "file://" + SystemInfo.avatarPath : ""
                        backgroundColor: SystemInfo.avatarPath === "" ? ThemeBackend.surface1 : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: ""
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: Scaler.s(30)
                            color: ThemeBackend.text
                            visible: SystemInfo.avatarPath === ""
                        }
                    }

                    Loader {
                        active: Festive.onFor("widgets")
                        anchors.fill: parent
                        z: 10
                        sourceComponent: Item {
                            enabled: false
                            SantaHat {
                                u: Math.max(0.7, Math.min(parent.width, parent.height) / 64)
                                swaying: root.christmasRunning
                                baseRotation: I18n.rtl ? 16 : -16
                                felt: Festive.red
                                x: I18n.rtl ? parent.width - width * 0.82 - parent.width * 0.12 : -width * 0.18 + parent.width * 0.12
                                y: -height * 0.45
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: Scaler.s(6)

                    ClickButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Scaler.s(32)
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(8)) : Scaler.s(8)
                        horizontalPadding: Scaler.s(10)
                        contentAlignment: Qt.AlignLeft
                        buttonIcon: ""
                        iconFontSize: Scaler.s(15)
                        buttonText: SystemInfo.username !== "" ? SystemInfo.username : "User"
                        textFontSize: Scaler.s(12)
                        accentColor: ThemeBackend.surface1
                        bgOpacity: root.hostLiquidForced ? 0.4 : ThemeBackend.elementOpacity
                        textColor: ThemeBackend.text
                        onClicked: Quickshell.execDetached(["bash", "-c", Caching.serpantinumDir + "/scripts/qs_manager.sh toggle settings"])
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Scaler.s(32)

                        Loader {
                            active: Festive.onFor("widgets")
                            anchors.fill: parent
                            z: -1
                            sourceComponent: WidgetControlGlow {
                                glowColor: Festive.gold
                                activeGlow: false
                                running: root.christmasRunning
                            }
                        }

                        ClickButton {
                            anchors.fill: parent
                            cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(8)) : Scaler.s(8)
                            horizontalPadding: Scaler.s(10)
                            contentAlignment: Qt.AlignLeft
                            buttonIcon: ""
                            iconFontSize: Scaler.s(15)
                            buttonText: "Lock"
                            textFontSize: Scaler.s(12)
                            accentColor: Festive.onFor("widgets") ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.22)) : ThemeBackend.surface1
                            bgOpacity: root.hostLiquidForced ? 0.4 : ThemeBackend.elementOpacity
                            textColor: Festive.onFor("widgets") ? Festive.gold : ThemeBackend.mauve

                            onClicked: {
                                Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/lock.sh"]);
                            }
                        }

                        Loader {
                            active: Festive.onFor("widgets")
                            anchors.fill: parent
                            z: 10
                            sourceComponent: WidgetControlOver {
                                detailKind: "holly"
                                mirrored: I18n.rtl
                                seed: 617
                                running: root.christmasRunning
                                accentColor: Festive.red
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: Scaler.s(36)
                spacing: Scaler.s(6)

                Repeater {
                    model: [
                        { cmd: "sleep", icon: "󰒲", weight: 1.0, color: ThemeBackend.blue },
                        { cmd: "reboot", icon: "󰑓", weight: 2.0, color: ThemeBackend.peach },
                        { cmd: "poweroff", icon: "", weight: 3.0, color: ThemeBackend.red }
                    ]

                    delegate: FillButton {
                        id: actionCapsule
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        horizontalPadding: 0
                        cornerRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, Scaler.s(8)) : Scaler.s(8)
                        buttonIcon: modelData.icon
                        buttonText: ""
                        iconFontSize: Scaler.s(16)
                        accentColor: Festive.onFor("widgets")
                            ? (modelData.cmd === "sleep" ? Festive.blue : (modelData.cmd === "reboot" ? Festive.gold : Festive.red))
                            : modelData.color
                        baseColor: ThemeBackend.surface1
                        hoverColor: ThemeBackend.surface2 !== undefined ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.surface1, 1.12)
                        bgOpacity: root.hostLiquidForced ? 0.4 : ThemeBackend.elementOpacity
                        textColor: ThemeBackend.text
                        filledTextColor: ThemeBackend.crust
                        fillDuration: modelData.cmd === "poweroff" ? 2000 : (modelData.cmd === "sleep" ? 1100 : Math.round(550 * modelData.weight))
                        autoResetTimeout: 450

                        onTriggered: exitTimer.restart()

                        Timer {
                            id: exitTimer
                            interval: 450
                            repeat: false
                            onTriggered: {
                                let cmd = actionCapsule.modelData.cmd;
                                let scriptPath = Caching.serpantinumDir + "/scripts/system/" + (cmd === "sleep" ? "suspend.sh" : cmd + ".sh");
                                Quickshell.execDetached(["bash", scriptPath]);
                            }
                        }
                    }
                }
            }
        }

        Loader {
            active: Festive.onFor("widgets")
            anchors.fill: parent
            z: 20
            sourceComponent: UserChristmasDecor {
                running: root.christmasRunning
                cardRadius: cardBg.radius
            }
        }
    }
}
