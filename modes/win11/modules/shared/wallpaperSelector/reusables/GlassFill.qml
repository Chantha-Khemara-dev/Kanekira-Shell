import QtQuick

// Lightweight no-op stub for Serpantinum's GlassFill when running inside win11 mode
Item {
    id: root
    visible: false
    readonly property bool active: false
    readonly property bool isGlassFill: true
    property real radius: 0
    property real topLeftRadius: radius
    property real topRightRadius: radius
    property real bottomLeftRadius: radius
    property real bottomRightRadius: radius
    property color tintColor: "transparent"
    property real tintAmount: 0
    property real tintStrength: 0.5
    property real frost: 0
    property real rim: 0
    property real saturation: 1.0
    property real thickness: -1
    property real shadow: 0
    property real press: 0
    property real pulse: 0
    property bool allowed: true
    property bool forceClear: false
    property bool forceOpaque: false
    property bool followBackdropHover: true
    property Item backdrop: null
    property Item backdropOverride: null
}
