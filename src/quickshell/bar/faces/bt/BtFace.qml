import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Bluetooth
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("bt")

    property string btStyle: String(readSetting("btStyle", "bt.style", "button"))
    readonly property bool isBrutalStyle: btStyle === "brutal"
    property bool showIcon: Boolean(readSetting("btShowIcon", "bt.showIcon", true))
    property bool showName: Boolean(readSetting("btShowName", "bt.showName", true))

    pillStyle: btStyle
    pillVisibleCondition: !isDesktop
    pillSourceComponent: isBrutalStyle
        ? (root.isVertical ? sideBrutalComponent : topBrutalComponent)
        : (root.isVertical ? sideButtonComponent : topButtonComponent)

    readonly property bool isDesktop: !SystemInfo.hasBatSupply
    property string btStatus: isPreview ? "On" : "Off"
    property string btIcon: isPreview ? "🎧" : "󰂲"
    property string btDevice: isPreview ? "Headphones" : "Off"
    property bool isBtOn: isPreview ? true : (btStatus.toLowerCase() === "enabled" || btStatus.toLowerCase() === "on")
    readonly property var btPill: pillLoader.item
    property bool isConnected: isPreview ? true : false

    Component.onCompleted: {
        updateBtData();
    }

    Connections {
        target: module || null
        function onModuleActiveChanged() {
            if (!module || module.moduleActive) {
                root.updateBtData();
            }
        }
    }

    function getBtDevicesList() {
        let adapter = Bluetooth.defaultAdapter;
        if (!adapter || !adapter.devices) return [];
        let devs = adapter.devices.values || adapter.devices;
        let list = [];
        let count = devs.length !== undefined ? devs.length : (devs.count !== undefined ? devs.count : 0);
        for (let i = 0; i < count; i++) {
            let d = devs[i] !== undefined ? devs[i] : (devs.get ? devs.get(i) : null);
            if (d) list.push(d);
        }
        return list;
    }

    function updateBtData() {
        let adapter = Bluetooth.defaultAdapter;
        let enabled = adapter ? adapter.enabled : false;

        if (!enabled) {
            btStatus = "Off";
            btIcon = "󰂲";
            btDevice = "Off";
            isConnected = false;
            return;
        }

        btStatus = "On";

        let connectedDev = null;
        let devList = getBtDevicesList();

        for (let i = 0; i < devList.length; i++) {
            let d = devList[i];
            if (d && d.connected) {
                connectedDev = d;
                break;
            }
        }

        if (connectedDev) {
            let name = connectedDev.name || connectedDev.deviceName || connectedDev.address || "";
            let iconType = connectedDev.icon || "";
            let typeLower = iconType.toLowerCase();
            let nameLower = name.toLowerCase();

            let icon = "󰂯";
            if (typeLower.indexOf("headset") !== -1 || typeLower.indexOf("headphone") !== -1 || nameLower.indexOf("headphone") !== -1 || nameLower.indexOf("buds") !== -1 || nameLower.indexOf("pods") !== -1) icon = "🎧";
            else if (typeLower.indexOf("audio") !== -1 || typeLower.indexOf("speaker") !== -1 || typeLower.indexOf("card") !== -1 || nameLower.indexOf("speaker") !== -1) icon = "📻";
            else if (typeLower.indexOf("phone") !== -1 || nameLower.indexOf("phone") !== -1 || nameLower.indexOf("iphone") !== -1 || nameLower.indexOf("android") !== -1) icon = "📱";
            else if (typeLower.indexOf("mouse") !== -1 || nameLower.indexOf("mouse") !== -1) icon = "󰍽";
            else if (typeLower.indexOf("keyboard") !== -1 || nameLower.indexOf("keyboard") !== -1) icon = "⌨️";
            else if (typeLower.indexOf("controller") !== -1 || nameLower.indexOf("controller") !== -1) icon = "🎮";

            btIcon = icon;
            btDevice = name;
            isConnected = true;
        } else {
            btIcon = "󰂯";
            btDevice = "On";
            isConnected = false;
        }
    }

    Item {
        visible: false
        Connections {
            target: Bluetooth
            ignoreUnknownSignals: true
            function onDefaultAdapterChanged() { root.updateBtData(); }
        }
        Connections {
            target: Bluetooth.defaultAdapter || null
            ignoreUnknownSignals: true
            function onEnabledChanged() { root.updateBtData(); }
            function onDiscoveringChanged() { root.updateBtData(); }
            function onDevicesChanged() { root.updateBtData(); }
        }
        Connections {
            target: (Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.devices) ? Bluetooth.defaultAdapter.devices : null
            ignoreUnknownSignals: true
            function onObjectInsertedPost(object, index) { root.updateBtData(); }
            function onObjectRemovedPost(object, index) { root.updateBtData(); }
            function onCountChanged() { root.updateBtData(); }
        }
        Repeater {
            id: btDeviceRepeater
            model: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.devices : null
            Item {
                property var device: modelData
                Component.onCompleted: root.updateBtData()
                Connections {
                    target: device || null
                    ignoreUnknownSignals: true
                    function onConnectedChanged() { root.updateBtData(); }
                    function onStateChanged() { root.updateBtData(); }
                    function onPairedChanged() { root.updateBtData(); }
                    function onNameChanged() { root.updateBtData(); }
                    function onDeviceNameChanged() { root.updateBtData(); }
                    function onIconChanged() { root.updateBtData(); }
                }
            }
        }
    }

    onTextClicked: root.togglePanel("network", "bt")

    Item {
        visible: root.showIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.btIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.moduleAccent, 1.15) : (root.isBtOn ? root.moduleAccent : ThemeBackend.subtext0)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: root.showName
        text: root.isVertical ? (root.btDevice.length > 6 ? (root.btDevice.substring(0, 5) + "…") : root.btDevice) : root.btDevice
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: btPill
            property bool initAnimTrigger: root.showLayout
            property bool isActive: root.isBtOn

            height: s(root.isCompact ? 28 : 30)
            maxWidth: s(root.isCompact ? 156 : 160)
            visible: targetWidth > 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? root.btIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.showName ? root.btDevice : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.festiveFill(isActive ? ThemeBackend.stepSurface(root.moduleAccent, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface0, root.isCompact ? 1.18 : 1.0), isActive)
            textColor: isActive ? ThemeBackend.onColor(accentColor) : (root.isCompact ? ThemeBackend.text : ThemeBackend.text)

            property real targetWidth: (root.isDesktop || (!root.showIcon && !root.showName)) ? 0 : implicitWidth
            width: targetWidth
            Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: btPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("network", "bt")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: btPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: btPill.isHoveredOrHighlighted
                    active: btPill.isActive
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 23
                    bulbColor: Festive.gold
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        ClickButton {
            id: btSide
            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showName) ? s(root.isCompact ? 28 : 30) : 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: 0
            buttonIcon: root.showIcon ? root.btIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: (!root.showIcon && root.showName) ? (root.btDevice.length > 3 ? root.btDevice.substring(0, 3) : root.btDevice) : ""
            textFontSize: s(root.isCompact ? 9 : 10)
            accentColor: root.festiveFill(root.isBtOn ? ThemeBackend.stepSurface(root.moduleAccent, root.isCompact ? 1.08 : 1.0) : ThemeBackend.stepSurface(ThemeBackend.surface0, root.isCompact ? 1.18 : 1.0), root.isBtOn)
            textColor: root.isBtOn ? ThemeBackend.onColor(accentColor) : ThemeBackend.text
            onClicked: root.togglePanel("network", "bt")

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: btSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: btSide.isHoveredOrHighlighted
                    active: root.isBtOn
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 23
                    bulbColor: Festive.gold
                }
            }
        }
    }

    // Neo-Brutalism style (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalBtPill
            property bool initAnimTrigger: root.showLayout
            property bool isActive: root.isBtOn
            readonly property bool isHoveredOrHighlighted: brutalMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real hPad: s(root.isCompact ? 8 : 10)
            readonly property real maxTotalWidth: s(root.isCompact ? 156 : 164)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color creamColor: "#fdf6ee"
            readonly property color idleOnFill: Qt.tint(creamColor, Qt.alpha(root.moduleAccent, 0.28))
            readonly property color baseFill: root.isConnected
                ? root.moduleAccent
                : (isActive ? idleOnFill : creamColor)
            readonly property color plateFill: brutalMouse.containsMouse ? Qt.lighter(baseFill, 1.05) : baseFill
            readonly property color fgColor: root.isConnected ? ThemeBackend.onColor(root.moduleAccent) : inkColor

            TextMetrics {
                id: brutalBtIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isCompact ? 13 : 14)
                text: root.showIcon ? root.btIcon : ""
            }

            TextMetrics {
                id: brutalBtNameMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: root.showName ? root.btDevice : ""
            }

            readonly property real iconW: root.showIcon
                ? Math.ceil(Math.max(brutalBtIconMetrics.advanceWidth, brutalBtIconMetrics.width))
                : 0
            readonly property real textW: root.showName
                ? Math.ceil(Math.max(brutalBtNameMetrics.advanceWidth, brutalBtNameMetrics.width))
                : 0
            readonly property real contentGap: (root.showIcon && root.showName) ? s(6) : 0
            readonly property bool hiddenByState: (root.isDesktop && !root.isPreview) || (!root.showIcon && !root.showName)
            readonly property real rawPlateW: hiddenByState ? 0 : (hPad * 2 + iconW + contentGap + textW)
            readonly property real clampedPlateW: Math.min(maxTotalWidth - extraSpace, rawPlateW)

            height: s(root.isCompact ? 28 : 30)
            implicitHeight: height
            implicitWidth: clampedPlateW > 0 ? (clampedPlateW + extraSpace) : 0
            width: implicitWidth
            visible: width > 0
            Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalMouse.containsMouse ? 0 : liftSpace)

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalBtPill.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                visible: brutalBtPill.plateW > 0
                x: brutalBtPill.liftSpace + brutalBtPill.shadowOffset
                y: brutalBtPill.liftSpace + brutalBtPill.shadowOffset
                width: brutalBtPill.plateW
                height: brutalBtPill.plateH
                radius: brutalBtPill.cornerRadius
                color: brutalBtPill.inkColor
            }

            // Main Neo-Brutal button plate
            Rectangle {
                visible: brutalBtPill.plateW > 0
                x: brutalBtPill.plateShift
                y: brutalBtPill.plateShift
                width: brutalBtPill.plateW
                height: brutalBtPill.plateH
                radius: brutalBtPill.cornerRadius
                color: brutalBtPill.plateFill
                border.width: brutalBtPill.borderSize
                border.color: brutalBtPill.inkColor

                Behavior on x { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: brutalBtPill.hPad
                    anchors.rightMargin: brutalBtPill.hPad
                    spacing: brutalBtPill.contentGap

                    Text {
                        visible: root.showIcon
                        Layout.alignment: Qt.AlignVCenter
                        text: root.btIcon
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 13 : 14)
                        color: brutalBtPill.fgColor
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }

                    Text {
                        visible: root.showName
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        text: root.btDevice
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        elide: Text.ElideRight
                        color: brutalBtPill.fgColor
                        Behavior on color { ColorAnimation { duration: 140 } }
                    }
                }
            }

            MouseArea {
                id: brutalMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("network", "bt")
            }
        }
    }

    // Neo-Brutalism style (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalBtSide
            property bool isActive: root.isBtOn
            readonly property bool isHoveredOrHighlighted: brutalSideMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 6 : 7)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color creamColor: "#fdf6ee"
            readonly property color idleOnFill: Qt.tint(creamColor, Qt.alpha(root.moduleAccent, 0.28))
            readonly property color baseFill: root.isConnected
                ? root.moduleAccent
                : (isActive ? idleOnFill : creamColor)
            readonly property color plateFill: brutalSideMouse.containsMouse ? Qt.lighter(baseFill, 1.05) : baseFill
            readonly property color fgColor: root.isConnected ? ThemeBackend.onColor(root.moduleAccent) : inkColor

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
                visible: brutalBtSide.plateH > 0
                x: brutalBtSide.liftSpace + brutalBtSide.shadowOffset
                y: brutalBtSide.liftSpace + brutalBtSide.shadowOffset
                width: brutalBtSide.plateW
                height: brutalBtSide.plateH
                radius: brutalBtSide.cornerRadius
                color: brutalBtSide.inkColor
            }

            Rectangle {
                visible: brutalBtSide.plateH > 0
                x: brutalBtSide.plateShift
                y: brutalBtSide.plateShift
                width: brutalBtSide.plateW
                height: brutalBtSide.plateH
                radius: brutalBtSide.cornerRadius
                color: brutalBtSide.plateFill
                border.width: brutalBtSide.borderSize
                border.color: brutalBtSide.inkColor

                Behavior on x { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideMouse.pressed ? 55 : 95; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 140 } }

                Text {
                    anchors.centerIn: parent
                    text: root.showIcon
                        ? root.btIcon
                        : (root.btDevice.length > 3 ? root.btDevice.substring(0, 3) : root.btDevice)
                    font.family: root.showIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                    font.pixelSize: root.showIcon ? s(root.isCompact ? 13 : 14) : s(root.isCompact ? 8.5 : 9.5)
                    font.weight: root.showIcon ? Font.Normal : Font.Black
                    color: brutalBtSide.fgColor
                    Behavior on color { ColorAnimation { duration: 140 } }
                }
            }

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("network", "bt")
            }
        }
    }
}