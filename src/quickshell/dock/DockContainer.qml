import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"
import "../bar/faces/tray"

Item {
    id: containerRoot
    required property var dockWindow
    property alias dockHover: dockHover
    property alias dockTransform: dockTransform

    readonly property bool isAttached: !dockWindow.dockFloating && !dockWindow.editMode && !(dockWindow.sameSideAsBar && !dockWindow.isBarSolid)
    property real outerCornerProgress: isAttached ? 1.0 : 0.0

    Behavior on outerCornerProgress {
        enabled: dockWindow.initialized && !dockWindow.positionChanging
        NumberAnimation {
            duration: containerRoot.isAttached ? 240 : 320
            easing.type: containerRoot.isAttached ? Easing.OutQuad : Easing.InQuad
        }
    }

    property real dynamicCornerRadius: (dockWindow.dockFloating || dockWindow.editMode)
        ? ThemeBackend.borderRadius
        : Math.max(0, Math.min(dockWindow.outerCornerRadius, (dockWindow.isVertical ? width : height) * 0.5))

    readonly property real dockSideRadius: dynamicCornerRadius * (1.0 - outerCornerProgress)
    readonly property real topLeftCorner: (dockWindow.dockPosition === "top" || dockWindow.dockPosition === "left") ? dockSideRadius : dynamicCornerRadius
    readonly property real topRightCorner: (dockWindow.dockPosition === "top" || dockWindow.dockPosition === "right") ? dockSideRadius : dynamicCornerRadius
    readonly property real bottomLeftCorner: (dockWindow.dockPosition === "bottom" || dockWindow.dockPosition === "left") ? dockSideRadius : dynamicCornerRadius
    readonly property real bottomRightCorner: (dockWindow.dockPosition === "bottom" || dockWindow.dockPosition === "right") ? dockSideRadius : dynamicCornerRadius
    readonly property bool fanFillets: dockWindow.outerCornerRadius > 0.5 && (!dockWindow.sameSideAsBar || (dockWindow.isVertical ? width : height) >= dockWindow.outerCornerRadius)

    Behavior on dynamicCornerRadius {
        enabled: dockWindow.initialized && !dockWindow.positionChanging
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    readonly property int placeholderCount: 6
    readonly property bool showLauncherBtn: dockWindow.showLauncherButton && !dockWindow.editMode
    // Running (open, unpinned) apps sit before the pinned group when the
    // "runningAppsSide" setting is "left" (left/top), otherwise after it.
    readonly property bool runningAtStart: dockWindow.runningAppsSide === "left"
    // Running apps after the launcher button at the far end (pinned untouched).
    readonly property bool runningAtEnd: dockWindow.runningAppsSide === "end"
    readonly property int runningDockCount: (dockWindow.showRunningApps && !dockWindow.editMode) ? dockWindow.runningAppsModel.count : 0
    property int totalItemCount: {
        if (dockWindow.editMode) {
            return dockWindow.dockAppsModel.count > 0 ? dockWindow.dockAppsModel.count : placeholderCount;
        }
        let pinned = dockWindow.dockAppsModel.count;
        let running = dockWindow.showRunningApps ? dockWindow.runningAppsModel.count : 0;
        return pinned + running + (showLauncherBtn ? 1 : 0);
    }
    property int effectiveItemCount: {
        if (dockWindow.enableScrolling && totalItemCount > 0) {
            return Math.min(totalItemCount, Math.max(1, dockWindow.dockVisibleElements));
        }
        return totalItemCount;
    }

    property int scrollIndex: 0
    readonly property int maxScrollIndex: Math.max(0, totalItemCount - effectiveItemCount)

    property int hoveredItemIndex: -1

    Timer {
        id: hoverResetTimer
        interval: 80
        repeat: false
        onTriggered: containerRoot.hoveredItemIndex = -1
    }

    function checkHoverReset() {
        hoverResetTimer.restart();
    }

    function cancelHoverReset() {
        hoverResetTimer.stop();
    }

    onTotalItemCountChanged: {
        if (scrollIndex > maxScrollIndex) scrollIndex = maxScrollIndex;
    }
    onEffectiveItemCountChanged: {
        if (scrollIndex > maxScrollIndex) scrollIndex = maxScrollIndex;
    }

    function scrollNext() {
        if (scrollIndex < maxScrollIndex) scrollIndex++;
    }

    function scrollPrev() {
        if (scrollIndex > 0) scrollIndex--;
    }

    WheelHandler {
        id: dockWheelHandler
        target: null
        orientation: Qt.Vertical | Qt.Horizontal
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            if (!dockWindow.enableScrolling) return;
            let dy = (event.angleDelta && event.angleDelta.y !== 0) ? event.angleDelta.y : (event.pixelDelta ? event.pixelDelta.y : 0);
            let dx = (event.angleDelta && event.angleDelta.x !== 0) ? event.angleDelta.x : (event.pixelDelta ? event.pixelDelta.x : 0);
            let delta = Math.abs(dy) >= Math.abs(dx) ? dy : dx;
            if (delta < 0) {
                containerRoot.scrollNext();
            } else if (delta > 0) {
                containerRoot.scrollPrev();
            }
            event.accepted = true;
        }
    }

    property real itemSpacing: dockWindow.editMode ? dockWindow.s(10) : dockWindow.s(8)
    property real itemSize: dockWindow.s(dockWindow.dockElementSize)
    property real itemStep: itemSize + itemSpacing

    property real dockContentLength: {
        if (dockWindow.editMode) {
            let cnt = dockWindow.dockAppsModel.count > 0 ? dockWindow.dockAppsModel.count : placeholderCount;
            return cnt * itemSize + Math.max(0, cnt - 1) * itemSpacing;
        }
        let pinned = dockWindow.dockAppsModel.count;
        let running = (dockWindow.showRunningApps && !dockWindow.editMode) ? dockWindow.runningAppsModel.count : 0;
        let totalCount = pinned + running + (showLauncherBtn ? 1 : 0);
        if (dockWindow.enableScrolling && totalCount > 0) {
            let vis = Math.min(totalCount, Math.max(1, dockWindow.dockVisibleElements));
            return vis * itemSize + Math.max(0, vis - 1) * itemSpacing;
        }
        if (totalCount === 0) return 0;
        return totalCount * itemSize + Math.max(0, totalCount - 1) * itemSpacing;
    }
    property real dockThickness: itemSize

    property real fullThickness: dockThickness + dockWindow.s(16)
    property real fullContentLength: dockContentLength + dockWindow.s(20)

    property real baseWidth: Math.round(dockWindow.isVertical ? fullThickness : fullContentLength)
    property real baseHeight: Math.round(dockWindow.isVertical ? fullContentLength : fullThickness)

    Behavior on baseWidth {
        enabled: dockWindow.initialized && !dockWindow.positionChanging
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }
    Behavior on baseHeight {
        enabled: dockWindow.initialized && !dockWindow.positionChanging
        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
    }

    SpringProgress {
        id: dockReveal
        open: dockWindow.isRevealed
        animated: dockWindow.initialized && !dockWindow.positionChanging
    }

    readonly property real revealProgress: dockReveal.value

    width: (dockWindow.sameSideAsBar && dockWindow.isVertical)
        ? Math.round(baseWidth * revealProgress)
        : baseWidth

    height: (dockWindow.sameSideAsBar && !dockWindow.isVertical)
        ? Math.round(baseHeight * revealProgress)
        : baseHeight

    x: {
        if (!dockWindow.isVertical) return Math.round((dockWindow.effectiveWindowWidth - width) / 2);
        if (dockWindow.dockPosition === "left") {
            return Math.round(dockWindow.barOffset + dockWindow.effectiveMargin);
        }
        if (dockWindow.dockPosition === "right") {
            return Math.round(dockWindow.effectiveWindowWidth - width - dockWindow.barOffset - dockWindow.effectiveMargin);
        }
        return Math.round((dockWindow.effectiveWindowWidth - width) / 2);
    }

    y: {
        if (dockWindow.isVertical) return Math.round((dockWindow.effectiveWindowHeight - height) / 2);
        if (dockWindow.dockPosition === "top") {
            return Math.round(dockWindow.barOffset + dockWindow.effectiveMargin);
        }
        if (dockWindow.dockPosition === "bottom") {
            return Math.round(dockWindow.effectiveWindowHeight - height - dockWindow.barOffset - dockWindow.effectiveMargin);
        }
        return Math.round((dockWindow.effectiveWindowHeight - height) / 2);
    }

    property real hideOffset: {
        if (dockWindow.isVertical) {
            let dist = width + dockWindow.barOffset + dockWindow.effectiveMargin + dockWindow.s(20);
            return dockWindow.dockPosition === "left" ? -dist : dist;
        } else {
            let dist = height + dockWindow.barOffset + dockWindow.effectiveMargin + dockWindow.s(20);
            return dockWindow.dockPosition === "top" ? -dist : dist;
        }
    }

    transform: Translate {
        id: dockTransform
        x: (!dockWindow.sameSideAsBar && dockWindow.isVertical) ? containerRoot.hideOffset * (1.0 - containerRoot.revealProgress) : 0
        y: (!dockWindow.sameSideAsBar && !dockWindow.isVertical) ? containerRoot.hideOffset * (1.0 - containerRoot.revealProgress) : 0
    }

    HoverHandler {
        id: dockHover
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        margin: dockWindow.hoverExpansion
        onHoveredChanged: {
            if (!hovered) {
                containerRoot.hoveredItemIndex = -1;
                containerRoot.cancelHoverReset();
            }
        }
    }

    function calculateDropIndex(mx, my) {
        if (dockWindow.dockAppsModel.count <= 1) return 0;
        let spacing = itemSpacing;
        let size = itemSize;
        let step = size + spacing;
        if (dockWindow.isVertical) {
            let layoutY = dockViewport.y + dockLayout.y;
            let relY = my - layoutY;
            let idx = Math.floor((relY + spacing / 2) / step);
            return Math.max(0, Math.min(dockWindow.dockAppsModel.count - 1, idx));
        } else {
            let layoutX = dockViewport.x + dockLayout.x;
            let relX = mx - layoutX;
            let idx = Math.floor((relX + spacing / 2) / step);
            return Math.max(0, Math.min(dockWindow.dockAppsModel.count - 1, idx));
        }
    }

    AttachedSurface {
        id: dockSurface
        kind: "dock"
        blur: dockWindow.dockBackground
        hideVisual: SurfaceField.isMerged(screenName, "dock-pill:main") || SurfaceField.isMerged(screenName, surfaceId)
        offset: Qt.point(containerRoot.x + dockTransform.x, containerRoot.y + dockTransform.y)
        visible: containerRoot.visible && containerRoot.width > 0 && containerRoot.height > 0
        color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.base, dockWindow.dockOpacity)
        rects: [{ x: 0, y: 0, w: containerRoot.width, h: containerRoot.height, r: [containerRoot.topLeftCorner, containerRoot.topRightCorner, containerRoot.bottomRightCorner, containerRoot.bottomLeftCorner] }]
        filletRadius: containerRoot.isAttached && containerRoot.fanFillets ? dockWindow.outerCornerRadius * containerRoot.outerCornerProgress : 0
        attachTo: containerRoot.isAttached && dockWindow.sameSideAsBar ? ["bar"] : []
        publishShape: containerRoot.isAttached && dockWindow.sameSideAsBar
        edges: containerRoot.isAttached && !dockWindow.sameSideAsBar ? [dockWindow.dockPosition] : []
    }

    property string _publishedDockPillScreen: ""
    function _syncFloatingDockPill() {
        const scr = dockSurface.screenName;
        if (_publishedDockPillScreen !== "" && _publishedDockPillScreen !== scr) {
            SurfaceField.withdraw(_publishedDockPillScreen, "dock-pill:main");
        }
        const publishedByAttached = containerRoot.isAttached && dockWindow.sameSideAsBar;
        const ok = ThemeBackend.liquidGlass
            && ThemeBackend.liquidGlassMerge
            && ThemeBackend.liquidGlassBarDockMerge
            && !ThemeBackend.brutalUi
            && dockWindow.dockBackground
            && dockWindow.visible
            && containerRoot.visible
            && containerRoot.revealProgress > 0.05
            && !publishedByAttached
            && containerRoot.width > 0 && containerRoot.height > 0
            && scr !== "";
        if (!ok) {
            if (scr !== "") SurfaceField.withdraw(scr, "dock-pill:main");
            _publishedDockPillScreen = scr;
            return;
        }
        _publishedDockPillScreen = scr;
        SurfaceField.publish(scr, "dock-pill:main", {
            kind: "dock-pill",
            x: Math.round(dockSurface.originX + containerRoot.x + dockTransform.x),
            y: Math.round(dockSurface.originY + containerRoot.y + dockTransform.y),
            w: Math.round(containerRoot.width),
            h: Math.round(containerRoot.height),
            r: [containerRoot.topLeftCorner, containerRoot.topRightCorner, containerRoot.bottomRightCorner, containerRoot.bottomLeftCorner],
            smoothing: Math.min(48, Math.max(24, Math.min(containerRoot.width, containerRoot.height) * 0.80))
        });
    }
    Timer {
        id: dockPillTimer
        interval: 16
        repeat: false
        onTriggered: containerRoot._syncFloatingDockPill()
    }
    onXChanged: dockPillTimer.restart()
    onYChanged: dockPillTimer.restart()
    onWidthChanged: dockPillTimer.restart()
    onHeightChanged: dockPillTimer.restart()
    onVisibleChanged: dockPillTimer.restart()
    onRevealProgressChanged: dockPillTimer.restart()
    onIsAttachedChanged: dockPillTimer.restart()
    Component.onCompleted: dockPillTimer.restart()
    Component.onDestruction: {
        if (_publishedDockPillScreen !== "") SurfaceField.withdraw(_publishedDockPillScreen, "dock-pill:main");
    }
    Connections {
        target: containerRoot.dockWindow
        ignoreUnknownSignals: true
        function onVisibleChanged() { dockPillTimer.restart(); }
        function onWidthChanged() { dockPillTimer.restart(); }
        function onHeightChanged() { dockPillTimer.restart(); }
        function onDockBackgroundChanged() { dockPillTimer.restart(); }
        function onDockPositionChanged() { dockPillTimer.restart(); }
        function onSameSideAsBarChanged() { dockPillTimer.restart(); }
    }
    Connections {
        target: dockTransform
        ignoreUnknownSignals: true
        function onXChanged() { dockPillTimer.restart(); }
        function onYChanged() { dockPillTimer.restart(); }
    }
    Connections {
        target: dockSurface
        ignoreUnknownSignals: true
        function onOriginXChanged() { dockPillTimer.restart(); }
        function onOriginYChanged() { dockPillTimer.restart(); }
        function onScreenNameChanged() { dockPillTimer.restart(); }
    }
    Connections {
        target: ThemeBackend
        function onLiquidGlassChanged() { dockPillTimer.restart(); }
        function onLiquidGlassMergeChanged() { dockPillTimer.restart(); }
        function onLiquidGlassBarDockMergeChanged() { dockPillTimer.restart(); }
        function onBrutalUiChanged() { dockPillTimer.restart(); }
    }

    Item {
        id: dockBgWrapper
        anchors.fill: parent
        // Keep the christmas layer visible when the panel background is off
        // (decorations are promised "with or without background").
        opacity: (Festive.onFor("dock") && dockWindow.dockChristmasDecor) ? 1.0 : dockWindow.dockOpacity
        layer.enabled: dockBgWrapper.opacity < 1.0

        MouseArea {
            anchors.fill: parent
            z: -1
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: {
                if (typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible) {
                    DockAppMenuController.hide();
                }
            }
        }

        Rectangle {
            id: dockBg
            anchors.fill: parent
            radius: containerRoot.dynamicCornerRadius
            topLeftRadius: containerRoot.topLeftCorner
            topRightRadius: containerRoot.topRightCorner
            bottomLeftRadius: containerRoot.bottomLeftCorner
            bottomRightRadius: containerRoot.bottomRightCorner
            color: "transparent"
            clip: true

            Loader {
                id: dockChristmasUnderLoader
                anchors.fill: parent
                z: 0
                active: Festive.onFor("dock") && dockWindow.dockChristmasDecor
                sourceComponent: Component {
                    DockChristmasUnder {
                        dockWindow: containerRoot.dockWindow
                        dockRadius: containerRoot.dynamicCornerRadius
                        running: Festive.onFor("dock") && containerRoot.dockWindow.visible && containerRoot.revealProgress > 0.01
                    }
                }
            }
        }
    }

    Item {
        id: dockContentClipper
        anchors.fill: parent
        clip: dockWindow.sameSideAsBar && containerRoot.revealProgress < 0.999
        opacity: dockWindow.sameSideAsBar ? containerRoot.revealProgress : 1.0
        visible: !dockWindow.sameSideAsBar || containerRoot.revealProgress > 0.001

        Item {
            id: dockViewport
            x: Math.round((containerRoot.width - width) / 2)
            y: Math.round((containerRoot.height - height) / 2)

            width: dockWindow.isVertical ? Math.round(containerRoot.dockThickness + dockWindow.s(16) + dockWindow.hoverExpansion * 2) : containerRoot.dockContentLength
            height: dockWindow.isVertical ? containerRoot.dockContentLength : Math.round(containerRoot.dockThickness + dockWindow.s(16) + dockWindow.hoverExpansion * 2)
            clip: dockWindow.enableScrolling && (containerRoot.totalItemCount > containerRoot.effectiveItemCount)
            visible: width > 0 && height > 0

            GridLayout {
                id: dockLayout
                columns: dockWindow.isVertical ? 1 : Math.max(1, containerRoot.totalItemCount)
                rows: dockWindow.isVertical ? Math.max(1, containerRoot.totalItemCount) : 1
                columnSpacing: containerRoot.itemSpacing
                rowSpacing: containerRoot.itemSpacing
                width: implicitWidth
                height: implicitHeight

                Behavior on columnSpacing {
                    enabled: dockWindow.initialized && !dockWindow.positionChanging
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }
                Behavior on rowSpacing {
                    enabled: dockWindow.initialized && !dockWindow.positionChanging
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }

                x: {
                    if (dockWindow.isVertical) {
                        return Math.round((dockViewport.width - width) / 2);
                    }
                    if (!dockWindow.enableScrolling || containerRoot.totalItemCount <= containerRoot.effectiveItemCount) {
                        return Math.round((dockViewport.width - width) / 2);
                    }
                    return Math.round(-containerRoot.scrollIndex * containerRoot.itemStep);
                }

                y: {
                    if (!dockWindow.isVertical) {
                        return Math.round((dockViewport.height - height) / 2);
                    }
                    if (!dockWindow.enableScrolling || containerRoot.totalItemCount <= containerRoot.effectiveItemCount) {
                        return Math.round((dockViewport.height - height) / 2);
                    }
                    return Math.round(-containerRoot.scrollIndex * containerRoot.itemStep);
                }

                Behavior on x {
                    enabled: dockWindow.initialized && dockWindow.enableScrolling && containerRoot.revealProgress >= 0.99 && !dockWindow.positionChanging
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }
                Behavior on y {
                    enabled: dockWindow.initialized && dockWindow.enableScrolling && containerRoot.revealProgress >= 0.99 && !dockWindow.positionChanging
                    NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                }

                Repeater {
                    model: dockWindow.dockAppsModel

                    delegate: DockAppButton {
                        dockWindow: containerRoot.dockWindow
                        dockContainer: containerRoot
                        Layout.column: containerRoot.dockWindow.isVertical ? 0 : (containerRoot.runningAtStart ? containerRoot.runningDockCount + index : index)
                        Layout.row: containerRoot.dockWindow.isVertical ? (containerRoot.runningAtStart ? containerRoot.runningDockCount + index : index) : 0
                    }
                }

                Repeater {
                    id: runningAppsRepeater
                    model: (dockWindow.showRunningApps && !dockWindow.editMode) ? dockWindow.runningAppsModel : null

                    delegate: DockRunningButton {
                        dockWindow: containerRoot.dockWindow
                        dockContainer: containerRoot
                        Layout.column: containerRoot.dockWindow.isVertical ? 0 : (containerRoot.runningAtStart ? index : (containerRoot.runningAtEnd ? containerRoot.dockWindow.dockAppsModel.count + 1 + index : containerRoot.dockWindow.dockAppsModel.count + index))
                        Layout.row: containerRoot.dockWindow.isVertical ? (containerRoot.runningAtStart ? index : (containerRoot.runningAtEnd ? containerRoot.dockWindow.dockAppsModel.count + 1 + index : containerRoot.dockWindow.dockAppsModel.count + index)) : 0
                    }
                }

                Item {
                    id: launcherDockButton
                    visible: containerRoot.showLauncherBtn
                    implicitWidth: visible ? containerRoot.itemSize : 0
                    implicitHeight: visible ? containerRoot.itemSize : 0
                    Layout.preferredWidth: visible ? containerRoot.itemSize : 0
                    Layout.preferredHeight: visible ? containerRoot.itemSize : 0
                    Layout.alignment: Qt.AlignCenter
                    Layout.column: dockWindow.isVertical ? 0 : (containerRoot.runningAtEnd ? dockWindow.dockAppsModel.count : (dockWindow.dockAppsModel.count + containerRoot.runningDockCount))
                    Layout.row: dockWindow.isVertical ? (containerRoot.runningAtEnd ? dockWindow.dockAppsModel.count : (dockWindow.dockAppsModel.count + containerRoot.runningDockCount)) : 0

                    readonly property int runningCount: dockWindow.showRunningApps ? dockWindow.runningAppsModel.count : 0
                    readonly property int itemIndex: containerRoot.runningAtStart
                        ? (containerRoot.runningDockCount + dockWindow.dockAppsModel.count + (containerRoot.runningDockCount > 0 ? 1 : 0))
                        : (containerRoot.runningAtEnd
                            ? dockWindow.dockAppsModel.count
                            : (dockWindow.dockAppsModel.count + (runningCount > 0 ? runningCount + 1 : 0)))
                    readonly property bool canHoverScale: !dockWindow.editMode && dockWindow.dragSourceIndex === -1
                    readonly property real maxHoverScale: dockWindow.dockHoverScaleMultiplier
                    readonly property real hoverScaleDelta: Math.max(0.0, maxHoverScale - 1.0)
                    readonly property int btnSize: containerRoot.itemSize

                    property real baseHoverScale: {
                        if (!canHoverScale || containerRoot.hoveredItemIndex < 0) return 1.0;
                        let diff = Math.abs(itemIndex - containerRoot.hoveredItemIndex);
                        if (diff === 0) return maxHoverScale;
                        if (dockWindow.dockCascadeScale) {
                            if (diff === 1) return 1.0 + hoverScaleDelta * 0.45;
                            if (diff === 2) return 1.0 + hoverScaleDelta * 0.15;
                        }
                        return 1.0;
                    }

                    property real targetScale: {
                        let s = baseHoverScale;
                        if (launcherBtnMa.pressed && canHoverScale) {
                            return s > 1.0 ? (s * 1.04) : 1.06;
                        }
                        return s;
                    }

                    property real animSpread: {
                        if (!canHoverScale || containerRoot.hoveredItemIndex < 0) return 0.0;
                        let diff = itemIndex - containerRoot.hoveredItemIndex;
                        if (diff === 0) return 0.0;
                        let sign = diff > 0 ? 1.0 : -1.0;
                        let d = Math.abs(diff);
                        let maxAllowedShift = Math.min(dockWindow.s(10), btnSize * hoverScaleDelta * 0.65);
                        if (dockWindow.dockCascadeScale) {
                            let shift = (d === 1) ? (maxAllowedShift * 0.70) : maxAllowedShift;
                            return sign * shift;
                        }
                        return (d === 1) ? (sign * maxAllowedShift * 0.45) : 0.0;
                    }

                    property real animLift: {
                        if (!canHoverScale || targetScale <= 1.0) return 0.0;
                        let liftPx = btnSize * (targetScale - 1.0) * 0.45;
                        if (dockWindow.dockPosition === "bottom") return -liftPx;
                        if (dockWindow.dockPosition === "top") return liftPx;
                        if (dockWindow.dockPosition === "right") return -liftPx;
                        if (dockWindow.dockPosition === "left") return liftPx;
                        return 0.0;
                    }

                    z: Math.round(launcherIconWrap.scale * 100)

                    Item {
                        id: launcherIconWrap
                        anchors.centerIn: parent
                        width: parent.btnSize
                        height: parent.btnSize
                        scale: parent.targetScale

                        transform: Translate {
                            x: dockWindow.isVertical ? launcherDockButton.animLift : launcherDockButton.animSpread
                            y: dockWindow.isVertical ? launcherDockButton.animSpread : launcherDockButton.animLift
                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        }

                        Behavior on scale {
                            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                        }

                        Grid {
                            anchors.centerIn: parent
                            columns: 3
                            rows: 3
                            readonly property real dotSize: Math.max(3, Math.round(launcherDockButton.btnSize * 0.135))
                            readonly property real dotGap: Math.max(2, Math.round(launcherDockButton.btnSize * 0.095))
                            readonly property color dotBase: dockWindow.dockBackground ? ThemeBackend.text : "#ffffff"
                            spacing: dotGap

                            Repeater {
                                model: 9
                                Rectangle {
                                    width: parent.dotSize
                                    height: parent.dotSize
                                    radius: Math.max(1, Math.round(width * 0.35))
                                    color: launcherBtnMa.containsMouse ? parent.dotBase : Qt.alpha(parent.dotBase, 0.86)
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                            }
                        }

                        Loader {
                            anchors.centerIn: parent
                            z: 5
                            active: Festive.onFor("dock") && dockWindow.dockChristmasDecor && !dockWindow.dockBackground
                            sourceComponent: Component {
                                TrayChristmasDecor {
                                    readonly property real iconPx: Math.max(16, launcherIconWrap.width * 0.62)
                                    iconSize: iconPx
                                    u: Math.max(1.0, iconPx / 18)
                                    kind: "star"
                                    tint: Festive.gold
                                    seed: 99
                                    running: Festive.onFor("dock") && dockWindow.visible && containerRoot.revealProgress > 0.01
                                    hovered: launcherBtnMa.containsMouse
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: launcherBtnMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                            containerRoot.cancelHoverReset();
                            containerRoot.hoveredItemIndex = launcherDockButton.itemIndex;
                        }
                        onExited: {
                            if (containerRoot.hoveredItemIndex === launcherDockButton.itemIndex) {
                                containerRoot.checkHoverReset();
                            }
                        }
                        onClicked: {
                            if (typeof DockAppMenuController !== "undefined" && DockAppMenuController.isVisible) {
                                DockAppMenuController.hide();
                            }
                            if (typeof LauncherController !== "undefined") {
                                LauncherController.toggle(dockWindow.screen);
                            }
                        }
                    }
                }
            }

            // Divider between pinned and running apps drawn as an overlay so it
            // never adds an extra grid column/row and breaks icon spacing.
            Rectangle {
                z: 2
                visible: dockWindow.showRunningApps && dockWindow.runningAppsModel.count > 0 &&
                         dockWindow.dockAppsModel.count > 0 && !dockWindow.editMode
                readonly property real center: (containerRoot.runningAtStart
                    ? (containerRoot.runningDockCount - 0.5)
                    : (containerRoot.runningAtEnd
                        ? (dockWindow.dockAppsModel.count + 0.5)
                        : (dockWindow.dockAppsModel.count - 0.5))) * containerRoot.itemStep +
                                               containerRoot.itemSize / 2
                width: dockWindow.isVertical ? Math.round(containerRoot.itemSize * 0.5) : 1
                height: dockWindow.isVertical ? 1 : Math.round(containerRoot.itemSize * 0.5)
                radius: 1
                color: Qt.alpha(ThemeBackend.surface2, 0.7)
                x: dockWindow.isVertical
                   ? Math.round((dockViewport.width - width) / 2)
                   : Math.round(dockLayout.x + center - width / 2)
                y: dockWindow.isVertical
                   ? Math.round(dockLayout.y + center - height / 2)
                   : Math.round((dockViewport.height - height) / 2)
            }
        }
    }

    Loader {
        id: dockChristmasOverLoader
        anchors.fill: parent
        z: 10
        active: Festive.onFor("dock") && dockWindow.dockChristmasDecor
        opacity: dockContentClipper.opacity
        visible: dockContentClipper.visible
        sourceComponent: Component {
            DockChristmasOver {
                dockWindow: containerRoot.dockWindow
                dockRadius: containerRoot.dynamicCornerRadius
                radiusTL: containerRoot.topLeftCorner
                radiusTR: containerRoot.topRightCorner
                radiusBR: containerRoot.bottomRightCorner
                radiusBL: containerRoot.bottomLeftCorner
                openEdge: (containerRoot.isAttached && containerRoot.outerCornerProgress > 0.5) ? containerRoot.dockWindow.dockPosition : ""
                flare: (containerRoot.isAttached && containerRoot.fanFillets) ? containerRoot.dockWindow.outerCornerRadius * containerRoot.outerCornerProgress : 0
                hasBackground: containerRoot.dockWindow.dockBackground
                running: Festive.onFor("dock") && containerRoot.dockWindow.visible && containerRoot.revealProgress > 0.01
            }
        }
    }
}
