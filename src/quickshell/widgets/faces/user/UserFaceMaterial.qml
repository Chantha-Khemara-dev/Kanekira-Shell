import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true
    LayoutMirroring.enabled: I18n.rtl
    LayoutMirroring.childrenInherit: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 190
    property real minHeight: 100
    property real maxWidth: 500
    property real maxHeight: 360
    property real minAspect: 0.8
    property real maxAspect: 3.2
    property bool isRound: false
    readonly property bool christmasRunning: Festive.onFor("widgets") && root.visible

    // Per-widget Liquid Glass: when the enclosing widget host forces liquid
    // on, this face's opaque panel must yield so the host glass shows on the
    // item (same pattern as UserFace). Without a host it follows the theme.
    property var _wHost: null
    readonly property bool hostLiquidForced: _wHost && _wHost.liquidOverride === 1
    // Look tab plate/Corners overrides from host (Background cards).
    readonly property real widgetCornerRadius: (_wHost && _wHost.widgetCornerRadius !== undefined && _wHost.widgetCornerRadius !== null) ? Number(_wHost.widgetCornerRadius) : -1
    readonly property real hostBlur: (_wHost && _wHost.widgetBlurOverride !== undefined && _wHost.widgetBlurOverride !== null) ? Number(_wHost.widgetBlurOverride) : -1
    readonly property real hostGlass: (_wHost && _wHost.widgetGlassOverride !== undefined && _wHost.widgetGlassOverride !== null) ? Number(_wHost.widgetGlassOverride) : -1
    readonly property bool plateNone: root.hostBlur === 0 && root.hostGlass === 0 && root._wHost && root._wHost.liquidOverride === 0
    readonly property color effPlateColor: (root.hostGlass > 0 && !(root.hostBlur > 0)) ? ThemeBackend.mauve : ThemeBackend.base
    readonly property real effPlateAlpha: {
        let a = root.surfaceOpacity;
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

    readonly property real k: Math.max(0.6, Math.min(1.6, Math.min(root.width / Scaler.s(250), root.height / Scaler.s(124))))
    function u(v) { return Scaler.s(v) * root.k; }

    readonly property real avatarSize: u(44)
    readonly property real pad: u(12)
    readonly property real buttonSize: u(32)
    readonly property real buttonRadius: ThemeBackend.borderRadius > 0 ? Math.min(ThemeBackend.borderRadius, u(10)) : u(10)

    readonly property string identity: SystemInfo.username + (SystemInfo.hostname !== "" ? "@" + SystemInfo.hostname : "")
    property string uptime: SystemInfo.uptime
    readonly property string weatherDesc: {
        let d = Weather.data;
        if (!d) return "";
        if (d.forecast && d.forecast[0] && d.forecast[0].desc) return d.forecast[0].desc;
        return d.desc ? d.desc : "";
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: {
            let txt = text();
            if (!txt) return;
            let sec = Math.floor(parseFloat(txt.trim().split(/\s+/)[0]));
            if (isNaN(sec)) return;
            let d = Math.floor(sec / 86400);
            let h = Math.floor((sec % 86400) / 3600);
            let m = Math.floor((sec % 3600) / 60);
            let res = "";
            if (d > 0) res += d + "d ";
            if (h > 0 || d > 0) res += h + "h ";
            res += m + "m";
            root.uptime = res;
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: uptimeFile.reload()
    }


    Rectangle {
        id: panel
        anchors.fill: parent
        radius: root.widgetCornerRadius >= 0 ? root.widgetCornerRadius : (ThemeBackend.clampedBorderRadius)
        color: root.hostLiquidForced || root.plateNone ? "transparent" : Qt.alpha(root.effPlateColor, root.effPlateAlpha)

        Item {
            id: hero
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: actions.top
            anchors.bottomMargin: root.pad

            Rectangle {
                id: heroMask
                anchors.fill: parent
                topLeftRadius: panel.radius
                topRightRadius: panel.radius
                visible: false
                layer.enabled: true
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: heroMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(ThemeBackend.mauve, 0.16)
                    visible: !Festive.onFor("widgets")
                }

                Loader {
                    active: Festive.onFor("widgets")
                    anchors.fill: parent
                    sourceComponent: Rectangle {
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.16) }
                            GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.14) }
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    Component.onCompleted: setSource(Qt.resolvedUrl("../../../notifications/styles/MaterialDecor.qml"), { card: decorCard })
                }

                Loader {
                    active: Festive.onFor("widgets")
                    anchors.fill: parent
                    sourceComponent: WidgetSnowDrift {
                        u: root.k
                        running: root.christmasRunning
                        seed: 839
                        minFaceSize: 60
                    }
                }
            }

            HoverHandler {
                id: heroHover
            }

            QtObject {
                id: decorCard
                property color accentColor: Festive.onFor("widgets") ? Festive.green : ThemeBackend.mauve
                property real contentTopPad: 0
                property bool showIcon: false
                property bool decorActive: root.visible
                property bool isHovered: heroHover.hovered
                function s(v) { return root.u(v); }
            }

            Item {
                id: avatar
                anchors.left: parent.left
                anchors.leftMargin: root.pad
                anchors.verticalCenter: parent.verticalCenter
                width: root.avatarSize
                height: root.avatarSize

                ImageBox {
                    anchors.fill: parent
                    size: width
                    cornerRadius: width / 2
                    imageRadius: width / 2
                    source: SystemInfo.avatarPath !== "" ? "file://" + SystemInfo.avatarPath : ""
                    backgroundColor: SystemInfo.avatarPath === "" ? ThemeBackend.surface1 : "transparent"
                    borderColor: Festive.onFor("widgets") ? Qt.alpha(Festive.gold, 0.8) : Qt.alpha(ThemeBackend.text, 0.18)
                    borderWidth: Festive.onFor("widgets") ? Math.max(1.5, root.u(2)) : 1

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.u(24)
                        color: ThemeBackend.text
                        visible: SystemInfo.avatarPath === ""
                    }
                }
            }

            ColumnLayout {
                anchors.left: avatar.right
                anchors.leftMargin: root.u(12)
                anchors.right: parent.right
                anchors.rightMargin: root.u(44)
                anchors.verticalCenter: parent.verticalCenter
                spacing: root.u(1)

                Text {
                    Layout.fillWidth: true
                    text: root.identity
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(13)
                    font.weight: Font.Medium
                }

                Text {
                    Layout.fillWidth: true
                    visible: root.uptime !== ""
                    text: I18n.t("widgets.user.uptime", { time: root.uptime })
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.u(10)
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: root.u(2)
                    visible: Weather.isReady && root.weatherDesc !== ""
                    spacing: root.u(6)

                    Text {
                        text: Weather.currentIcon
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(13)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "• " + root.weatherDesc + (Weather.currentTemp !== "" ? ", " + Weather.currentTempFormatted : "")
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignLeft
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.u(12)
                    }
                }
            }
        }

        RowLayout {
            id: actions
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.pad
            height: root.buttonSize
            spacing: root.u(8)

            ClickButton {
                Layout.fillWidth: true
                Layout.fillHeight: true
                cornerRadius: root.buttonRadius
                horizontalPadding: root.u(14)
                buttonIcon: ""
                iconFontSize: root.u(13)
                buttonText: I18n.t("widgets.user.lock", "Lock")
                textFontSize: root.u(13)
                accentColor: Qt.tint(ThemeBackend.text, Qt.alpha(Festive.onFor("widgets") ? Festive.red : ThemeBackend.mauve, Festive.onFor("widgets") ? 0.2 : 0.12))
                textColor: ThemeBackend.onColor(accentColor)
                onClicked: Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/lock.sh"])
            }

            IconButton {
                Layout.preferredWidth: root.buttonSize
                Layout.preferredHeight: root.buttonSize
                size: root.buttonSize
                cornerRadius: root.buttonRadius
                buttonIcon: ""
                iconFontSize: root.u(14)
                accentColor: ThemeBackend.surface1
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                onClicked: ShellRouter.toggle("settings")
            }

            FillButton {
                Layout.preferredWidth: root.buttonSize
                Layout.preferredHeight: root.buttonSize
                horizontalPadding: 0
                cornerRadius: root.buttonRadius
                buttonIcon: "󰑓"
                buttonText: ""
                iconFontSize: root.u(14)
                accentColor: Festive.onFor("widgets") ? Festive.gold : ThemeBackend.blue
                baseColor: ThemeBackend.surface1
                hoverColor: powerButton.hoverColor
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                filledTextColor: ThemeBackend.onColor(accentColor)
                fillDuration: 1375
                autoResetTimeout: 450

                onTriggered: rebootTimer.restart()

                Timer {
                    id: rebootTimer
                    interval: 450
                    repeat: false
                    onTriggered: Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/system/reboot.sh"])
                }
            }

            FillButton {
                id: powerButton
                Layout.preferredWidth: root.buttonSize
                Layout.preferredHeight: root.buttonSize
                horizontalPadding: 0
                cornerRadius: root.buttonRadius
                buttonIcon: "\uf011"
                buttonText: ""
                iconFontSize: root.u(14)
                accentColor: Festive.onFor("widgets") ? Festive.red : ThemeBackend.red
                baseColor: ThemeBackend.surface1
                hoverColor: ThemeBackend.surface2 !== undefined ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.surface1, 1.12)
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                filledTextColor: ThemeBackend.onColor(accentColor)
                fillDuration: 2000
                autoResetTimeout: 450

                onTriggered: poweroffTimer.restart()

                Timer {
                    id: poweroffTimer
                    interval: 450
                    repeat: false
                    onTriggered: Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/system/poweroff.sh"])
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
            cardRadius: panel.radius
        }
    }

    Loader {
        active: Festive.onFor("widgets")
        x: avatar.x
        y: avatar.y
        width: avatar.width
        height: avatar.height
        z: 30
        sourceComponent: Item {
            enabled: false
            SantaHat {
                u: Math.max(0.6, Math.min(parent.width, parent.height) / 50)
                swaying: root.christmasRunning
                baseRotation: I18n.rtl ? 16 : -16
                felt: Festive.red
                x: I18n.rtl ? parent.width - width * 0.82 - parent.width * 0.12 : -width * 0.18 + parent.width * 0.12
                y: -height * 0.5
            }
        }
    }
}
