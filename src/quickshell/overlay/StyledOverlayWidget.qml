pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"

Item {
    id: root

    required property Item contentItem
    required property var modelData
    readonly property string identifier: root.modelData.identifier
    readonly property string materialSymbol: root.modelData.materialSymbol ?? "widgets"
    property string title: root.modelData.title ?? root.identifier
    property string fact: ""
    property color factColor: OverlayLook.colSubtext
    property string titlebarActionSymbol: ""
    property string titlebarActionTooltip: ""
    signal titlebarActionClicked()
    property bool showCenterButton: false
    property bool showClickabilityButton: true
    property bool resizable: true
    property bool hudPlate: true
    property bool hudFades: true
    property real panelOpacityOverride: -1
    property real minimumWidth: root.contentItem.implicitWidth
    property real minimumHeight: root.contentItem.implicitHeight
    property real aspectRatio: 0
    readonly property bool keepsShape: root.resizable && root.aspectRatio > 0

    property var options: []
    property bool tuning: false
    readonly property real tuneW: root.tuning ? tunePage.implicitWidth : 0
    readonly property real tuneH: root.tuning ? tunePage.implicitHeight : 0

    readonly property var persistentStateEntry: OverlayContext.widgetStates[root.identifier] ?? OverlayContext.entry(root.identifier)
    readonly property bool pinned: root.persistentStateEntry?.pinned ?? false
    readonly property bool clickthrough: root.persistentStateEntry?.clickthrough ?? true
    readonly property bool benchOpen: OverlayController.isVisible
    onBenchOpenChanged: if (!root.benchOpen) root.tuning = false
    property bool dismissing: false
    readonly property bool actuallyPinned: root.pinned && !root.dismissing
    readonly property bool actuallyClickable: root.actuallyPinned && !root.clickthrough

    readonly property real d: OverlayLook.d
    readonly property real resizeMargin: 8
    readonly property real padding: Math.round(10 * root.d)
    readonly property real plateRadius: OverlayLook.plateRadius
    readonly property real contentRadius: Math.max(4, root.plateRadius - root.padding)
    readonly property real headerHeight: Math.round(44 * root.d)
    property real footerT: root.pinned && (root.hudPlate || root.showClickabilityButton) ? 1 : 0
    Behavior on footerT { NumberAnimation { duration: OverlayLook.morphDuration; easing.type: Easing.OutCubic } }
    readonly property real footerHeight: Math.round(root.footerT * 44 * root.d)
    readonly property real canvasW: root.parent ? root.parent.width : 0
    readonly property real canvasH: root.parent ? root.parent.height : 0
    readonly property real chromeW: 2 * (root.resizeMargin + root.padding)
    readonly property real chromeH: 2 * root.resizeMargin + root.headerHeight + root.padding + root.footerHeight

    readonly property real savedW: root.resizable ? (root.persistentStateEntry?.width ?? 0) : 0
    readonly property real shapeW: root.keepsShape ? root.fitShape(root.savedW > 0 ? root.savedW : root.contentItem.implicitWidth) : 0
    readonly property real contentW: Math.round(root.resizing ? root.liveW
        : root.keepsShape ? Math.max(root.shapeW, root.tuneW)
        : root.fitW(root.savedW))
    readonly property real contentH: Math.round(root.resizing ? root.liveH
        : root.tuning ? root.tuneH
        : root.keepsShape ? root.shapeW / root.aspectRatio
        : root.fitH(root.resizable ? (root.persistentStateEntry?.height ?? 0) : 0))

    function fitW(w: real): real { return Math.max(root.minimumWidth, root.tuneW, root.canvasW > 0 ? Math.min(w, root.canvasW - root.chromeW) : w); }
    function fitH(h: real): real { return Math.max(root.minimumHeight, root.canvasH > 0 ? Math.min(h, root.canvasH - root.chromeH) : h); }
    function fitShape(w: real): real {
        const most = root.canvasW > 0 ? Math.min(root.canvasW - root.chromeW, (root.canvasH - root.chromeH) * root.aspectRatio) : w;
        return Math.max(Math.min(root.minimumWidth, most), Math.min(w, most));
    }
    function scaleBy(factor: real): void {
        const w = root.fitShape(root.contentW * factor);
        root.save(root.x, root.y, w, w / root.aspectRatio);
    }

    readonly property real plateX: root.x + root.resizeMargin
    readonly property real plateY: root.y + root.resizeMargin
    readonly property real plateW: root.width - 2 * root.resizeMargin
    readonly property real plateH: root.height - 2 * root.resizeMargin

    readonly property real hudX: root.plateX
    readonly property real hudY: root.plateY + root.headerHeight - root.padding
    readonly property real hudW: root.plateW
    readonly property real hudH: root.contentH + 2 * root.padding

    implicitWidth: root.contentW + root.chromeW
    implicitHeight: root.contentH + root.chromeH
    width: root.implicitWidth
    height: root.implicitHeight

    property bool moving: false
    property bool resizing: false
    property bool settled: false
    property bool putBack: false
    property real liveX: 0
    property real liveY: 0
    property real liveW: 0
    property real liveH: 0
    property var _start: ({})
    readonly property real placedX: Math.max(
        OverlayContext.barLeftInset,
        Math.min(root.persistentStateEntry?.x ?? 0, Math.max(OverlayContext.barLeftInset, root.canvasW - OverlayContext.barRightInset - root.width))
    )
    readonly property real placedY: Math.max(
        OverlayContext.barTopInset,
        Math.min(root.persistentStateEntry?.y ?? 0, Math.max(OverlayContext.barTopInset, root.canvasH - OverlayContext.barBottomInset - root.height))
    )
    x: Math.round(root.moving || root.resizing ? root.liveX : root.placedX)
    y: Math.round(root.moving || root.resizing ? root.liveY : root.placedY)

    Behavior on x {
        enabled: root.settled && !root.moving && !root.resizing
        NumberAnimation { duration: OverlayLook.moveDuration; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: root.settled && !root.moving && !root.resizing
        NumberAnimation { duration: OverlayLook.moveDuration; easing.type: Easing.OutCubic }
    }
    z: (OverlayContext.stack[root.identifier] ?? 0) + (root.moving || root.resizing ? 100000 : 0)

    property real appear: 0
    readonly property bool wantShown: (root.benchOpen || root.actuallyPinned) && !root.dismissing
    onWantShownChanged: appearKick.restart()
    Timer { id: appearKick; interval: 0; onTriggered: root.animateAppear() }

    function animateAppear(): void {
        appearAnim.stop();
        const show = root.wantShown;
        const order = Math.max(0, OverlayContext.openIds.indexOf(root.identifier));
        appearPause.duration = show && OverlayContext.justOpened() ? Math.min(120, order * 18) : 0;
        appearNumber.to = show ? 1 : 0;
        appearNumber.duration = show ? OverlayLook.openDuration : OverlayLook.closeDuration;
        appearAnim.start();
    }

    SequentialAnimation {
        id: appearAnim
        PauseAnimation { id: appearPause; duration: 0 }
        NumberAnimation { id: appearNumber; target: root; property: "appear"; easing.type: Easing.OutCubic }
        onFinished: if (root.dismissing) removeTimer.start()
    }
    Timer { id: removeTimer; interval: 0; onTriggered: OverlayContext.setOpen(root.identifier, false) }

    property real chrome: root.benchOpen ? 1 : 0
    Behavior on chrome { NumberAnimation { duration: OverlayLook.openDuration; easing.type: Easing.OutCubic } }
    readonly property real hudMorph: root.actuallyPinned ? 1 - root.chrome : 0

    property real previewBackground: -1
    readonly property real benchAlpha: {
        const o = Number(root.panelOpacityOverride);
        const v = isFinite(o) && o >= 0 ? o : Number(Config.getSetting("overlay.backgroundOpacity", 0.92));
        return Math.max(0, Math.min(1, isFinite(v) ? v : 0.92));
    }
    readonly property real ownBackground: {
        const v = Number(root.persistentStateEntry?.background ?? -1);
        return isFinite(v) && v >= 0 ? Math.min(1, v) : -1;
    }
    readonly property real hudAlpha: !root.hudPlate ? 0 : root.ownBackground >= 0 ? root.ownBackground : root.benchAlpha
    readonly property real plateAlpha: root.previewBackground >= 0 ? root.previewBackground
        : root.benchAlpha + (root.hudAlpha - root.benchAlpha) * root.hudMorph

    property real hudFade: root.hudFades && root.actuallyPinned && !root.benchOpen && root.clickthrough
        ? Number(Config.getSetting("overlay.clickthroughOpacity", 0.8)) : 1
    Behavior on hudFade { NumberAnimation { duration: OverlayLook.openDuration; easing.type: Easing.OutCubic } }

    visible: root.appear > 0.001
    opacity: root.appear * root.hudFade
    scale: OverlayLook.zoom ? 0.96 + 0.04 * root.appear : 1

    onActuallyPinnedChanged: OverlayContext.pin(root.identifier, root.actuallyPinned)
    onActuallyClickableChanged: OverlayContext.registerClickableWidget(root, root.actuallyClickable)
    Component.onCompleted: {
        OverlayContext.registerTool(root.identifier, root);
        OverlayContext.pin(root.identifier, root.actuallyPinned);
        OverlayContext.registerClickableWidget(root, root.actuallyClickable);
        appearKick.restart();
        placeTimer.start();
    }
    Component.onDestruction: {
        OverlayContext.registerClickableWidget(root, false);
        if (OverlayContext.unregisterTool(root.identifier, root))
            OverlayContext.pin(root.identifier, false);
    }

    Timer {
        id: placeTimer
        interval: 10
        onTriggered: {
            const e = root.persistentStateEntry;
            if (e && (e.x < 0 || e.y < 0) && root.canvasW > 0) {
                if (root.showCenterButton)
                    root.center();
                else
                    root.placeAt(OverlayContext.findSpot(root.plateW, root.plateH, OverlayContext.plates(root.identifier), root.canvasW, root.canvasH));
            }
            root.settled = true;
        }
    }

    function dismiss(): void {
        if (root.dismissing) return;
        root.dismissing = true;
        if (!root.visible) removeTimer.start();
    }
    function close(): void { root.dismiss(); }
    function togglePinned(): void { OverlayContext.setEntryProp(root.identifier, "pinned", !root.pinned); }
    function toggleClickthrough(): void { OverlayContext.setEntryProp(root.identifier, "clickthrough", !root.clickthrough); }
    function save(xPos: real, yPos: real, w: real, h: real): void {
        OverlayContext.updateEntryProps(root.identifier, {
            x: Math.round(xPos),
            y: Math.round(yPos),
            width: root.resizable ? Math.round(w) : 0,
            height: root.resizable ? Math.round(h) : 0
        });
    }
    function placeAt(spot: var): void { root.save(spot.x - root.resizeMargin, spot.y - root.resizeMargin, root.contentW, root.contentH); }
    function center(): void {
        const cx = root.resizeMargin + root.padding + root.contentW / 2;
        const cy = root.resizeMargin + root.headerHeight + root.contentH / 2;
        root.save(root.canvasW / 2 - cx, root.canvasH / 2 - cy, root.contentW, root.contentH);
    }

    // Move with snapping
    function beginMove(): void {
        OverlayContext.raise(root.identifier);
        root._start = { x: root.x, y: root.y };
        root.liveX = root.x;
        root.liveY = root.y;
        root.putBack = false;
        root.moving = true;
    }

    function snapAxis(pos: real, size: real, span: real, otherPos: real, otherSize: real, others: var, horizontal: bool): var {
        const edge = Math.round(16 * root.d);
        const gap = Math.round(12 * root.d);
        const reach = 10;
        let best = null;
        const consider = (value, line) => {
            const dist = Math.abs(pos - value);
            if (dist <= reach && (best === null || dist < best.dist))
                best = { value: value, line: line, dist: dist };
        };
        consider(edge, edge);
        consider(span - edge - size, span - edge);
        consider(Math.round((span - size) / 2), Math.round(span / 2));
        for (const o of others) {
            const a = horizontal ? o.x : o.y;
            const s = horizontal ? o.w : o.h;
            const b = horizontal ? o.y : o.x;
            const bs = horizontal ? o.h : o.w;
            consider(a, a);
            consider(a + s - size, a + s);
            if (otherPos < b + bs + 40 && otherPos + otherSize > b - 40) {
                consider(a + s + gap, a + s + gap / 2);
                consider(a - gap - size, a - gap / 2);
            }
        }
        return best;
    }

    function moveTo(px: real, py: real): void {
        const m = root.resizeMargin;
        let bx = px + m;
        let by = py + m;
        const others = OverlayContext.plates(root.identifier);
        const sx = root.snapAxis(bx, root.plateW, root.canvasW, by, root.plateH, others, true);
        const sy = root.snapAxis(by, root.plateH, root.canvasH, bx, root.plateW, others, false);
        if (sx) bx = sx.value;
        if (sy) by = sy.value;
        OverlayContext.guideX = sx ? sx.line : -1;
        OverlayContext.guideY = sy ? sy.line : -1;
        bx = Math.max(OverlayContext.barLeftInset, Math.min(bx, Math.max(OverlayContext.barLeftInset, root.canvasW - OverlayContext.barRightInset - root.plateW)));
        by = Math.max(OverlayContext.barTopInset, Math.min(by, Math.max(OverlayContext.barTopInset, root.canvasH - OverlayContext.barBottomInset - root.plateH)));
        root.liveX = Math.round(bx - m);
        root.liveY = Math.round(by - m);
    }

    function endMove(): void {
        OverlayContext.guideX = -1;
        OverlayContext.guideY = -1;
        if (!root.putBack)
            root.save(root.liveX, root.liveY, root.contentW, root.contentH);
        root.putBack = false;
        root.moving = false;
    }

    function beginResize(xDir: int, yDir: int, px: real, py: real): void {
        OverlayContext.raise(root.identifier);
        root._start = { x: root.x, y: root.y, w: root.contentW, h: root.contentH, px: px, py: py, xDir: xDir, yDir: yDir };
        root.liveX = root.x;
        root.liveY = root.y;
        root.liveW = root.contentW;
        root.liveH = root.contentH;
        root.putBack = false;
        root.resizing = true;
    }

    function resizeTo(px: real, py: real): void {
        const s = root._start;
        let w = s.w, h = s.h, x = s.x, y = s.y;
        if (root.keepsShape) {
            const a = root.aspectRatio;
            const fromX = s.xDir !== 0 ? s.w + (px - s.px) * s.xDir : -1;
            const fromY = s.yDir !== 0 ? (s.h + (py - s.py) * s.yDir) * a : -1;
            const want = fromX < 0 ? fromY : fromY < 0 ? fromX : Math.abs(fromX - s.w) >= Math.abs(fromY - s.w) ? fromX : fromY;
            const most = Math.min(s.xDir < 0 ? s.x + s.w : root.canvasW - root.chromeW - s.x,
                (s.yDir < 0 ? s.y + s.h : root.canvasH - root.chromeH - s.y) * a);
            w = Math.max(Math.min(root.minimumWidth, most), Math.min(want, most));
            h = w / a;
            x = s.xDir < 0 ? s.x + s.w - w : s.x;
            y = s.yDir < 0 ? s.y + s.h - h : s.y;
        } else if (s.xDir !== 0) {
            w = Math.max(root.minimumWidth, s.w + (px - s.px) * s.xDir);
            if (s.xDir < 0) {
                x = s.x + s.w - w;
                if (x < 0) { w += x; x = 0; }
            } else {
                w = Math.min(w, root.canvasW - root.chromeW - x);
            }
        }
        if (!root.keepsShape && s.yDir !== 0) {
            h = Math.max(root.minimumHeight, s.h + (py - s.py) * s.yDir);
            if (s.yDir < 0) {
                y = s.y + s.h - h;
                if (y < 0) { h += y; y = 0; }
            } else {
                h = Math.min(h, root.canvasH - root.chromeH - y);
            }
        }
        root.liveW = Math.round(w);
        root.liveH = Math.round(h);
        root.liveX = Math.round(x);
        root.liveY = Math.round(y);
    }

    function endResize(): void {
        if (!root.resizing) return;
        if (!root.putBack)
            root.save(root.liveX, root.liveY, root.liveW, root.liveH);
        root.putBack = false;
        root.resizing = false;
    }

    DragHandler {
        id: moveHandler
        target: null
        enabled: root.benchOpen && !root.resizing
        acceptedButtons: Qt.LeftButton
        grabPermissions: PointerHandler.TakeOverForbidden
        cursorShape: Qt.ClosedHandCursor
        onActiveChanged: moveHandler.active ? root.beginMove() : root.endMove()
        onActiveTranslationChanged: {
            if (moveHandler.active)
                root.moveTo(root._start.x + moveHandler.activeTranslation.x, root._start.y + moveHandler.activeTranslation.y);
        }
    }
    HoverHandler { id: hover }

    OverlayPlate {
        id: plate
        x: root.resizeMargin
        y: root.resizeMargin + root.hudMorph * (root.headerHeight - root.padding)
        width: root.plateW
        height: root.plateH - root.hudMorph * (root.headerHeight - root.padding + root.footerHeight)
        radius: root.plateRadius
        fillOpacity: root.plateAlpha
        screenX: root.x + plate.x
        screenY: root.y + plate.y
    }

    // Header
    Item {
        id: header
        x: root.resizeMargin
        y: root.resizeMargin
        width: root.plateW
        height: root.headerHeight
        opacity: root.chrome
        visible: opacity > 0.01
        HoverHandler { cursorShape: Qt.OpenHandCursor; enabled: root.benchOpen }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.padding + Math.round(4 * root.d)
            anchors.rightMargin: root.padding
            spacing: Math.round(8 * root.d)

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                text: root.materialSymbol
                iconSize: Math.round(18 * root.d)
                fill: 1
                color: OverlayLook.colPrimary
            }
            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.maximumWidth: Math.max(40, header.width * 0.55)
                text: root.title
                elide: Text.ElideRight
                color: OverlayLook.colOnLayer1
                font.family: OverlayLook.fontMain
                font.pixelSize: OverlayLook.typeLabel
                font.weight: Font.DemiBold
            }
            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: true
                text: root.fact
                visible: root.fact.length > 0
                elide: Text.ElideRight
                color: root.factColor
                font.family: OverlayLook.fontNumbers
                font.features: ({ "tnum": 1 })
                font.pixelSize: OverlayLook.typeMeta
            }
            Item { Layout.fillWidth: true; visible: root.fact.length === 0 }

            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: Math.round(2 * root.d)
                OverlayButton {
                    visible: root.titlebarActionSymbol.length > 0
                    size: Math.round(28 * root.d)
                    glyph: root.titlebarActionSymbol
                    tip: root.titlebarActionTooltip
                    onClicked: root.titlebarActionClicked()
                }
                OverlayButton {
                    visible: root.options.length > 0
                    size: Math.round(28 * root.d)
                    glyph: "tune"
                    toggled: root.tuning
                    tip: root.tuning ? "Back" : "Options"
                    onClicked: root.tuning = !root.tuning
                }
                OverlayButton {
                    visible: root.showCenterButton
                    size: Math.round(28 * root.d)
                    glyph: "recenter"
                    tip: "Center"
                    onClicked: root.center()
                }
                OverlayButton {
                    size: Math.round(28 * root.d)
                    glyph: "keep"
                    toggled: root.pinned
                    tip: root.pinned ? "Unpin" : "Pin"
                    onClicked: root.togglePinned()
                }
                OverlayButton {
                    size: Math.round(28 * root.d)
                    glyph: "close"
                    tip: "Close"
                    onClicked: root.dismiss()
                }
            }
        }
    }

    // Content
    Item {
        id: contentHolder
        x: root.resizeMargin + root.padding
        y: root.resizeMargin + root.headerHeight
        width: root.contentW
        height: root.contentH
        children: [root.contentItem]
    }
    Binding {
        target: root.contentItem
        property: "visible"
        value: !root.tuning
    }

    // Options page
    Item {
        id: tunePage
        x: contentHolder.x
        y: contentHolder.y
        width: root.contentW
        height: root.contentH
        visible: root.tuning
        implicitWidth: Math.round(260 * root.d)
        implicitHeight: tuneList.implicitHeight

        Column {
            id: tuneList
            width: parent.width
            spacing: Math.round(10 * root.d)

            Repeater {
                model: root.tuning ? root.options : []
                delegate: Item {
                    id: option
                    required property var modelData
                    readonly property var value: Config.getSetting(option.modelData.key, option.modelData.fallback)
                    readonly property bool toggle: option.modelData.toggle === true
                    width: tunePage.width
                    implicitHeight: option.toggle ? Math.round(32 * root.d) : optionName.implicitHeight + Math.round(6 * root.d) + choices.implicitHeight

                    Text {
                        id: optionName
                        anchors.left: parent.left
                        anchors.right: option.toggle ? onOff.left : parent.right
                        anchors.verticalCenter: option.toggle ? parent.verticalCenter : undefined
                        elide: Text.ElideRight
                        text: option.modelData.label
                        color: option.toggle ? OverlayLook.colOnLayer1 : OverlayLook.colSubtext
                        font.family: OverlayLook.fontMain
                        font.pixelSize: option.toggle ? OverlayLook.typeBody : OverlayLook.typeMeta
                        font.weight: option.toggle ? Font.Normal : Font.DemiBold
                    }
                    OverlaySegments {
                        id: choices
                        visible: !option.toggle
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        options: option.toggle ? [] : option.modelData.choices
                        current: option.value
                        accessibleName: option.modelData.label
                        onPicked: value => Config.setSetting(option.modelData.key, value)
                    }
                    OverlaySwitch {
                        id: onOff
                        visible: option.toggle
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        checked: option.toggle && option.value === true
                        name: option.modelData.label
                        onToggled: Config.setSetting(option.modelData.key, !(option.value === true))
                    }
                }
            }
        }
    }

    // Pinned Footer
    Item {
        id: footer
        x: root.resizeMargin
        y: root.resizeMargin + root.headerHeight + root.contentH + root.padding
        width: root.plateW
        height: root.footerHeight
        opacity: root.chrome * root.footerT
        visible: opacity > 0.01
        clip: true

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: root.padding
            anchors.rightMargin: root.padding
            height: 1
            color: OverlayLook.colHairline
        }
        RowLayout {
            anchors.fill: parent
            anchors.topMargin: 1
            anchors.leftMargin: root.padding + Math.round(4 * root.d)
            anchors.rightMargin: root.padding
            spacing: Math.round(10 * root.d)

            MaterialIcon {
                Layout.alignment: Qt.AlignVCenter
                visible: root.hudPlate
                text: "opacity"
                iconSize: Math.round(16 * root.d)
                color: OverlayLook.colSubtext
            }
            OverlaySlider {
                id: backgroundSlider
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                visible: root.hudPlate
                value: root.hudAlpha
                onMoved: v => root.previewBackground = v
                onCommitted: v => {
                    OverlayContext.setEntryProp(root.identifier, "background", v);
                    root.previewBackground = -1;
                }
            }
            Text {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: Math.round(34 * root.d)
                visible: root.hudPlate
                horizontalAlignment: Text.AlignRight
                text: Math.round((root.previewBackground >= 0 ? root.previewBackground : root.hudAlpha) * 100) + "%"
                color: OverlayLook.colSubtext
                font.family: OverlayLook.fontNumbers
                font.features: ({ "tnum": 1 })
                font.pixelSize: OverlayLook.typeMeta
            }
            Item { Layout.fillWidth: true; visible: !root.hudPlate }
            OverlayButton {
                Layout.alignment: Qt.AlignVCenter
                visible: root.showClickabilityButton
                size: Math.round(28 * root.d)
                glyph: "arrow_selector_tool"
                label: "Clickable"
                tip: "Clickable when pinned"
                toggled: !root.clickthrough
                onClicked: root.toggleClickthrough()
            }
        }
    }

    component ResizeZone: MouseArea {
        id: zone
        required property int xDir
        required property int yDir
        enabled: root.resizable && root.benchOpen && !root.tuning
        hoverEnabled: true
        preventStealing: true
        cursorShape: zone.xDir === 0 ? Qt.SizeVerCursor : zone.yDir === 0 ? Qt.SizeHorCursor
            : zone.xDir === zone.yDir ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
        onPressed: mouse => {
            const p = zone.mapToItem(root.parent, mouse.x, mouse.y);
            root.beginResize(zone.xDir, zone.yDir, p.x, p.y);
        }
        onPositionChanged: mouse => {
            if (!zone.pressed || !root.resizing) return;
            const p = zone.mapToItem(root.parent, mouse.x, mouse.y);
            root.resizeTo(p.x, p.y);
        }
        onReleased: root.endResize()
        onCanceled: root.endResize()
    }

    readonly property real band: root.resizeMargin * 2
    ResizeZone { xDir: -1; yDir: 0; x: 0; y: root.band; width: root.band; height: root.height - root.band * 2 }
    ResizeZone { xDir: 1; yDir: 0; x: root.width - root.band; y: root.band; width: root.band; height: root.height - root.band * 2 }
    ResizeZone { xDir: 0; yDir: -1; x: root.band; y: 0; width: root.width - root.band * 2; height: root.resizeMargin + 3 }
    ResizeZone { xDir: 0; yDir: 1; x: root.band; y: root.height - root.band; width: root.width - root.band * 2; height: root.band }
    ResizeZone { xDir: -1; yDir: -1; x: 0; y: 0; width: root.band; height: root.band }
    ResizeZone { xDir: 1; yDir: -1; x: root.width - root.band; y: 0; width: root.band; height: root.band }
    ResizeZone { xDir: -1; yDir: 1; x: 0; y: root.height - root.band; width: root.band; height: root.band }
    ResizeZone { xDir: 1; yDir: 1; x: root.width - root.band - 6; y: root.height - root.band - 6; width: root.band + 6; height: root.band + 6 }

    Item {
        id: grip
        x: root.width - root.resizeMargin - width - Math.round(5 * root.d)
        y: root.height - root.resizeMargin - height - Math.round(5 * root.d)
        width: Math.round(10 * root.d)
        height: width
        visible: root.resizable && root.benchOpen && !root.tuning
        opacity: hover.hovered || root.resizing ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: OverlayLook.feedbackDuration } }
        Repeater {
            model: [{ m: 0.6, l: 0.8 }, { m: 0.8, l: 0.4 }]
            Rectangle {
                required property var modelData
                width: grip.width * modelData.l * Math.SQRT2
                height: 1.5
                radius: 1
                antialiasing: true
                color: OverlayLook.colFaint
                rotation: -45
                x: grip.width * modelData.m - width / 2
                y: grip.height * modelData.m - height / 2
            }
        }
    }

    Item {
        anchors.fill: parent
        z: 1000
        PointHandler {
            id: touch
            acceptedButtons: Qt.AllButtons
            onActiveChanged: if (touch.active) OverlayContext.raise(root.identifier)
        }
    }
}
