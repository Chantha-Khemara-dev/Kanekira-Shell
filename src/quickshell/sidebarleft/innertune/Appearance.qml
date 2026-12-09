pragma Singleton
import QtQuick
import "../../"

// Compatibility surface for the ported InnerTune UI. The original module reads the
// iNiR Material 3 token object; this maps those tokens onto serpantinum's ThemeBackend.
QtObject {
    id: root

    readonly property bool animationsEnabled: true
    function calcEffectiveDuration(ms) { return ms; }

    readonly property real fontSizeScale: 1.0

    readonly property QtObject colors: QtObject {
        readonly property color colLayer0: ThemeBackend.base
        readonly property color colLayer0Base: ThemeBackend.mantle
        readonly property color colLayer1: ThemeBackend.surface0
        readonly property color colLayer1Hover: ThemeBackend.surface1
        readonly property color colLayer1Active: ThemeBackend.surface2
        readonly property color colOnLayer0: ThemeBackend.text
        readonly property color colOnLayer1: ThemeBackend.text
        readonly property color colOnSurface: ThemeBackend.text
        readonly property color colSurfaceContainer: ThemeBackend.surface0
        readonly property color colSurfaceContainerHigh: ThemeBackend.surface1
        readonly property color colOutline: ThemeBackend.overlay0
        readonly property color colPrimary: ThemeBackend.mauve
        readonly property color colOnPrimary: ThemeBackend.crust
        readonly property color colPrimaryContainer: ThemeBackend.surface2
        readonly property color colOnPrimaryContainer: ThemeBackend.text
        readonly property color colSecondary: ThemeBackend.blue
        readonly property color colSecondaryContainer: ThemeBackend.surface2
        readonly property color colOnSecondaryContainer: ThemeBackend.text
        readonly property color colError: ThemeBackend.red
        readonly property color colScrim: "#000000"
        readonly property color colMetadataText: ThemeBackend.subtext0
        readonly property color colActionIcon: ThemeBackend.text
        readonly property color colSecondaryActionIcon: ThemeBackend.subtext0
    }

    readonly property color colActionIcon: colors.colActionIcon
    readonly property color colSecondaryActionIcon: colors.colSecondaryActionIcon
    readonly property color colMetadataText: colors.colMetadataText

    readonly property QtObject font: QtObject {
        readonly property QtObject family: QtObject {
            readonly property string main: ThemeBackend.fontFamily
            readonly property string title: ThemeBackend.fontFamily
            readonly property string expressive: ThemeBackend.fontFamily
            readonly property string numbers: ThemeBackend.fontFamily
            readonly property string iconMaterial: "Material Symbols Lite"
        }
        readonly property QtObject pixelSize: QtObject {
            readonly property int smaller: 11
            readonly property int small: 13
            readonly property int normal: 15
            readonly property int title: 17
            readonly property int larger: 19
            readonly property int huge: 24
            readonly property int hugeass: 32
        }
        readonly property QtObject variableAxes: QtObject {
            readonly property var main: ({})
            readonly property var numbers: ({})
            function numbersAt(px) { return ({}); }
        }
    }

    readonly property QtObject rounding: QtObject {
        readonly property int small: 8
        readonly property int normal: 12
        readonly property int large: 20
        readonly property int full: 999
    }

    readonly property QtObject animation: QtObject {
        readonly property QtObject elementMove: QtObject {
            readonly property int duration: 250
            readonly property int type: Easing.OutCubic
            readonly property var bezierCurve: [0.2, 0.0, 0.0, 1.0]
        }
        readonly property QtObject elementMoveFast: QtObject {
            readonly property int duration: 150
            readonly property int type: Easing.OutCubic
            readonly property var bezierCurve: [0.2, 0.0, 0.0, 1.0]
        }
        readonly property QtObject elementMoveEnter: QtObject {
            readonly property int duration: 300
            readonly property int type: Easing.OutCubic
            readonly property var bezierCurve: [0.05, 0.7, 0.1, 1.0]
        }
        readonly property QtObject elementResize: QtObject {
            readonly property int duration: 250
            readonly property int type: Easing.OutCubic
            readonly property var bezierCurve: [0.2, 0.0, 0.0, 1.0]
        }
        readonly property QtObject stateChange: QtObject {
            readonly property int duration: 150
            readonly property int type: Easing.OutCubic
            readonly property var bezierCurve: [0.2, 0.0, 0.0, 1.0]
        }
    }

    readonly property bool zzzEverywhere: false
    readonly property bool regaliaEverywhere: false
    readonly property bool editorialEverywhere: false
    readonly property bool cookieEverywhere: false
    readonly property bool angelEverywhere: false
    readonly property QtObject zzz: QtObject {
        readonly property real tracking: 0
    }
}
