import QtQuick
import QtQuick.Controls

Flickable {
    id: root

    contentWidth: width
    boundsBehavior: Flickable.DragOverBounds
    clip: true

    ScrollBar.vertical: ScrollBar {
        policy: ScrollBar.AsNeeded
    }
}
