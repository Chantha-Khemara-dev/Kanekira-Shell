pragma ComponentBehavior: Bound
import QtQuick

Item {
    id: root

    property var options: []
    property var current
    property string accessibleName: ""
    signal picked(var value)

    readonly property real d: OverlayLook.d
    readonly property int selectedIndex: root.options.findIndex(option => option.value === root.current)
    readonly property real slot: (root.width - 4) / Math.max(1, root.options.length)

    implicitHeight: Math.round(30 * root.d)
    implicitWidth: Math.round(200 * root.d)

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: OverlayLook.colRecessed

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const step = event.angleDelta.y < 0 || event.angleDelta.x < 0 ? 1 : -1;
                const next = Math.max(0, Math.min(root.options.length - 1, root.selectedIndex + step));
                if (next !== root.selectedIndex && root.options[next]) {
                    root.picked(root.options[next].value);
                }
            }
        }

        Rectangle {
            visible: root.selectedIndex >= 0
            y: 2
            height: parent.height - 4
            width: root.slot
            x: 2 + root.slot * Math.max(0, root.selectedIndex)
            radius: height / 2
            color: OverlayLook.colToggle
            Behavior on x { NumberAnimation { duration: OverlayLook.morphDuration; easing.type: Easing.OutCubic } }
        }

        Row {
            id: segmentRow
            anchors.fill: parent
            anchors.margins: 2
            Repeater {
                model: root.options
                MouseArea {
                    id: segment
                    required property var modelData
                    required property int index
                    readonly property bool selected: root.selectedIndex === segment.index
                    readonly property color ink: segment.selected ? OverlayLook.colOnToggle
                        : segment.containsMouse ? OverlayLook.colOnLayer1 : OverlayLook.colSubtext
                    width: root.slot
                    height: segmentRow.height
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picked(segment.modelData.value)

                    Row {
                        anchors.centerIn: parent
                        spacing: Math.round(5 * root.d)
                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(segment.modelData.glyph ?? "")
                            visible: text.length > 0
                            iconSize: Math.round(15 * root.d)
                            fill: segment.selected ? 1 : 0
                            color: segment.ink
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, segment.width - Math.round((String(segment.modelData.glyph ?? "").length > 0 ? 30 : 8) * root.d))
                            elide: Text.ElideRight
                            text: String(segment.modelData.label ?? "")
                            color: segment.ink
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeMeta
                            font.weight: segment.selected ? Font.DemiBold : Font.Medium
                        }
                    }
                }
            }
        }
    }
}
