import QtQuick
import QtQuick.Controls
import "."

TextField {
    id: root

    color: Appearance.colors.colOnSurface
    placeholderTextColor: Appearance.colMetadataText
    font.family: Appearance.font.family.main
    font.pixelSize: Appearance.font.pixelSize.small

    background: Rectangle {
        implicitHeight: 40
        radius: Appearance.rounding.small
        color: Appearance.colors.colSurfaceContainer
        border.width: root.activeFocus ? 1 : 0
        border.color: Appearance.colors.colPrimary
    }
}
