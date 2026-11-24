pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "../"

Item {
    id: root
    focus: true

    readonly property bool benchOpen: OverlayController.isVisible
    readonly property real d: OverlayLook.d

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (strip.choosingRecord)
                strip.choosingRecord = false;
            else
                OverlayController.hide();
            event.accepted = true;
        }
    }

    Rectangle {
        id: scrim
        anchors.fill: parent
        color: OverlayLook.scrim
        opacity: root.benchOpen && Config.getSetting("overlay.darkenScreen", true)
            ? Number(Config.getSetting("overlay.scrimDim", 35)) / 100 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: OverlayLook.scrimDuration; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: desk
        anchors.fill: parent
        enabled: root.benchOpen
        property bool putAway: false
        onPressed: mouse => {
            desk.putAway = strip.choosingRecord;
            if (desk.putAway) {
                strip.choosingRecord = false;
                mouse.accepted = true;
                return;
            }
            const inStrip = mouse.x >= strip.x && mouse.x <= strip.x + strip.width && mouse.y >= strip.y && mouse.y <= strip.y + strip.height;
            const onTool = OverlayContext.plates("").some(r => mouse.x >= r.x && mouse.x <= r.x + r.w && mouse.y >= r.y && mouse.y <= r.y + r.h);
            mouse.accepted = !inStrip && !onTool;
        }
        onClicked: if (!desk.putAway) OverlayController.hide()
    }

    Item {
        id: canvas
        anchors.fill: parent

        Repeater {
            model: ScriptModel {
                values: OverlayContext.openIds.map(identifier => OverlayContext.info(identifier)).filter(w => w !== null)
                objectProp: "identifier"
            }
            delegate: OverlayWidgetDelegateChooser {}
        }

        Rectangle {
            visible: OverlayContext.guideX >= 0
            x: Math.round(OverlayContext.guideX)
            width: 1
            height: parent.height
            z: 200000
            color: OverlayLook.alpha(OverlayLook.colPrimary, 0.75)
        }
        Rectangle {
            visible: OverlayContext.guideY >= 0
            y: Math.round(OverlayContext.guideY)
            height: 1
            width: parent.width
            z: 200000
            color: OverlayLook.alpha(OverlayLook.colPrimary, 0.75)
        }
    }

    property var targetScreen: null

    readonly property bool avoidBar: OverlayContext.avoidBar
    readonly property string taskbarPosition: OverlayContext.taskbarPosition
    readonly property real barGap: Math.round(OverlayContext.barGap * root.d)

    readonly property var barWin: (root.targetScreen && typeof ShellSurfaces !== "undefined" && ShellSurfaces.bars)
        ? (ShellSurfaces.bars[root.targetScreen.name] ?? null) : null
    readonly property string barPos: barWin ? barWin.barPosition : String(Config.getSetting("bar.position", "top"))
    readonly property bool barVisible: barWin
        ? (barWin.visible && (!barWin.autohide || barWin.isRevealed))
        : (Config.getSetting("bar.autohide", false) !== true)

    readonly property real fallbackBarThickness: {
        const rawH = Number(Config.getSetting("bar.height", 40));
        const clamped = Math.max(28, Math.min(48, isFinite(rawH) ? rawH : 40));
        const scaled = (typeof Scaler !== "undefined" && Scaler.s) ? Math.round(Scaler.s(clamped)) : clamped;
        const style = Config.getSetting("bar.style", "modular");
        const isFill = style === "fill" || (style && typeof style === "object" && style.fill);
        const pad = isFill ? 0 : ((typeof Scaler !== "undefined" && Scaler.s) ? Math.round(Scaler.s(4)) : 4);
        return scaled + pad;
    }

    readonly property real barTopInset: (root.avoidBar && root.barVisible && root.barPos === "top")
        ? (barWin ? (barWin.margins.top + barWin.barHeight + (barWin.autohide ? barWin.edgePadding : 0)) : root.fallbackBarThickness)
        : 0
    readonly property real barBottomInset: (root.avoidBar && root.barVisible && root.barPos === "bottom")
        ? (barWin ? (barWin.margins.bottom + barWin.barHeight + (barWin.autohide ? barWin.edgePadding : 0)) : root.fallbackBarThickness)
        : 0
    readonly property real barLeftInset: (root.avoidBar && root.barVisible && root.barPos === "left")
        ? (barWin ? (barWin.margins.left + barWin.barHeight + (barWin.autohide ? barWin.edgePadding : 0)) : root.fallbackBarThickness)
        : 0
    readonly property real barRightInset: (root.avoidBar && root.barVisible && root.barPos === "right")
        ? (barWin ? (barWin.margins.right + barWin.barHeight + (barWin.autohide ? barWin.edgePadding : 0)) : root.fallbackBarThickness)
        : 0

    readonly property real edgePad: Math.round(16 * root.d)
    readonly property real stripTopY: root.barTopInset > 0
        ? (root.barTopInset + root.barGap)
        : Math.max(root.edgePad, root.barGap)
    readonly property real stripBottomMargin: root.barBottomInset > 0
        ? (root.barBottomInset + root.barGap)
        : Math.max(root.edgePad, root.barGap)
    readonly property real stripRestY: root.taskbarPosition === "bottom"
        ? (root.height - strip.height - root.stripBottomMargin)
        : root.stripTopY

    OverlayTaskbar {
        id: strip
        property real shown: root.benchOpen ? 1 : 0
        Behavior on shown { NumberAnimation { duration: OverlayLook.openDuration; easing.type: Easing.OutCubic } }
        openUpward: root.taskbarPosition === "bottom"
        x: Math.round(root.barLeftInset + Math.max(0, (root.width - root.barLeftInset - root.barRightInset - strip.width) / 2))
        y: root.stripRestY + (root.taskbarPosition === "bottom" ? (1 - strip.shown) * Math.round(14 * root.d) : -(1 - strip.shown) * Math.round(14 * root.d))
        opacity: strip.shown
        visible: strip.shown > 0.01
    }

    Binding { target: OverlayContext; property: "barTopInset"; value: root.barTopInset }
    Binding { target: OverlayContext; property: "barBottomInset"; value: root.barBottomInset }
    Binding { target: OverlayContext; property: "barLeftInset"; value: root.barLeftInset }
    Binding { target: OverlayContext; property: "barRightInset"; value: root.barRightInset }
    Binding {
        target: OverlayContext
        property: "deskTop"
        value: root.taskbarPosition === "top"
            ? (root.stripTopY + strip.height + Math.round(16 * root.d))
            : (root.barTopInset + Math.round(20 * root.d))
    }
    Binding {
        target: OverlayContext
        property: "deskBottom"
        value: root.taskbarPosition === "bottom"
            ? (root.stripBottomMargin + strip.height + Math.round(16 * root.d))
            : (root.barBottomInset + Math.round(20 * root.d))
    }
    Binding { target: OverlayContext; property: "deskLeft"; value: root.barLeftInset + Math.round(20 * root.d) }
    Binding { target: OverlayContext; property: "deskRight"; value: root.barRightInset + Math.round(20 * root.d) }
}
