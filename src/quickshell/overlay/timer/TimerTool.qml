pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

StyledOverlayWidget {
    id: root
    resizable: false

    readonly property var modes: [
        { value: 0, label: "Timer" },
        { value: 1, label: "Stopwatch" },
        { value: 2, label: "Focus" }
    ]
    readonly property int mode: Math.max(0, Math.min(2, root.persistentStateEntry?.tabIndex ?? FocusTimer.activeMode))
    readonly property bool hud: root.actuallyPinned && !root.benchOpen

    readonly property var presets: [60000, 300000, 600000, 1500000, 2700000]
    options: [
        { key: "overlay.timer.focusMin", label: "Focus length", fallback: 25,
            choices: [15, 25, 45, 50].map(m => ({ value: m, label: m + " min" })) },
        { key: "overlay.timer.breakMin", label: "Break length", fallback: 5,
            choices: [5, 10, 15].map(m => ({ value: m, label: m + " min" })) }
    ]

    readonly property int cfgFocusMin: Number(Config.getSetting("overlay.timer.focusMin", 25))
    readonly property int cfgBreakMin: Number(Config.getSetting("overlay.timer.breakMin", 5))
    onCfgFocusMinChanged: if (FocusTimer.stateLoaded && FocusTimer.pomoWorkLimit !== cfgFocusMin) FocusTimer.pomoWorkLimit = cfgFocusMin
    onCfgBreakMinChanged: if (FocusTimer.stateLoaded && FocusTimer.pomoShortBreakLimit !== cfgBreakMin) FocusTimer.pomoShortBreakLimit = cfgBreakMin

    function clock(ms: real): string {
        const s = Math.max(0, Math.floor(ms / 1000));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = String(s % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + sec : m + ":" + sec;
    }

    readonly property bool ticking: root.mode === 0 ? FocusTimer.isTimerRunning
        : root.mode === 1 ? FocusTimer.isStopwatchRunning
        : FocusTimer.isPomoRunning

    readonly property bool paused: root.mode === 0 ? (!FocusTimer.isTimerRunning && !FocusTimer.isTimerIdle && FocusTimer.timerRemainingMs > 0)
        : root.mode === 1 ? (!FocusTimer.isStopwatchRunning && FocusTimer.swDisplayMs > 0)
        : (!FocusTimer.isPomoRunning && FocusTimer.pomoRemainingMs < root.pomoTotalMs && FocusTimer.pomoRemainingMs > 0)

    readonly property bool countdownDone: !FocusTimer.isTimerRunning && FocusTimer.timerRemainingMs <= 0
    readonly property real pomoTotalMs: (FocusTimer.pomoState === 2 ? FocusTimer.pomoLongBreakLimit
        : FocusTimer.pomoState === 1 ? FocusTimer.pomoShortBreakLimit
        : FocusTimer.pomoWorkLimit) * 60 * 1000

    readonly property string figure: root.mode === 0 ? root.clock(FocusTimer.timerRemainingMs)
        : root.mode === 1 ? root.clock(FocusTimer.swDisplayMs)
        : root.clock(FocusTimer.pomoRemainingMs)

    readonly property real progress: root.mode === 0 ? FocusTimer.timerRemainingMs / Math.max(1, FocusTimer.timerPresetMs)
        : root.mode === 1 ? ((Math.floor(FocusTimer.swDisplayMs / 1000)) % 60) / 60
        : FocusTimer.pomoRemainingMs / Math.max(1, root.pomoTotalMs)

    readonly property string caption: root.mode === 0 && root.countdownDone ? "Time's up"
        : root.paused ? "Paused"
        : root.mode !== 2 ? ""
        : FocusTimer.pomoState === 2 ? "Long break"
        : FocusTimer.pomoState === 1 ? "Break" : "Focus"

    readonly property color ringColor: root.mode === 2 && FocusTimer.pomoState !== 0 ? OverlayLook.colSuccess
        : root.mode === 0 && root.countdownDone ? OverlayLook.colError : OverlayLook.colPrimary

    function toggle(): void {
        if (root.mode === 0 && root.countdownDone) FocusTimer.resetTimer();
        FocusTimer.toggleMode(root.mode);
    }

    function reset(): void {
        if (root.mode === 0) FocusTimer.resetTimer();
        else if (root.mode === 1) {
            if (FocusTimer.isStopwatchRunning) FocusTimer.toggleMode(1);
            FocusTimer.stopwatchLapOrReset();
        } else {
            FocusTimer.pomoTargetEpoch = 0;
            FocusTimer.pomoRemainingMs = root.pomoTotalMs;
            FocusTimer.saveState();
            FocusTimer.updateExportedState();
        }
    }

    function pickMode(value: int): void {
        OverlayContext.setEntryProp(root.identifier, "tabIndex", value);
        FocusTimer.setActiveMode(value);
    }

    contentItem: Item {
        id: body
        anchors.fill: parent
        implicitWidth: Math.round(260 * root.d)
        implicitHeight: column.implicitHeight

        ColumnLayout {
            id: column
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            spacing: Math.round(12 * root.d)

            Item {
                id: dial
                readonly property int size: Math.round(188 * root.d)
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: Math.round(4 * root.d)
                implicitWidth: dial.size
                implicitHeight: dial.size

                OverlayCircularProgress {
                    anchors.fill: parent
                    lineWidth: Math.round(8 * root.d)
                    value: Math.max(0, Math.min(1, root.progress))
                    colPrimary: root.ringColor
                    colSecondary: OverlayLook.colRecessed
                }

                WheelHandler {
                    enabled: root.mode === 0 && !FocusTimer.isTimerRunning
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => {
                        const steps = Math.round(event.angleDelta.y / 120);
                        if (steps !== 0) {
                            const nextMs = Math.max(60000, Math.min(3600000, FocusTimer.timerPresetMs + steps * 60000));
                            FocusTimer.setTimerPreset(nextMs);
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: Math.round(2 * root.d)
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: text.length > 0
                        text: root.caption
                        color: root.mode === 0 && root.countdownDone ? OverlayLook.colError : OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeMeta
                        font.weight: Font.DemiBold
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        Text {
                            id: figureText
                            text: root.figure
                            color: OverlayLook.colOnLayer1
                            opacity: root.paused ? 0.6 : 1
                            font.family: OverlayLook.fontNumbers
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: Math.round(OverlayLook.typeFigure * 1.45)
                            font.weight: Font.DemiBold
                        }
                        Text {
                            visible: root.mode === 1
                            anchors.baseline: figureText.baseline
                            text: "." + String(Math.floor((FocusTimer.swDisplayMs % 1000) / 10)).padStart(2, "0")
                            color: OverlayLook.colSubtext
                            font.family: OverlayLook.fontNumbers
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: OverlayLook.typeLabel
                            font.weight: Font.DemiBold
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: text.length > 0
                        text: root.mode === 0 ? (FocusTimer.isTimerRunning ? "of " + root.clock(FocusTimer.timerPresetMs) : "")
                            : root.mode === 1 ? ((FocusTimer.swLapData?.length ?? 0) > 0 ? "Lap " + (FocusTimer.swLapData.length + 1) : "")
                            : ""
                        color: OverlayLook.colFaint
                        font.family: OverlayLook.fontMain
                        font.pixelSize: OverlayLook.typeFootnote
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.mode === 2
                        topPadding: Math.round(4 * root.d)
                        spacing: Math.round(5 * root.d)
                        Repeater {
                            model: FocusTimer.pomoTargetSessions
                            Rectangle {
                                required property int index
                                readonly property bool done: index < FocusTimer.pomoSessionsCount
                                readonly property bool now: index === FocusTimer.pomoSessionsCount && FocusTimer.pomoState === 0
                                width: Math.round((now ? 14 : 6) * root.d)
                                height: Math.round(6 * root.d)
                                radius: height / 2
                                color: done || now ? root.ringColor : OverlayLook.colRecessed
                                Behavior on width { NumberAnimation { duration: OverlayLook.moveDuration; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }

            OverlaySegments {
                Layout.fillWidth: true
                visible: root.mode === 0 && !FocusTimer.isTimerRunning && !root.hud
                options: root.presets.map(ms => ({ value: ms, label: (ms / 60000) + " min" }))
                current: FocusTimer.timerPresetMs
                accessibleName: "Length"
                onPicked: value => FocusTimer.setTimerPreset(value)
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: Math.round(14 * root.d)
                OverlayButton {
                    Layout.alignment: Qt.AlignVCenter
                    filled: true
                    glyph: "restart_alt"
                    tip: "Reset"
                    enabled: root.ticking || root.paused || (root.mode === 1 && FocusTimer.swDisplayMs > 0) || (root.mode === 0 && root.countdownDone)
                    onClicked: root.reset()
                }
                OverlayButton {
                    Layout.alignment: Qt.AlignVCenter
                    strong: true
                    size: Math.round(48 * root.d)
                    glyph: root.ticking ? "pause" : "play_arrow"
                    tip: root.ticking ? "Pause" : root.paused ? "Resume" : "Start"
                    onClicked: root.toggle()
                }
                OverlayButton {
                    Layout.alignment: Qt.AlignVCenter
                    filled: true
                    readonly property bool applies: root.mode === 1 ? FocusTimer.isStopwatchRunning : root.mode === 0 && FocusTimer.isTimerRunning
                    opacity: applies ? 1 : 0
                    enabled: applies && root.ticking
                    glyph: root.mode === 1 ? "flag" : "more_time"
                    tip: root.mode === 1 ? "Lap" : "One minute more"
                    onClicked: {
                        if (root.mode === 1) {
                            FocusTimer.stopwatchLapOrReset();
                        } else {
                            FocusTimer.timerTargetEpoch += 60000;
                            FocusTimer.timerPresetMs += 60000;
                            FocusTimer.saveState();
                        }
                    }
                }
            }

            OverlaySegments {
                Layout.fillWidth: true
                visible: !root.hud
                options: root.modes
                current: root.mode
                accessibleName: "Mode"
                onPicked: value => root.pickMode(value)
            }
        }
    }
}
