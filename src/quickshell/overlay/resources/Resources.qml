pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import "../../"
import "../"

StyledOverlayWidget {
    id: root

    property bool _holding: false
    function syncHold(): void {
        if (root.visible === root._holding) return;
        root._holding = root.visible;
        if (root._holding) OverlayResourceService.acquire(root);
        else OverlayResourceService.release(root);
    }
    onVisibleChanged: root.syncHold()
    Component.onCompleted: root.syncHold()
    Component.onDestruction: if (root._holding) OverlayResourceService.release(root)

    readonly property int selected: Math.max(0, Math.min(root.metrics.length - 1, root.persistentStateEntry?.tabIndex ?? 0))
    readonly property var current: root.metrics[root.selected]

    function gb(kb: real): string { return (kb / (1024 * 1024)).toFixed(1); }
    function percent(v: real): string { return isFinite(v) ? Math.round(v * 100) + "%" : "--"; }

    readonly property var metrics: [
        {
            glyph: "planner_review",
            label: "CPU",
            value: OverlayResourceService.cpuUsage,
            history: OverlayResourceService.cpuUsageHistory,
            total: OverlayResourceService.maxAvailableCpuString,
            detail: OverlayResourceService.cpuTemp > 0 ? `Temp: ${OverlayResourceService.cpuTemp}°C` : "",
            hot: OverlayResourceService.cpuTemp >= OverlayResourceService.tempWarningThreshold
        },
        {
            glyph: "memory_alt",
            label: "GPU",
            value: OverlayResourceService.gpuUsage,
            history: OverlayResourceService.gpuUsageHistory,
            total: OverlayResourceService.maxAvailableGpuString,
            detail: OverlayResourceService.gpuTemp > 0 ? `Temp: ${OverlayResourceService.gpuTemp}°C` : "",
            hot: OverlayResourceService.gpuTemp >= OverlayResourceService.tempWarningThreshold
        },
        {
            glyph: "memory",
            label: "RAM",
            value: OverlayResourceService.memoryUsedPercentage,
            history: OverlayResourceService.memoryUsageHistory,
            total: OverlayResourceService.maxAvailableMemoryString,
            detail: `Used: ${root.gb(OverlayResourceService.memoryUsed)} GB`,
            hot: false
        },
        {
            glyph: "swap_horiz",
            label: "Swap",
            value: OverlayResourceService.swapUsedPercentage,
            history: OverlayResourceService.swapUsageHistory,
            total: OverlayResourceService.maxAvailableSwapString,
            detail: `Used: ${root.gb(OverlayResourceService.swapUsed)} GB`,
            hot: false
        }
    ]

    contentItem: Item {
        anchors.fill: parent
        implicitWidth: Math.round(300 * root.d)
        implicitHeight: Math.round(220 * root.d)

        ColumnLayout {
            anchors.fill: parent
            spacing: Math.round(8 * root.d)

            Rectangle {
                id: trace
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: OverlayLook.roundingNormal
                color: OverlayLook.colRecessed
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: Rectangle {
                        width: trace.width
                        height: trace.height
                        radius: trace.radius
                    }
                }

                OverlayGraph {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.top: readout.bottom
                    anchors.topMargin: Math.round(6 * root.d)
                    values: root.current.history
                    points: OverlayResourceService.historyLength
                    color: OverlayLook.colPrimary
                    fillOpacity: 0.22
                }

                Column {
                    id: readout
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.margins: Math.round(12 * root.d)
                    spacing: 0
                    Row {
                        spacing: Math.round(6 * root.d)
                        MaterialIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.current.glyph
                            iconSize: Math.round(16 * root.d)
                            fill: 1
                            color: OverlayLook.colPrimary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.current.label
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontMain
                            font.pixelSize: OverlayLook.typeMeta
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        text: root.percent(root.current.value)
                        color: OverlayLook.colOnLayer1
                        font.family: OverlayLook.fontNumbers
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: OverlayLook.typeFigure
                        font.weight: Font.DemiBold
                    }
                    Text {
                        text: [`of ${root.current.total}`, root.current.detail].filter(s => s.length > 0).join("  ·  ")
                        color: root.current.hot ? OverlayLook.colError : OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeMeta
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Math.round(4 * root.d)
                Repeater {
                    model: root.metrics
                    MouseArea {
                        id: cell
                        required property var modelData
                        required property int index
                        readonly property bool chosen: cell.index === root.selected
                        Layout.fillWidth: true
                        implicitHeight: Math.round(46 * root.d)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: OverlayContext.setEntryProp(root.identifier, "tabIndex", cell.index)

                        Rectangle {
                            anchors.fill: parent
                            radius: OverlayLook.roundingSmall
                            color: cell.chosen ? OverlayLook.colToggle : cell.containsMouse ? OverlayLook.colLayer2Hover : "transparent"
                            Behavior on color { ColorAnimation { duration: OverlayLook.feedbackDuration } }
                        }
                        Column {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Math.round(8 * root.d)
                            anchors.rightMargin: Math.round(8 * root.d)
                            spacing: Math.round(3 * root.d)
                            Row {
                                width: parent.width
                                Text {
                                    width: parent.width - cellValue.width
                                    elide: Text.ElideRight
                                    text: cell.modelData.label
                                    color: cell.chosen ? OverlayLook.colOnToggle : OverlayLook.colSubtext
                                    font.family: OverlayLook.fontMain
                                    font.pixelSize: OverlayLook.typeFootnote
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    id: cellValue
                                    text: root.percent(cell.modelData.value)
                                    color: cell.modelData.hot ? OverlayLook.colError : cell.chosen ? OverlayLook.colOnToggle : OverlayLook.colOnLayer1
                                    font.family: OverlayLook.fontNumbers
                                    font.features: ({ "tnum": 1 })
                                    font.pixelSize: OverlayLook.typeMeta
                                    font.weight: Font.DemiBold
                                }
                            }
                            Rectangle {
                                width: parent.width
                                height: Math.round(3 * root.d)
                                radius: height / 2
                                color: OverlayLook.colRecessed
                                Rectangle {
                                    width: parent.width * Math.max(0, Math.min(1, cell.modelData.value))
                                    height: parent.height
                                    radius: height / 2
                                    color: cell.modelData.hot ? OverlayLook.colError : OverlayLook.colPrimary
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
