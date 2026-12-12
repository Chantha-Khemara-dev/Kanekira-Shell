import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../../reusables"
import "../../../"
import "../../"

Item {
    id: root

    property var module: null
    property var widget: module

    property string orientation: module ? module.orientation : "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    readonly property bool isCompact: module ? module.isCompact : false
    readonly property bool isPreview: module ? Boolean(module.isPreview) : (widget && widget !== root ? Boolean(widget.isPreview) : false)
    readonly property var barWindow: module ? module.barWindow : null

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() { root.configRevision++; }
        function onRawSettingsChanged() { root.configRevision++; }
    }

    function sc(val) {
        if (barWindow && typeof barWindow.cs === "function") return barWindow.cs(val);
        if (typeof Scaler !== "undefined" && typeof Scaler.s === "function") return Math.round(Scaler.s(val));
        return val;
    }

    readonly property string infoStyle: {
        let dummy = configRevision;
        if (module && module.variant) return String(module.variant);
        if (widget && widget !== root && widget.variant) return String(widget.variant);
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.infoStyle) {
            return String(Config.rawSettings.bar.infoStyle);
        }
        return "default";
    }
    readonly property bool isBrutal: infoStyle === "brutal"

    // Neo-Brutalism design tokens
    readonly property color brutalInk: "#141417"
    readonly property color brutalRecFill: "#ff6b6b"
    readonly property color brutalRecDotFill: "#fff8f0"
    readonly property color brutalTimerGreenFill: "#6ee7b7"
    readonly property color brutalTimerAltFill: "#ffe97d"
    readonly property real brutalBorder: Math.max(1.6, sc(2))
    readonly property real brutalShadow: Math.max(2, Math.round(sc(isCompact ? 2 : 3)))
    readonly property real brutalRadius: sc(isCompact ? 5.5 : 6.5)
    readonly property real brutalPadX: sc(isVertical ? (isCompact ? 3 : 4) : (isCompact ? 6 : 8))
    readonly property real brutalPadY: sc(isVertical ? (isCompact ? 4 : 5) : (isCompact ? 2.5 : 3))

    readonly property bool isRecording: RecordingState.isRecording
    readonly property string recTimeFormatted: RecordingState.recTimeFormatted
    readonly property bool wantsRecording: !isPreview && (!module || module.moduleActive)
    property bool recSubscribed: false

    readonly property var timerEntries: TimerState.entries
    readonly property bool isTimerActive: timerEntries.length > 0
    readonly property color greenColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.green !== undefined) ? ThemeBackend.green : Qt.rgba(166/255, 227/255, 161/255, 1.0)

    // បង្ហាញទិន្នន័យគំរូពេលមើលក្នុង Settings Preview
    readonly property bool showRecording: isRecording || isPreview
    readonly property string shownRecTime: (isPreview && !isRecording) ? "00:42" : recTimeFormatted
    readonly property var effectiveTimerEntries: (isPreview && !isTimerActive)
        ? [{ icon: "󱎫", time: "05:00", colorType: "green" }]
        : timerEntries
    readonly property bool showTimers: effectiveTimerEntries.length > 0
    readonly property bool hasActiveContent: showRecording || showTimers

    property alias recRow: recLayout
    property alias recCol: recLayout
    property alias timerRow: timerLayout
    property alias timerCol: timerLayout

    function syncRecordingSubscription() {
        if (wantsRecording === recSubscribed) return;
        recSubscribed = wantsRecording;
        if (wantsRecording) RecordingState.subscribe();
        else RecordingState.unsubscribe();
    }

    onWantsRecordingChanged: syncRecordingSubscription()

    property real lengthPadding: isBrutal
        ? sc(isCompact ? 3 : 4)
        : sc(isCompact ? 10 : 12)
    property real innerSpacing: isBrutal
        ? sc(isCompact ? 5 : 6)
        : (isVertical ? sc(isCompact ? 8 : 10) : sc(isCompact ? 10 : 12))

    property real recLength: showRecording ? (isVertical ? recContainer.implicitHeight : recContainer.implicitWidth) : 0
    property real timerLength: showTimers ? (isVertical ? timerLayout.implicitHeight : timerLayout.implicitWidth) : 0
    property real activeSpacing: (showRecording && showTimers) ? innerSpacing : 0
    property real targetLength: hasActiveContent ? (recLength + timerLength + activeSpacing + (lengthPadding * 2)) : 0
    property bool showLayout: isPreview
    property bool isFaceVisible: showLayout && hasActiveContent && targetLength > 0

    implicitWidth: isVertical ? (parent ? parent.width : sc(36)) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : sc(36))

    Timer {
        running: !root.isPreview && barWindow && barWindow.isStartupReady
        interval: 120
        onTriggered: root.showLayout = true
    }

    Item {
        id: topArea
        anchors.fill: parent

        AxisFlow {
            id: centerActiveLayout
            vertical: root.isVertical
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            anchors.centerIn: parent
            spacing: root.innerSpacing

            // Recording indicator (Default + Neo-Brutal wrapper)
            Item {
                id: recContainer
                visible: root.showRecording
                opacity: root.showRecording ? 1.0 : 0.0
                Behavior on opacity {
                    enabled: barWindow ? !barWindow.positionChanging : true
                    NumberAnimation { duration: 250 }
                }

                readonly property real plateW: recLayout.implicitWidth + (root.brutalPadX + root.brutalBorder) * 2
                readonly property real plateH: recLayout.implicitHeight + (root.brutalPadY + root.brutalBorder) * 2

                implicitWidth: root.isBrutal ? (plateW + root.brutalShadow) : recLayout.implicitWidth
                implicitHeight: root.isBrutal ? (plateH + root.brutalShadow) : recLayout.implicitHeight
                width: implicitWidth
                height: implicitHeight

                // Hard drop shadow (គ្មាន Blur)
                Rectangle {
                    visible: root.isBrutal
                    x: root.brutalShadow
                    y: root.brutalShadow
                    width: recContainer.plateW
                    height: recContainer.plateH
                    radius: root.brutalRadius
                    color: root.brutalInk
                }

                // Coral-red Neo-Brutal plate
                Rectangle {
                    visible: root.isBrutal
                    x: 0
                    y: 0
                    width: recContainer.plateW
                    height: recContainer.plateH
                    radius: root.brutalRadius
                    color: root.brutalRecFill
                    border.width: root.brutalBorder
                    border.color: root.brutalInk
                }

                AxisFlow {
                    id: recLayout
                    x: root.isBrutal ? (root.brutalBorder + root.brutalPadX) : 0
                    y: root.isBrutal ? (root.brutalBorder + root.brutalPadY) : 0
                    vertical: root.isVertical
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter
                    spacing: root.isVertical ? root.sc(root.isCompact ? 3 : 4) : root.sc(root.isCompact ? 5 : 6)

                    Rectangle {
                        id: recDot
                        width: root.sc(root.isBrutal ? (root.isCompact ? 7 : 8) : (root.isCompact ? 8 : 10))
                        height: width
                        radius: width * 0.5
                        color: root.isBrutal
                            ? root.brutalRecDotFill
                            : (root.isCompact ? Qt.lighter(ThemeBackend.red, 1.08) : ThemeBackend.red)
                        border.width: root.isBrutal ? 1.4 : 0
                        border.color: root.brutalInk

                        SequentialAnimation on opacity {
                            running: root.showRecording
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.3; duration: 600; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1.0; duration: 600; easing.type: Easing.InOutSine }
                        }
                    }

                    Text {
                        id: recText
                        text: root.shownRecTime
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.isBrutal
                            ? (root.isVertical ? root.sc(root.isCompact ? 9.5 : 10.5) : root.sc(root.isCompact ? 10.5 : 11.5))
                            : (root.isVertical ? root.sc(root.isCompact ? 11 : 12) : root.sc(root.isCompact ? 13 : 14))
                        font.weight: root.isBrutal ? Font.Black : Font.Bold
                        color: root.isBrutal
                            ? root.brutalInk
                            : (root.isCompact ? Qt.lighter(ThemeBackend.red, 1.08) : ThemeBackend.red)
                    }
                }
            }

            // Timer entries
            AxisFlow {
                id: timerLayout
                vertical: root.isVertical
                horizontalItemAlignment: Grid.AlignHCenter
                verticalItemAlignment: Grid.AlignVCenter
                spacing: root.innerSpacing
                visible: root.showTimers

                Repeater {
                    model: root.effectiveTimerEntries

                    Item {
                        id: timerItem
                        required property var modelData
                        readonly property color entryColor: modelData.colorType === "green" ? root.greenColor : ThemeBackend.mauve
                        readonly property color brutalFill: modelData.colorType === "green" ? root.brutalTimerGreenFill : root.brutalTimerAltFill

                        readonly property real plateW: timerContent.implicitWidth + (root.brutalPadX + root.brutalBorder) * 2
                        readonly property real plateH: timerContent.implicitHeight + (root.brutalPadY + root.brutalBorder) * 2

                        implicitWidth: root.isBrutal ? (plateW + root.brutalShadow) : timerContent.implicitWidth
                        implicitHeight: root.isBrutal ? (plateH + root.brutalShadow) : timerContent.implicitHeight
                        width: implicitWidth
                        height: implicitHeight

                        // Hard drop shadow (គ្មាន Blur)
                        Rectangle {
                            visible: root.isBrutal
                            x: root.brutalShadow
                            y: root.brutalShadow
                            width: timerItem.plateW
                            height: timerItem.plateH
                            radius: root.brutalRadius
                            color: root.brutalInk
                        }

                        // Pastel Neo-Brutal timer plate
                        Rectangle {
                            visible: root.isBrutal
                            x: 0
                            y: 0
                            width: timerItem.plateW
                            height: timerItem.plateH
                            radius: root.brutalRadius
                            color: timerItem.brutalFill
                            border.width: root.brutalBorder
                            border.color: root.brutalInk
                            Behavior on color { ColorAnimation { duration: 200 } }
                        }

                        AxisFlow {
                            id: timerContent
                            x: root.isBrutal ? (root.brutalBorder + root.brutalPadX) : 0
                            y: root.isBrutal ? (root.brutalBorder + root.brutalPadY) : 0
                            vertical: root.isVertical
                            horizontalItemAlignment: Grid.AlignHCenter
                            verticalItemAlignment: Grid.AlignVCenter
                            spacing: root.isVertical ? root.sc(root.isCompact ? 3 : 4) : root.sc(root.isCompact ? 5 : 6)

                            Text {
                                text: timerItem.modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.isBrutal
                                    ? (root.isVertical ? root.sc(root.isCompact ? 10 : 11) : root.sc(root.isCompact ? 10.5 : 11.5))
                                    : (root.isVertical ? root.sc(root.isCompact ? 10 : 11) : root.sc(root.isCompact ? 11 : 12))
                                color: root.isBrutal
                                    ? root.brutalInk
                                    : (root.isCompact ? Qt.lighter(timerItem.entryColor, 1.08) : timerItem.entryColor)
                                Behavior on color { ColorAnimation { duration: 250 } }
                            }

                            Text {
                                text: timerItem.modelData.time
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.isBrutal
                                    ? (root.isVertical ? root.sc(root.isCompact ? 9.5 : 10.5) : root.sc(root.isCompact ? 10.5 : 11.5))
                                    : (root.isVertical ? root.sc(root.isCompact ? 11 : 12) : root.sc(root.isCompact ? 13 : 14))
                                font.weight: root.isBrutal ? Font.Black : Font.Bold
                                color: root.isBrutal
                                    ? root.brutalInk
                                    : (root.isCompact ? Qt.lighter(timerItem.entryColor, 1.08) : timerItem.entryColor)
                                Behavior on color { ColorAnimation { duration: 250 } }
                            }
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: syncRecordingSubscription()

    Component.onDestruction: {
        if (recSubscribed) RecordingState.unsubscribe();
    }
}