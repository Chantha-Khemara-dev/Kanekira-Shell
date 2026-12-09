import QtQuick
import QtQuick.Controls
import "."

TextInput {
    id: root

    renderType: Text.NativeRendering
    color: Appearance.colors.colOnLayer1
    selectedTextColor: Appearance.colors.colOnSecondaryContainer
    selectionColor: Appearance.colors.colSecondaryContainer
    font.family: Appearance.font.family.main
    font.pixelSize: Appearance.font.pixelSize.normal
    font.hintingPreference: Font.PreferFullHinting
}
