pragma Singleton
import QtQuick

QtObject {
    readonly property bool isHyprland: false
    readonly property bool isNiri: true
    readonly property var activeToplevel: null
    readonly property var workspaces: []
    readonly property int activeWorkspaceId: 1
}
