import QtQuick
import "../../../reusables"
import "../../../"

// Standalone translator widget. Reuses the same UI/logic as the sidebar's
// Translate tab so both stay in sync (target language is stored in settings).
Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false

    property real minWidth: 300
    property real minHeight: 320
    property real maxWidth: 720
    property real maxHeight: 720
    property real minAspect: 0.5
    property real maxAspect: 2.5
    property bool isRound: false
    // Bare face: host draws the theme plate when Background = Shared.
    readonly property bool wantsSharedPlate: true

    Loader {
        anchors.fill: parent
        source: "../../../sidebarleft/SidebarTranslatorTab.qml"
    }
}
