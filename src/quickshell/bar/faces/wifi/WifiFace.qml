import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Networking
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("wifi")

    property string wifiStyle: String(readSetting("wifiStyle", "wifi.style", "button"))
    readonly property bool isBrutalStyle: wifiStyle === "brutal"
    property bool showIcon: Boolean(readSetting("wifiShowIcon", "wifi.showIcon", true))
    property bool showName: Boolean(readSetting("wifiShowName", "wifi.showName", true))

    pillStyle: wifiStyle
    pillSourceComponent: isBrutalStyle
        ? (root.isVertical ? sideBrutalComponent : topBrutalComponent)
        : (root.isVertical ? sideButtonComponent : topButtonComponent)

    readonly property bool isDesktop: !SystemInfo.hasBatSupply
    property string ethStatus: "Ethernet"
    property string wifiStatus: isPreview ? "Enabled" : "Off"
    property string wifiIcon: isPreview ? "󰤨" : "󰤮"
    property string wifiSsid: isPreview ? "Home-WiFi" : ""
    property bool isWifiOn: isPreview ? true : Networking.wifiEnabled
    property bool showEthernet: !isPreview && (ethStatus === "Connected" || (isDesktop && !isWifiOn))
    readonly property var wifiPill: pillLoader.item

    property var ethDevice: null
    property var wifiDevice: null

    Component.onCompleted: {
        findDevices();
        updateNetworkData();
    }

    Connections {
        target: module || null
        function onModuleActiveChanged() {
            if (!module || module.moduleActive) {
                root.findDevices();
                root.updateNetworkData();
            }
        }
    }

    function isEthDevice(dev) {
        return !!dev && dev.type === DeviceType.Wired;
    }

    function isWifiDevice(dev) {
        return !!dev && dev.type === DeviceType.Wifi;
    }

    function findDevices() {
        if (!Networking || !Networking.devices) return;
        let devs = Networking.devices.values || Networking.devices;
        let count = devs.length !== undefined ? devs.length : (devs.count !== undefined ? devs.count : 0);
        let bestEth = null;
        let bestRank = -1;
        let wifi = null;
        for (let i = 0; i < count; i++) {
            let d = devs[i] !== undefined ? devs[i] : (devs.get ? devs.get(i) : null);
            if (!d) continue;
            if (isEthDevice(d)) {
                let rank = d.connected ? 2 : (d.hasLink ? 1 : 0);
                if (rank > bestRank) {
                    bestEth = d;
                    bestRank = rank;
                }
            } else if (!wifi && isWifiDevice(d)) {
                wifi = d;
            }
        }
        if (root.wifiDevice !== wifi) root.wifiDevice = wifi;
        if (root.ethDevice !== bestEth) root.ethDevice = bestEth;
    }

    function getWifiNetworksList() {
        if (!wifiDevice || !wifiDevice.networks) return [];
        let nets = wifiDevice.networks.values || wifiDevice.networks;
        let list = [];
        let count = nets.length !== undefined ? nets.length : (nets.count !== undefined ? nets.count : 0);
        for (let i = 0; i < count; i++) {
            let n = nets[i] !== undefined ? nets[i] : (nets.get ? nets.get(i) : null);
            if (n) list.push(n);
        }
        return list;
    }

    function updateNetworkData() {
        findDevices();

        let isWifiEnabled = Networking.wifiEnabled;
        wifiStatus = isWifiEnabled ? "Enabled" : "Off";

        if (ethDevice) {
            if (ethDevice.connected) {
                ethStatus = "Connected";
            } else if (ethDevice.hasLink) {
                ethStatus = "Disconnected";
            } else {
                ethStatus = "Ethernet";
            }
        } else {
            ethStatus = "Ethernet";
        }

        if (!isWifiEnabled) {
            wifiSsid = "";
            wifiIcon = "󰤮";
            return;
        }

        let connectedNet = null;
        let netList = getWifiNetworksList();
        for (let i = 0; i < netList.length; i++) {
            let n = netList[i];
            if (n && n.connected) {
                connectedNet = n;
                break;
            }
        }

        if (connectedNet) {
            wifiSsid = connectedNet.name || connectedNet.ssid || "";
            let sig = connectedNet.signalStrength !== undefined ? Math.round(connectedNet.signalStrength * (connectedNet.signalStrength <= 1 ? 100 : 1)) : 100;
            if (sig >= 80) wifiIcon = "󰤨";
            else if (sig >= 60) wifiIcon = "󰤥";
            else if (sig >= 40) wifiIcon = "󰤢";
            else if (sig >= 20) wifiIcon = "󰤟";
            else wifiIcon = "󰤯";
        } else {
            wifiSsid = "";
            wifiIcon = "󰤯";
        }
    }

    Item {
        visible: false

        Connections {
            target: Networking
            ignoreUnknownSignals: true
            function onWifiEnabledChanged() { root.updateNetworkData(); }
            function onDevicesChanged() {
                root.findDevices();
                root.updateNetworkData();
            }
        }

        Connections {
            target: Networking.devices || null
            ignoreUnknownSignals: true
            function onObjectInsertedPost(object, index) {
                root.findDevices();
                root.updateNetworkData();
            }
            function onObjectRemovedPost(object, index) {
                root.findDevices();
                root.updateNetworkData();
            }
            function onCountChanged() {
                root.findDevices();
                root.updateNetworkData();
            }
        }

        Connections {
            target: root.ethDevice || null
            ignoreUnknownSignals: true
            function onConnectedChanged() { root.updateNetworkData(); }
            function onStateChanged() { root.updateNetworkData(); }
            function onHasLinkChanged() { root.updateNetworkData(); }
        }

        Connections {
            target: root.wifiDevice || null
            ignoreUnknownSignals: true
            function onConnectedChanged() { root.updateNetworkData(); }
            function onStateChanged() { root.updateNetworkData(); }
            function onNetworksChanged() { root.updateNetworkData(); }
        }

        Connections {
            target: (root.wifiDevice && root.wifiDevice.networks) ? root.wifiDevice.networks : null
            ignoreUnknownSignals: true
            function onObjectInsertedPost(object, index) { root.updateNetworkData(); }
            function onObjectRemovedPost(object, index) { root.updateNetworkData(); }
            function onCountChanged() { root.updateNetworkData(); }
        }

        Repeater {
            id: netDeviceRepeater
            model: Networking.devices
            Item {
                property var device: modelData
                Component.onCompleted: {
                    if (device && device.type === DeviceType.Wired) {
                        root.findDevices();
                    } else if (device && device.type === DeviceType.Wifi) {
                        root.wifiDevice = device;
                    }
                    root.updateNetworkData();
                }
                Connections {
                    target: device || null
                    ignoreUnknownSignals: true
                    function onStateChanged() { root.updateNetworkData(); }
                    function onConnectedChanged() { root.updateNetworkData(); }
                    function onHasLinkChanged() { root.updateNetworkData(); }
                }
            }
        }

        Repeater {
            id: wifiNetworkRepeater
            model: root.wifiDevice ? root.wifiDevice.networks : null
            Item {
                property var network: modelData
                Component.onCompleted: root.updateNetworkData()
                Connections {
                    target: network || null
                    ignoreUnknownSignals: true
                    function onSignalStrengthChanged() { root.updateNetworkData(); }
                    function onStateChanged() { root.updateNetworkData(); }
                    function onConnectedChanged() { root.updateNetworkData(); }
                    function onNameChanged() { root.updateNetworkData(); }
                    function onSsidChanged() { root.updateNetworkData(); }
                }
            }
        }
    }

    property string effectiveIcon: root.showEthernet ? "󰈀" : root.wifiIcon
    property string effectiveName: root.showEthernet ? root.ethStatus : ((root.isWifiOn ? (root.wifiSsid !== "" ? root.wifiSsid : "On") : "Off"))
    readonly property bool isActive: root.showEthernet ? (root.ethStatus === "Connected") : root.isWifiOn

    onTextClicked: root.togglePanel("network", "wifi")

    Item {
        visible: root.showIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.effectiveIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.moduleAccent, 1.15) : (root.isActive ? root.moduleAccent : ThemeBackend.subtext0)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: root.showName
        text: root.isVertical ? (root.effectiveName.length > 6 ? (root.effectiveName.substring(0, 5) + "…") : root.effectiveName) : root.effectiveName
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: wifiPill
            property bool initAnimTrigger: root.showLayout
            property bool isActive: root.isActive

            height: s(root.isCompact ? 28 : 30)
            maxWidth: s(root.isCompact ? 156 : 160)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? root.effectiveIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.showName ? root.effectiveName : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.festiveFill(isActive ? ThemeBackend.stepSurface(root.moduleAccent, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface0, root.isCompact ? 1.18 : 1.0), isActive)
            textColor: isActive ? ThemeBackend.onColor(accentColor) : ThemeBackend.text

            property real targetWidth: (root.showIcon || root.showName) ? implicitWidth : 0
            width: targetWidth
            Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: wifiPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("network", "wifi")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: wifiPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: wifiPill.isHoveredOrHighlighted
                    active: wifiPill.isActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 11
                    bulbColor: Festive.blue
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        ClickButton {
            id: wifiSide
            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showName) ? s(root.isCompact ? 28 : 30) : 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: 0
            buttonIcon: root.showIcon ? root.effectiveIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: (!root.showIcon && root.showName) ? (root.effectiveName.length > 3 ? root.effectiveName.substring(0, 3) : root.effectiveName) : ""
            textFontSize: s(root.isCompact ? 9 : 10)
            accentColor: root.festiveFill(root.isActive ? ThemeBackend.stepSurface(root.moduleAccent, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface0, root.isCompact ? 1.18 : 1.0), root.isActive)
            textColor: root.isActive ? ThemeBackend.onColor(accentColor) : ThemeBackend.text
            onClicked: root.togglePanel("network", "wifi")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: wifiSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: wifiSide.isHoveredOrHighlighted
                    active: wifiSide.isActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 11
                    bulbColor: Festive.blue
                }
            }
        }
    }

    // Neo-Brutalism style (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalWifiPill
            property bool initAnimTrigger: root.showLayout
            property bool isActive: root.isActive
            readonly property bool isHoveredOrHighlighted: brutalMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real hPad: s(root.isCompact ? 8 : 10)
            readonly property real maxTotalWidth: s(root.isCompact ? 156 : 164)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color baseFill: isActive ? root.moduleAccent : "#fdf6ee"
            readonly property color plateFill: brutalMouse.containsMouse ? Qt.lighter(baseFill, 1.05) : baseFill
            readonly property color fgColor: isActive ? ThemeBackend.onColor(baseFill) : inkColor

            TextMetrics {
                id: brutalIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isCompact ? 13 : 14)
                text: root.showIcon ? root.effectiveIcon : ""
            }

            TextMetrics {
                id: brutalNameMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: root.showName ? root.effectiveName : ""
            }

            readonly property real iconW: root.showIcon ? Math.ceil(brutalIconMetrics.advanceWidth) : 0
            readonly property real textW: root.showName ? Math.ceil(brutalNameMetrics.advanceWidth) : 0
            readonly property real contentGap: (root.showIcon && root.showName) ? s(6) : 0
            readonly property real rawPlateW: (root.showIcon || root.showName)
                ? (hPad * 2 + iconW + contentGap + textW)
                : 0
            readonly property real clampedPlateW: Math.min(maxTotalWidth - extraSpace, rawPlateW)

            height: s(root.isCompact ? 28 : 30)
            implicitHeight: height
            implicitWidth: clampedPlateW > 0 ? (clampedPlateW + extraSpace) : 0
            width: implicitWidth
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalMouse.containsMouse ? 0 : liftSpace)

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalWifiPill.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                visible: brutalWifiPill.plateW > 0
                x: brutalWifiPill.liftSpace + brutalWifiPill.shadowOffset
                y: brutalWifiPill.liftSpace + brutalWifiPill.shadowOffset
                width: brutalWifiPill.plateW
                height: brutalWifiPill.plateH
                radius: brutalWifiPill.cornerRadius
                color: brutalWifiPill.inkColor
            }

            // Main Neo-Brutal button plate
            Rectangle {
                id: brutalPlate
                visible: brutalWifiPill.plateW > 0
                x: brutalWifiPill.plateShift
                y: brutalWifiPill.plateShift
                width: brutalWifiPill.plateW
                height: brutalWifiPill.plateH
                radius: brutalWifiPill.cornerRadius
                color: brutalWifiPill.plateFill
                border.width: brutalWifiPill.borderSize
                border.color: brutalWifiPill.inkColor

                Behavior on x { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: brutalWifiPill.hPad
                    anchors.rightMargin: brutalWifiPill.hPad
                    spacing: brutalWifiPill.contentGap

                    Text {
                        visible: root.showIcon
                        Layout.alignment: Qt.AlignVCenter
                        text: root.effectiveIcon
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 13 : 14)
                        color: brutalWifiPill.fgColor
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    Text {
                        visible: root.showName
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: root.effectiveName
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        elide: Text.ElideRight
                        color: brutalWifiPill.fgColor
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }
                }
            }

            MouseArea {
                id: brutalMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("network", "wifi")
            }
        }
    }

    // Neo-Brutalism style (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalWifiSide
            property bool isActive: root.isActive
            readonly property bool isHoveredOrHighlighted: brutalSideMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color baseFill: isActive ? root.moduleAccent : "#fdf6ee"
            readonly property color plateFill: brutalSideMouse.containsMouse ? Qt.lighter(baseFill, 1.05) : baseFill
            readonly property color fgColor: isActive ? ThemeBackend.onColor(baseFill) : inkColor

            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showName) ? s(root.isCompact ? 28 : 30) : 0
            implicitWidth: width
            implicitHeight: height

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalSideMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalSideMouse.containsMouse ? 0 : liftSpace)

            Rectangle {
                visible: brutalWifiSide.plateH > 0
                x: brutalWifiSide.liftSpace + brutalWifiSide.shadowOffset
                y: brutalWifiSide.liftSpace + brutalWifiSide.shadowOffset
                width: brutalWifiSide.plateW
                height: brutalWifiSide.plateH
                radius: brutalWifiSide.cornerRadius
                color: brutalWifiSide.inkColor
            }

            Rectangle {
                visible: brutalWifiSide.plateH > 0
                x: brutalWifiSide.plateShift
                y: brutalWifiSide.plateShift
                width: brutalWifiSide.plateW
                height: brutalWifiSide.plateH
                radius: brutalWifiSide.cornerRadius
                color: brutalWifiSide.plateFill
                border.width: brutalWifiSide.borderSize
                border.color: brutalWifiSide.inkColor

                Behavior on x { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }

                Text {
                    anchors.centerIn: parent
                    text: root.showIcon
                        ? root.effectiveIcon
                        : (root.effectiveName.length > 3 ? root.effectiveName.substring(0, 3) : root.effectiveName)
                    font.family: root.showIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                    font.pixelSize: root.showIcon ? s(root.isCompact ? 13 : 14) : s(root.isCompact ? 8.5 : 9.5)
                    font.weight: root.showIcon ? Font.Normal : Font.Black
                    color: brutalWifiSide.fgColor
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
            }

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("network", "wifi")
            }
        }
    }
}