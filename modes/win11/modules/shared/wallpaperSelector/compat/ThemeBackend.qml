pragma Singleton
import QtQuick
import Quickshell
import qs.modules.common as Win11Common

Item {
    id: root

    readonly property color base: Win11Common.Appearance.m3colors.m3background
    readonly property color crust: Win11Common.Appearance.m3colors.m3surfaceContainerLowest
    readonly property color mantle: Win11Common.Appearance.m3colors.m3surfaceDim
    readonly property color surface0: Win11Common.Appearance.m3colors.m3surfaceContainerLow
    readonly property color surface1: Win11Common.Appearance.m3colors.m3surfaceContainer
    readonly property color surface2: Win11Common.Appearance.m3colors.m3surfaceContainerHigh
    readonly property color text: Win11Common.Appearance.m3colors.m3onSurface
    readonly property color subtext0: Win11Common.Appearance.m3colors.m3onSurfaceVariant
    readonly property color subtext1: Win11Common.Appearance.m3colors.m3onSurface
    readonly property color mauve: Win11Common.Appearance.m3colors.m3primary
    readonly property color primary: Win11Common.Appearance.m3colors.m3primary
    readonly property color blue: Win11Common.Appearance.m3colors.m3secondary
    readonly property color red: Win11Common.Appearance.m3colors.m3error
    readonly property color yellow: Win11Common.Appearance.m3colors.m3tertiary

    readonly property int borderRadius: Math.round(Win11Common.Appearance.rounding.small ?? 8)
    readonly property int clampedBorderRadius: Math.max(0, Math.min(borderRadius, 14))
    readonly property real elementOpacity: 0.90
    readonly property bool liquidGlass: false

    readonly property string fontFamily: Win11Common.Appearance.font.family.main || "sans-serif"

    FontLoader {
        id: iconFontLoader
        source: "file://" + Caching.serpantinumDir + "/assets/fonts/SymbolsNerdFontMono-Regular.ttf"
    }

    readonly property string iconFont: (iconFontLoader.status === FontLoader.Ready && iconFontLoader.name !== "")
        ? iconFontLoader.name
        : root.fontFamily

    function faded(c) {
        return Qt.alpha(c, Math.max(0.65, root.elementOpacity));
    }
}
