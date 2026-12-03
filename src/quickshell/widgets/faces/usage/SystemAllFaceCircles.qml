import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"

SystemAllBase {
    id: root

    minWidth: 320
    minHeight: 88

    readonly property real cardRadius: s(ThemeBackend.clampedBorderRadius)

    Rectangle {
        id: cardBg
        anchors.fill: parent
        radius: root.cardRadius
        color: glassFill.active ? "transparent" : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, ThemeBackend.elementOpacity)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)

        GlassFill {
            id: glassFill
            anchors.fill: parent
            radius: cardBg.radius
            tintColor: ThemeBackend.surface0
            tintAmount: ThemeBackend.elementOpacity
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: root.s(12)
            spacing: root.s(8)

            Repeater {
                model: root.metrics
                delegate: Item {
                    id: ringTile
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    readonly property real ringSize: Math.max(root.s(34), Math.min(width - root.s(4), height - root.s(18)))

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: root.s(4)

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: ringTile.ringSize
                            height: ringTile.ringSize

                            Canvas {
                                id: ringCanvas
                                anchors.fill: parent
                                property real progress: ringTile.modelData.ratio
                                property color ringColor: ringTile.modelData.color
                                onProgressChanged: requestPaint()
                                onRingColorChanged: requestPaint()
                                onWidthChanged: requestPaint()
                                onHeightChanged: requestPaint()
                                onPaint: {
                                    let ctx = getContext("2d");
                                    ctx.reset();
                                    let cx = width / 2;
                                    let cy = height / 2;
                                    let lw = Math.max(3, Math.min(width, height) * 0.11);
                                    let r = Math.max(4, Math.min(cx, cy) - lw);
                                    ctx.lineWidth = lw;
                                    ctx.lineCap = "round";

                                    ctx.beginPath();
                                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                                    ctx.strokeStyle = "rgba(255,255,255,0.12)";
                                    ctx.stroke();

                                    if (progress > 0.005) {
                                        ctx.beginPath();
                                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * progress);
                                        ctx.strokeStyle = ringColor;
                                        ctx.stroke();
                                    }
                                }
                            }

                            Text {
                                anchors.centerIn: parent
                                text: ringTile.modelData.valueText
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: Math.max(root.s(9), ringTile.ringSize * 0.24)
                                font.bold: true
                                color: ThemeBackend.text
                            }
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: root.s(3)

                            Text {
                                text: ringTile.modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(10)
                                color: ringTile.modelData.color
                            }

                            Text {
                                text: ringTile.modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9)
                                font.bold: true
                                color: ThemeBackend.subtext0
                            }
                        }
                    }
                }
            }
        }
    }
}
