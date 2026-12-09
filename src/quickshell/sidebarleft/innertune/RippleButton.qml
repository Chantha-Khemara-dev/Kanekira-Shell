import QtQuick
import "."

// Lightweight stand-in for iNiR's RippleButton, matching the subset InnerTune uses.
Item {
    id: root
    property real buttonRadius: Appearance.rounding.small
    property color colBackground: "transparent"
    property color colBackgroundHover: Qt.rgba(1, 1, 1, 0.06)
    property bool toggled: false
    property color colBackgroundToggled: Appearance.colors.colPrimary
    property var releaseAction: null
    property Item contentItem: null

    implicitWidth: contentItem ? contentItem.implicitWidth : 0
    implicitHeight: 40

    onContentItemChanged: {
        if (root.contentItem && root.contentItem.parent !== root)
            root.contentItem.parent = root;
    }

    Rectangle {
        z: -1
        anchors.fill: parent
        radius: root.buttonRadius
        color: root.toggled ? root.colBackgroundToggled
            : (mouseArea.containsMouse ? root.colBackgroundHover : root.colBackground)
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.releaseAction) root.releaseAction()
    }
}
