pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "../"

Singleton {
    id: root

    readonly property real d: 1.0

    function alpha(c: color, a: real): color {
        return Qt.rgba(c.r, c.g, c.b, Math.max(0, Math.min(1, a)));
    }

    function mix(a: color, b: color, weightA: real): color {
        const w = Math.max(0, Math.min(1, weightA));
        return Qt.rgba(
            a.r * w + b.r * (1 - w),
            a.g * w + b.g * (1 - w),
            a.b * w + b.b * (1 - w),
            a.a * w + b.a * (1 - w)
        );
    }

    readonly property color scrim: Qt.rgba(0, 0, 0, 1)
    readonly property color colSurface: ThemeBackend.base
    readonly property color colMantle: ThemeBackend.mantle
    readonly property color colOnLayer1: ThemeBackend._text
    readonly property color colSubtext: ThemeBackend._subtext0
    readonly property color colFaint: root.alpha(ThemeBackend._subtext0, 0.7)

    readonly property color colLayer2: ThemeBackend.surface0
    readonly property color colLayer2Hover: ThemeBackend.surface1
    readonly property color colLayer2Active: ThemeBackend.surface2
    readonly property color colRecessed: root.alpha(ThemeBackend._text, 0.065)
    readonly property color colHairline: root.alpha(ThemeBackend._text, 0.12)

    readonly property color colPrimary: ThemeBackend.primary
    readonly property color colOnPrimary: ThemeBackend.crust
    readonly property color colToggle: root.alpha(ThemeBackend.primary, 0.22)
    readonly property color colToggleHover: root.alpha(ThemeBackend.primary, 0.32)
    readonly property color colOnToggle: ThemeBackend.primary

    readonly property color colError: ThemeBackend.red
    readonly property color colOnError: ThemeBackend.crust
    readonly property color colErrorContainer: root.alpha(ThemeBackend.red, 0.22)
    readonly property color colOnErrorContainer: ThemeBackend.red
    readonly property color colSuccess: ThemeBackend.green
    readonly property color colWarning: ThemeBackend.yellow

    readonly property real roundingSmall: Math.max(6, Math.min(12, ThemeBackend.clampedBorderRadius))
    readonly property real roundingNormal: Math.max(10, Math.min(16, ThemeBackend.clampedBorderRadius + 2))
    readonly property real plateRadius: Math.max(14, Math.min(20, ThemeBackend.clampedBorderRadius + 6))

    readonly property string fontMain: ThemeBackend.fontFamily !== "" ? ThemeBackend.fontFamily : "Inter Display"
    readonly property string fontNumbers: ThemeBackend.fontFamily !== "" ? ThemeBackend.fontFamily : "Inter Display"

    readonly property int typeFootnote: 11
    readonly property int typeMeta: 12
    readonly property int typeBody: 13
    readonly property int typeLabel: 14
    readonly property int typeFigure: 28

    readonly property int openDuration: 180
    readonly property int closeDuration: 144
    readonly property int scrimDuration: 140
    readonly property int moveDuration: 160
    readonly property int morphDuration: 180
    readonly property int revealDuration: 150
    readonly property int feedbackDuration: 110
    readonly property bool zoom: true
}
