import QtQuick
import "../../"

Item {
    id: root

    property string moduleId: ""
    property color fillColor: BarModuleRegistry.brutalAccentColor(moduleId)
    property color borderColor: BarModuleRegistry.brutalTheme.borderColor
    property int borderWidth: BarModuleRegistry.brutalTheme.borderWidth
    property int radius: BarModuleRegistry.brutalTheme.radius
    property int shadowX: BarModuleRegistry.brutalTheme.shadowOffsetX
    property int shadowY: BarModuleRegistry.brutalTheme.shadowOffsetY
    property bool hovered: false
    property bool pressed: false

    // ស្រមោលរឹងគ្មាន Blur
    Rectangle {
        x: root.shadowX
        y: root.shadowY
        width: Math.max(0, root.width - root.shadowX)
        height: Math.max(0, root.height - root.shadowY)
        radius: root.radius
        color: root.borderColor
    }

    // ផ្ទៃមេ និងស៊ុមក្រាស់
    Rectangle {
        id: plate
        x: root.pressed ? root.shadowX : (root.hovered ? 1 : 0)
        y: root.pressed ? root.shadowY : (root.hovered ? 1 : 0)
        width: Math.max(0, root.width - root.shadowX)
        height: Math.max(0, root.height - root.shadowY)
        radius: root.radius
        color: root.fillColor
        border.color: root.borderColor
        border.width: root.borderWidth

        Behavior on x { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 85; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 140 } }
    }
}