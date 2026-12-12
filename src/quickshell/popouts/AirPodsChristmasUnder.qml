pragma ComponentBehavior: Bound
import QtQuick
import "../"

Item {
    id: decor
    required property var host
    property real boxRadius: host.cardRadius
    property bool running: Festive.onFor("airpods") && host.visible
    anchors.fill: parent
    enabled: false

    readonly property real u: host.s(1)

    Rectangle {
        anchors.fill: parent
        radius: decor.boxRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.16) }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.12) }
        }
    }

    Repeater {
        model: [
            { fx: 0.08, fy: 0.80, size: 5.5, period: 1350 },
            { fx: 0.36, fy: 0.22, size: 4.8, period: 1700 },
            { fx: 0.66, fy: 0.82, size: 5.2, period: 1550 },
            { fx: 0.92, fy: 0.72, size: 5.0, period: 1850 }
        ]
        delegate: Item {
            id: sparkle
            required property var modelData
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.fx - width / 2
            y: decor.height * modelData.fy - height / 2
            property real tw: 0.25
            opacity: 0.55 * tw
            scale: 0.55 + 0.45 * tw
            rotation: 45 * tw

            SequentialAnimation on tw {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: sparkle.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.2; duration: sparkle.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: sparkle.modelData.period }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.16)
                radius: height / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.16)
                height: parent.width
                radius: width / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.35
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }
}
