import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    property string kbStyle: String(readSetting("kbStyle", "kb.style", "button"))
    readonly property bool isBrutalStyle: kbStyle === "brutal"
    property bool showIcon: Boolean(readSetting("kbShowIcon", "kb.showIcon", true))

    pillStyle: kbStyle
    revealDelay: 100
    textSpacingVertical: s(isCompact ? 5 : 6)
    pillSourceComponent: isBrutalStyle
        ? (root.isVertical ? sideBrutalComponent : topBrutalComponent)
        : (root.isVertical ? sideButtonComponent : topButtonComponent)

    readonly property bool lockLook: activeTarget ? activeTarget.lockLook === true : false
    readonly property string kbLayout: KeyboardLayout.layout
    readonly property var kbPill: pillLoader.item
    readonly property bool wantsLayout: !root.isPreview && (!module || module.moduleActive)

    SubscriptionGate {
        target: KeyboardLayout
        wanted: root.wantsLayout
    }

    function markLoaded() {
        if (barWindow && KeyboardLayout.ready) barWindow.fastPollerLoaded = true;
    }

    function switchLayout() {
        if (root.isPreview) return;
        KeyboardLayout.switchNext();
    }

    onBarWindowChanged: markLoaded()

    Component.onCompleted: markLoaded()

    Connections {
        target: KeyboardLayout
        function onReadyChanged() { root.markLoaded(); }
        function onLayoutChanged() { root.markLoaded(); }
    }

    onTextClicked: root.switchLayout()

    Item {
        visible: root.showIcon && !root.isVertical
        width: s(root.isCompact ? 18 : 20)
        height: width

        Text {
            anchors.centerIn: parent
            text: "󰌌"
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.subtext0
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        text: root.kbLayout
        font.family: ThemeBackend.fontFamily
        font.pixelSize: s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: kbPill
            property bool initAnimTrigger: root.isPreview
            height: s(root.lockLook ? 36 : (root.isCompact ? 28 : 30))
            maxWidth: s(root.isCompact ? 96 : 100)
            cornerRadius: root.lockLook ? ThemeBackend.borderRadius : Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? "󰌌" : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.kbLayout
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.festiveFill(root.lockLook ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.28) : (root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0), false)
            textColor: ThemeBackend.text

            property real targetWidth: Math.max(s(root.isCompact ? (root.showIcon ? 48 : 32) : (root.showIcon ? 52 : 36)), implicitWidth)
            width: targetWidth

            Behavior on width {
                enabled: barWindow && barWindow.startupCascadeFinished
                NumberAnimation { duration: 480; easing.type: Easing.OutQuint }
            }

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !kbPill.initAnimTrigger; interval: 70; onTriggered: kbPill.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: kbPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.switchLayout()

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: kbPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: kbPill.isHoveredOrHighlighted
                    active: false
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 41
                    bulbColor: Festive.red
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        ClickButton {
            id: kbSide
            width: s(root.isCompact ? 28 : 30)
            height: s(root.isCompact ? 28 : 30)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: 0
            buttonText: root.kbLayout
            textFontSize: s(root.isCompact ? 11 : 12)
            accentColor: root.festiveFill(root.lockLook ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.28) : (root.isCompact ? ThemeBackend.stepSurface(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0), false)
            textColor: ThemeBackend.text

            onClicked: root.switchLayout()

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: kbSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: kbSide.isHoveredOrHighlighted
                    active: false
                    running: root.isFaceVisible
                    mirrored: I18n.rtl
                    seed: 41
                    bulbColor: Festive.red
                }
            }
        }
    }

    // Neo-Brutalism tactile keycap style (Top / Horizontal Bar)
    Component {
        id: topBrutalComponent

        Item {
            id: brutalKbPill
            property bool initAnimTrigger: root.isPreview
            readonly property bool isHoveredOrHighlighted: brutalKbMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.lockLook ? 8 : (root.isCompact ? 5.5 : 6.5))
            readonly property real hPad: s(root.isCompact ? 7 : 9)
            readonly property real contentGap: root.showIcon ? s(5) : 0
            readonly property real extraSpace: shadowOffset + liftSpace
            readonly property real maxTotalWidth: s(root.isCompact ? 96 : 104)
            readonly property real minTotalWidth: s(root.isCompact ? (root.showIcon ? 48 : 32) : (root.showIcon ? 52 : 36))

            readonly property color inkColor: "#141417"
            readonly property color keycapFill: brutalKbMouse.containsMouse ? "#ffe97d" : "#fff8f0"
            readonly property color bevelFill: brutalKbMouse.containsMouse ? "#ebd04d" : "#e5d8c8"

            TextMetrics {
                id: kbIconMetrics
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(root.isCompact ? 13 : 14)
                text: root.showIcon ? "󰌌" : ""
            }

            TextMetrics {
                id: kbTextMetrics
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                font.weight: Font.Black
                text: root.kbLayout
            }

            readonly property real rawW: hPad * 2
                + (root.showIcon ? Math.ceil(kbIconMetrics.advanceWidth) : 0)
                + contentGap
                + Math.ceil(kbTextMetrics.advanceWidth)
                + extraSpace

            height: s(root.lockLook ? 36 : (root.isCompact ? 28 : 30))
            implicitHeight: height
            implicitWidth: Math.max(minTotalWidth, Math.min(maxTotalWidth, rawW))
            width: implicitWidth

            Behavior on width {
                enabled: barWindow && barWindow.startupCascadeFinished
                NumberAnimation { duration: 240; easing.type: Easing.OutCubic }
            }

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalKbMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalKbMouse.containsMouse ? 0 : liftSpace)

            Timer {
                running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !brutalKbPill.initAnimTrigger
                interval: 70
                onTriggered: brutalKbPill.initAnimTrigger = true
            }

            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate {
                y: brutalKbPill.initAnimTrigger ? 0 : s(15)
                Behavior on y { NumberAnimation { duration: 520; easing.type: Easing.OutQuint } }
            }
            Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

            // Hard drop shadow (គ្មាន Blur)
            Rectangle {
                x: brutalKbPill.liftSpace + brutalKbPill.shadowOffset
                y: brutalKbPill.liftSpace + brutalKbPill.shadowOffset
                width: brutalKbPill.plateW
                height: brutalKbPill.plateH
                radius: brutalKbPill.cornerRadius
                color: brutalKbPill.inkColor
            }

            // Keycap plate
            Rectangle {
                x: brutalKbPill.plateShift
                y: brutalKbPill.plateShift
                width: brutalKbPill.plateW
                height: brutalKbPill.plateH
                radius: brutalKbPill.cornerRadius
                color: brutalKbPill.keycapFill
                border.width: brutalKbPill.borderSize
                border.color: brutalKbPill.inkColor

                Behavior on x { NumberAnimation { duration: brutalKbMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalKbMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }

                // Subtle flat keycap bottom bevel
                Rectangle {
                    visible: !brutalKbMouse.pressed
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: brutalKbPill.borderSize + 2
                    anchors.rightMargin: brutalKbPill.borderSize + 2
                    anchors.bottomMargin: brutalKbPill.borderSize
                    height: 2
                    radius: 1
                    color: brutalKbPill.bevelFill
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                RowLayout {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: brutalKbMouse.pressed ? 0 : -0.5
                    width: Math.min(implicitWidth, parent.width - brutalKbPill.hPad * 2)
                    spacing: brutalKbPill.contentGap

                    Text {
                        visible: root.showIcon
                        Layout.alignment: Qt.AlignVCenter
                        text: "󰌌"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(root.isCompact ? 13 : 14)
                        color: brutalKbPill.inkColor
                    }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        Layout.fillWidth: true
                        horizontalAlignment: root.showIcon ? Text.AlignLeft : Text.AlignHCenter
                        elide: Text.ElideRight
                        text: root.kbLayout
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 10.5 : 11.5)
                        font.weight: Font.Black
                        color: brutalKbPill.inkColor
                    }
                }
            }

            MouseArea {
                id: brutalKbMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.switchLayout()
            }
        }
    }

    // Neo-Brutalism tactile keycap style (Side / Vertical Bar)
    Component {
        id: sideBrutalComponent

        Item {
            id: brutalKbSide
            readonly property bool isHoveredOrHighlighted: brutalSideMouse.containsMouse

            readonly property real shadowOffset: Math.max(2, Math.round(s(root.isCompact ? 2 : 3)))
            readonly property real liftSpace: 1
            readonly property real borderSize: Math.max(1.6, s(2))
            readonly property real cornerRadius: s(root.isCompact ? 5.5 : 6.5)
            readonly property real extraSpace: shadowOffset + liftSpace

            readonly property color inkColor: "#141417"
            readonly property color keycapFill: brutalSideMouse.containsMouse ? "#ffe97d" : "#fff8f0"
            readonly property color bevelFill: brutalSideMouse.containsMouse ? "#ebd04d" : "#e5d8c8"

            width: s(root.isCompact ? 28 : 30)
            height: s(root.isCompact ? 28 : 30)
            implicitWidth: width
            implicitHeight: height

            readonly property real plateW: Math.max(0, width - extraSpace)
            readonly property real plateH: Math.max(0, height - extraSpace)
            readonly property real plateShift: brutalSideMouse.pressed
                ? (liftSpace + shadowOffset)
                : (brutalSideMouse.containsMouse ? 0 : liftSpace)

            Rectangle {
                x: brutalKbSide.liftSpace + brutalKbSide.shadowOffset
                y: brutalKbSide.liftSpace + brutalKbSide.shadowOffset
                width: brutalKbSide.plateW
                height: brutalKbSide.plateH
                radius: brutalKbSide.cornerRadius
                color: brutalKbSide.inkColor
            }

            Rectangle {
                x: brutalKbSide.plateShift
                y: brutalKbSide.plateShift
                width: brutalKbSide.plateW
                height: brutalKbSide.plateH
                radius: brutalKbSide.cornerRadius
                color: brutalKbSide.keycapFill
                border.width: brutalKbSide.borderSize
                border.color: brutalKbSide.inkColor

                Behavior on x { NumberAnimation { duration: brutalSideMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: brutalSideMouse.pressed ? 50 : 90; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 120 } }

                Rectangle {
                    visible: !brutalSideMouse.pressed
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: brutalKbSide.borderSize + 2
                    anchors.rightMargin: brutalKbSide.borderSize + 2
                    anchors.bottomMargin: brutalKbSide.borderSize
                    height: 2
                    radius: 1
                    color: brutalKbSide.bevelFill
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: brutalSideMouse.pressed ? 0 : -0.5
                    text: root.kbLayout
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 10 : 11)
                    font.weight: Font.Black
                    color: brutalKbSide.inkColor
                }
            }

            MouseArea {
                id: brutalSideMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.switchLayout()
            }
        }
    }
}