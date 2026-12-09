import QtQuick
import "."

Text {
    id: root
    property bool animateChange: false
    property bool shouldUseNumberFont: /^\d+$/.test(root.text)

    renderType: Text.NativeRendering
    verticalAlignment: Text.AlignVCenter
    font.family: Appearance.font.family.main
    font.pixelSize: Appearance.font.pixelSize.small
    color: Appearance.colors.colOnLayer0
    linkColor: Appearance.colors.colPrimary
}
