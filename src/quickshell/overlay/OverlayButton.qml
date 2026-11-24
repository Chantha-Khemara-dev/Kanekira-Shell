pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

Item {
    id: root

    property string glyph: ""
    property string label: ""
    property string tip: ""
    property color tint: OverlayLook.colPrimary
    property bool strong: false
    property bool quiet: false
    property bool filled: false
    property bool toggled: false
    property real size: Math.round(32 * OverlayLook.d)
    property real glyphSize: Math.round(size * 0.6)
    property bool filledGlyph: root.toggled || root.strong

    signal clicked()

    readonly property bool buttonHovered: area.containsMouse
    readonly property bool buttonPressed: area.pressed
    readonly property bool tinted: root.tint !== OverlayLook.colPrimary
    readonly property color ink: root.strong
        ? (root.tinted ? OverlayLook.colOnError : OverlayLook.colOnPrimary)
        : root.toggled
            ? (root.tinted ? root.tint : OverlayLook.colOnToggle)
            : root.quiet && !root.buttonHovered
                ? OverlayLook.colFaint
                : root.buttonHovered || root.filled
                    ? OverlayLook.colOnLayer1
                    : OverlayLook.colSubtext

    readonly property color bgNormal: root.strong ? root.tint
        : root.filled ? OverlayLook.colLayer2 : Qt.rgba(0, 0, 0, 0)
    readonly property color bgHover: root.strong ? OverlayLook.mix(root.tint, root.ink, 0.88)
        : OverlayLook.colLayer2Hover
    readonly property color bgToggled: root.strong ? root.tint
        : root.tinted ? OverlayLook.alpha(root.tint, 0.22) : OverlayLook.colToggle
    readonly property color bgToggledHover: root.strong ? OverlayLook.mix(root.tint, root.ink, 0.88)
        : root.tinted ? OverlayLook.alpha(root.tint, 0.32) : OverlayLook.colToggleHover

    implicitHeight: root.size
    implicitWidth: root.label.length > 0 ? row.implicitWidth + Math.round(root.size * 0.42) * 2 : root.size
    opacity: root.enabled ? 1 : 0.4

    Rectangle {
        anchors.fill: parent
        radius: root.filled ? OverlayLook.roundingSmall : (root.label.length > 0 ? height / 2 : height / 2)
        color: {
            if (!root.enabled) return root.toggled ? root.bgToggled : root.bgNormal;
            if (root.toggled) return root.buttonHovered ? root.bgToggledHover : root.bgToggled;
            return root.buttonHovered ? root.bgHover : root.bgNormal;
        }
        scale: root.enabled && root.buttonPressed ? 0.96 : 1.0
        Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }
        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Math.round(6 * OverlayLook.d)

        MaterialIcon {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.glyph.length > 0
            text: root.glyph
            iconSize: root.glyphSize
            fill: root.filledGlyph ? 1 : 0
            animateFill: true
            color: root.ink
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.label.length > 0
            text: root.label
            color: root.ink
            font.family: OverlayLook.fontMain
            font.pixelSize: OverlayLook.typeBody
            font.weight: Font.DemiBold
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }

    ToolTip.visible: root.tip.length > 0 && area.containsMouse
    ToolTip.delay: 450
    ToolTip.text: root.tip
}
