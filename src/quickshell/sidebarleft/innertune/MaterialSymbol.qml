import QtQuick
import "."

Text {
    id: root
    property real iconSize: Appearance.font.pixelSize.small
    property real fill: 0
    property bool animateFill: false
    property bool animateChange: false
    property bool forceNerd: false
    property int glyphWeight: Font.Normal

    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.family: iconLoader.name !== "" ? iconLoader.name : Appearance.font.family.iconMaterial
    font.pixelSize: root.iconSize
    font.weight: root.glyphWeight
    font.hintingPreference: Font.PreferNoHinting
    font.variableAxes: ({
        "FILL": root.fill >= 0.5 ? 1 : 0,
        "opsz": root.iconSize
    })
    color: Appearance.colors.colOnSurface

    FontLoader {
        id: iconLoader
        source: Qt.resolvedUrl("assets/MaterialSymbolsLite.ttf")
    }
}
