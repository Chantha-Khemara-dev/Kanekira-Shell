pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "../"

Item {
    id: root

    readonly property real d: OverlayLook.d
    readonly property real pad: Math.round(6 * root.d)
    readonly property real buttonSize: Math.round(36 * root.d)
    readonly property bool recording: RecordingState.isRecording
    property bool choosingRecord: false
    readonly property bool benchOpen: OverlayController.isVisible
    onBenchOpenChanged: if (!root.benchOpen) root.choosingRecord = false
    onRecordingChanged: root.choosingRecord = false
    readonly property list<string> openIds: OverlayContext.openIds
    onOpenIdsChanged: root.choosingRecord = false

    readonly property bool batAvailable: UPower.displayDevice && UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery
    readonly property real batPct: root.batAvailable ? UPower.displayDevice.percentage : 1
    readonly property bool batCharging: root.batAvailable && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged)
    readonly property bool batLow: root.batAvailable && !root.batCharging && root.batPct <= 0.2

    implicitWidth: row.implicitWidth + root.pad * 2
    implicitHeight: root.buttonSize + root.pad * 2
    width: implicitWidth
    height: implicitHeight

    OverlayPlate {
        anchors.fill: parent
        radius: Math.min(height / 2, OverlayLook.plateRadius + 6)
        fillOpacity: Math.max(0.92, Number(Config.getSetting("overlay.backgroundOpacity", 0.92)))
        screenX: root.x
        screenY: root.y
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: Math.round(4 * root.d)

        Row {
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: Math.round(10 * root.d)
            Layout.rightMargin: Math.round(6 * root.d)
            spacing: Math.round(10 * root.d)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: DateTime.timeShort || DateTime.time
                color: OverlayLook.colOnLayer1
                font.family: OverlayLook.fontNumbers
                font.features: ({ "tnum": 1 })
                font.pixelSize: Math.round(16 * root.d)
                font.weight: Font.DemiBold
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.batAvailable
                spacing: Math.round(2 * root.d)
                readonly property color ink: root.batLow ? OverlayLook.colError : OverlayLook.colSubtext
                MaterialIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    fill: 1
                    text: root.batCharging ? "bolt" : "battery_android_full"
                    color: parent.ink
                    iconSize: Math.round(16 * root.d)
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(root.batPct * 100) + "%"
                    color: parent.ink
                    font.family: OverlayLook.fontNumbers
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: OverlayLook.typeMeta
                    font.weight: Font.DemiBold
                }
            }
        }

        Divider {}

        Repeater {
            model: OverlayContext.availableWidgets
            delegate: Row {
                id: toolCell
                required property var modelData
                required property int index
                readonly property string identifier: toolCell.modelData.identifier
                readonly property bool open: OverlayContext.openIds.includes(toolCell.identifier)
                readonly property bool pinned: toolCell.open && (OverlayContext.widgetStates[toolCell.identifier]?.pinned ?? false)
                readonly property bool live: toolCell.identifier === "recorder" && root.recording
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(4 * root.d)

                Divider {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: toolCell.index > 0 && OverlayContext.availableWidgets[toolCell.index - 1].group !== toolCell.modelData.group
                }
                OverlayButton {
                    id: toolButton
                    size: root.buttonSize
                    glyphSize: Math.round(20 * root.d)
                    glyph: toolCell.live ? "radio_button_checked" : toolCell.modelData.materialSymbol
                    tint: toolCell.live ? OverlayLook.colError : OverlayLook.colPrimary
                    toggled: toolCell.open
                    filledGlyph: toolCell.open || toolCell.live
                    tip: toolCell.modelData.title
                    onClicked: OverlayContext.toggle(toolCell.identifier)

                    Rectangle {
                        visible: toolCell.pinned
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Math.round(3 * root.d)
                        width: Math.round(4 * root.d)
                        height: width
                        radius: width / 2
                        color: OverlayLook.colOnToggle
                    }
                }
            }
        }

        Divider {}

        OverlayButton {
            Layout.alignment: Qt.AlignVCenter
            size: root.buttonSize
            glyphSize: Math.round(20 * root.d)
            glyph: "screenshot_region"
            tip: "Screenshot"
            onClicked: {
                root.choosingRecord = false;
                OverlayContext.screenshotRegion();
            }
        }

        OverlayButton {
            id: recordButton
            Layout.alignment: Qt.AlignVCenter
            size: root.buttonSize
            glyphSize: Math.round(18 * root.d)
            strong: true
            tint: OverlayLook.colError
            glyph: root.recording ? "stop" : "radio_button_checked"
            label: root.recording ? OverlayContext.elapsed(RecordingState.recSeconds) : "Record"
            tip: root.recording ? "Stop recording" : ""
            onClicked: {
                if (root.recording)
                    OverlayContext.stopRecording();
                else
                    root.choosingRecord = !root.choosingRecord;
            }
        }

        Divider {}

        OverlayButton {
            Layout.alignment: Qt.AlignVCenter
            Layout.rightMargin: Math.round(2 * root.d)
            size: root.buttonSize
            glyphSize: Math.round(20 * root.d)
            glyph: "dashboard"
            tip: "Arrange"
            enabled: OverlayContext.openIds.length > 0
            onClicked: {
                root.choosingRecord = false;
                OverlayContext.arrange();
            }
        }
    }

    property bool openUpward: false

    Item {
        id: recordMenu
        readonly property real gap: Math.round(8 * root.d)
        property real shown: root.choosingRecord ? 1 : 0
        Behavior on shown { NumberAnimation { duration: OverlayLook.revealDuration; easing.type: Easing.OutCubic } }
        width: Math.round(300 * root.d)
        height: Math.round(104 * root.d)
        x: Math.round(Math.max(0, Math.min(root.width - recordMenu.width, row.x + recordButton.x + recordButton.width / 2 - recordMenu.width / 2)))
        y: root.openUpward
            ? (-recordMenu.height - recordMenu.gap + (1 - recordMenu.shown) * Math.round(6 * root.d))
            : (root.height + recordMenu.gap - (1 - recordMenu.shown) * Math.round(6 * root.d))
        opacity: recordMenu.shown
        visible: recordMenu.shown > 0.01
        scale: 0.97 + 0.03 * recordMenu.shown
        transformOrigin: root.openUpward ? Item.Bottom : Item.Top

        OverlayPlate {
            anchors.fill: parent
            radius: OverlayLook.plateRadius
            fillOpacity: Math.max(0.92, Number(Config.getSetting("overlay.backgroundOpacity", 0.92)))
            screenX: root.x + recordMenu.x
            screenY: root.y + recordMenu.y
        }
        MouseArea { anchors.fill: parent }
        RowLayout {
            anchors.fill: parent
            anchors.margins: Math.round(6 * root.d)
            spacing: Math.round(6 * root.d)
            OverlayCaptureTile {
                glyph: "screen_record"
                label: "Record region"
                detail: OverlayContext.audioLabel(OverlayContext.audioMode)
                onClicked: {
                    root.choosingRecord = false;
                    OverlayContext.recordRegion();
                }
            }
            OverlayCaptureTile {
                glyph: "capture"
                label: "Record screen"
                detail: OverlayContext.audioLabel(OverlayContext.audioMode)
                onClicked: {
                    root.choosingRecord = false;
                    OverlayContext.recordScreen();
                }
            }
        }
    }

    component Divider: Rectangle {
        Layout.alignment: Qt.AlignVCenter
        implicitWidth: 1
        implicitHeight: Math.round(root.buttonSize * 0.55)
        color: OverlayLook.colHairline
    }
}
