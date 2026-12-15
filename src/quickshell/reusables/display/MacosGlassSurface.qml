import QtQuick
import "../../"

// Zero-FBO, zero-shader native macOS vibrancy surface.
// Actual backdrop blur (through all apps, widgets, and live videos) is handled
// by the Wayland compositor (Niri BackgroundEffect.blurRegion / Hyprland layerrule),
// while this lightweight QSG plate provides the calibrated macOS tint,
// crisp 1px specular border, and subtle top catchlight sheen at ~0 KB RAM.
Item {
    id: root

    property real radius: ThemeBackend.clampedBorderRadius
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property bool showBorder: true
    property bool showSheen: true
    property real tintBoost: 1.0

    readonly property real effTL: Math.max(0, Math.min(topLeftRadius, Math.min(width, height) * 0.5))
    readonly property real effTR: Math.max(0, Math.min(topRightRadius, Math.min(width, height) * 0.5))
    readonly property real effBL: Math.max(0, Math.min(bottomLeftRadius, Math.min(width, height) * 0.5))
    readonly property real effBR: Math.max(0, Math.min(bottomRightRadius, Math.min(width, height) * 0.5))
    readonly property color baseSurface: ThemeBackend.macosSurfaceColor
    readonly property color effSurfaceColor: tintBoost === 1.0
        ? baseSurface
        : Qt.rgba(baseSurface.r, baseSurface.g, baseSurface.b, Math.min(0.92, baseSurface.a * tintBoost))

    Rectangle {
        id: plate
        anchors.fill: parent
        topLeftRadius: root.effTL
        topRightRadius: root.effTR
        bottomLeftRadius: root.effBL
        bottomRightRadius: root.effBR
        color: root.effSurfaceColor
        border.width: root.showBorder ? 1 : 0
        border.color: ThemeBackend.macosBorderColor
        clip: true

        // Soft vertical glass reflection sheen (top specular -> subtle bottom bounce)
        Rectangle {
            visible: root.showSheen && width > 4 && height > 4
            anchors.fill: parent
            anchors.margins: root.showBorder ? 1 : 0
            topLeftRadius: Math.max(0, root.effTL - (root.showBorder ? 1 : 0))
            topRightRadius: Math.max(0, root.effTR - (root.showBorder ? 1 : 0))
            bottomLeftRadius: Math.max(0, root.effBL - (root.showBorder ? 1 : 0))
            bottomRightRadius: Math.max(0, root.effBR - (root.showBorder ? 1 : 0))
            gradient: Gradient {
                GradientStop { position: 0.0;  color: ThemeBackend.macosTopSheenColor }
                GradientStop { position: 0.24; color: ThemeBackend.macosMidSheenColor }
                GradientStop { position: 0.68; color: "transparent" }
                GradientStop { position: 1.0;  color: ThemeBackend.macosBottomSheenColor }
            }
        }

        // Crisp 1px top catchlight edge (Tahoe / VisionOS Mist / Sonoma rim accent)
        Rectangle {
            visible: root.showSheen && ThemeBackend.macosTopEdgeColor.a > 0.01 && width > 24 && height > 12
            anchors.top: parent.top
            anchors.topMargin: root.showBorder ? 1 : 0
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Math.max(6, root.effTL * 0.65)
            anchors.rightMargin: Math.max(6, root.effTR * 0.65)
            height: 1
            color: ThemeBackend.macosTopEdgeColor
        }
    }
}
