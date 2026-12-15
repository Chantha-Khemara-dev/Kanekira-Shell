import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables"
import "../reusables/display"

PanelWindow {
    id: root
    color: "transparent"

    property string wId: Quickshell.env("QS_WIDGET_ID") || "preview"
    property string wType: "time"
    property string wVariant: ""
    property string wImagePath: ""
    property real wX: 0
    property real wY: 0
    property real wWidth: 250
    property real wHeight: 120
    property real wOpacity: 1.0
    property real wRotation: 0

    property var customProps: ({})
    property var liquidBackdrop: null
    property bool isWidgetLiquidHost: true

    readonly property real wBlur: {
        const raw = root.customProps ? root.customProps.wBlur : undefined
        const v = Number(raw)
        return raw === undefined || raw === null || raw === "" || isNaN(v) ? 0 : Math.max(0, Math.min(100, v))
    }
    readonly property bool wBlurEnabled: root.wBlur > 0

    readonly property real wGlass: {
        const raw = root.customProps ? root.customProps.wGlass : undefined
        const v = Number(raw)
        return raw === undefined || raw === null || raw === "" || isNaN(v) ? 0 : Math.max(0, Math.min(100, v))
    }
    readonly property bool wGlassEnabled: root.wGlass > 0

    readonly property var wLiquidRaw: root.customProps ? root.customProps.wLiquid : undefined
    readonly property bool hasLiquidOverride: root.wLiquidRaw !== undefined && root.wLiquidRaw !== null && root.wLiquidRaw !== ""
        && root.wLiquidRaw !== -1 && root.wLiquidRaw !== "-1"
    readonly property bool liquidEnabled: root.hasLiquidOverride
        ? (root.wLiquidRaw === true || root.wLiquidRaw === 1 || root.wLiquidRaw === "1" || root.wLiquidRaw === "true")
        : ThemeBackend.liquidGlass
    readonly property int liquidOverride: root.hasLiquidOverride ? (root.liquidEnabled ? 1 : 0) : -1
    readonly property bool liquidForcedOn: root.hasLiquidOverride && root.liquidEnabled
    property bool faceHasCardPlate: false
    property bool faceHasNativeBlurPlate: false
    readonly property bool useUnifiedLiquid: !ThemeBackend.brutalUi && (root.liquidForcedOn || (root.liquidEnabled && root.faceHasCardPlate))
    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !ThemeBackend.brutalUi && !root.isRedacting && root.visible && (root.faceHasNativeBlurPlate || root.glassBgVisible) && !root.hasLiquidOverride
    readonly property real macosBlurRadius: {
        if (root.isCircularFace) return Math.min(contentContainer.width, contentContainer.height) * 0.5;
        if (faceLoader.item && faceLoader.item.cardRadius !== undefined) return Number(faceLoader.item.cardRadius);
        if (root.cornerRadiusExplicit) return root.wCornerRadius;
        return ThemeBackend.clampedBorderRadius;
    }
    readonly property bool coveredByBackdrop: root.useUnifiedLiquid && !!root.liquidBackdrop && root.liquidBackdrop.isCovered(root.wId)
    readonly property bool isCircularFace: (root.wType === "clock" && root.wVariant === "analog") || root.wVariant === "round"
    readonly property real liquidRadius: root.isCircularFace
        ? (Math.min(root._visualW, root._visualH) * 0.5)
        : (root.cornerRadiusExplicit ? root.wCornerRadius : Math.max(18, ThemeBackend.clampedBorderRadius))
    readonly property bool sharedPlateOn: !root.useUnifiedLiquid && root.widgetBlurOverride < 0 && root.widgetGlassOverride < 0
        && root.liquidOverride < 0 && !!faceLoader.item && faceLoader.item.wantsSharedPlate === true
    readonly property bool glassBgVisible: !root.useUnifiedLiquid && (root.wBlurEnabled || root.wGlassEnabled || root.liquidForcedOn || root.sharedPlateOn)
    readonly property real glassFillAlpha: root.wGlassEnabled
        ? Math.max(0.05, Math.min(1, ThemeBackend.elementOpacity * (1 - root.wGlass / 100)))
        : ThemeBackend.elementOpacity

    readonly property real wCornerRadius: {
        const raw = root.customProps ? root.customProps.wRadius : undefined
        const v = Number(raw)
        return raw === undefined || raw === null || raw === "" || isNaN(v) || v < 0
            ? ThemeBackend.borderRadius : Math.max(0, Math.min(64, v))
    }
    readonly property bool cornerRadiusExplicit: {
        const raw = root.customProps ? root.customProps.wRadius : undefined
        const v = Number(raw)
        return raw !== undefined && raw !== null && raw !== "" && !isNaN(v) && v >= 0
    }
    readonly property real widgetCornerRadius: root.cornerRadiusExplicit ? root.wCornerRadius : -1
    readonly property real outlineRadius: root.cornerRadiusExplicit ? root.wCornerRadius
        : ThemeBackend.clampedBorderRadius
    readonly property real widgetBlurOverride: {
        const raw = root.customProps ? root.customProps.wBlur : undefined
        const v = Number(raw)
        return (raw === undefined || raw === null || raw === "" || isNaN(v) || v < 0) ? -1 : Math.max(0, Math.min(100, v))
    }
    readonly property real widgetGlassOverride: {
        const raw = root.customProps ? root.customProps.wGlass : undefined
        const v = Number(raw)
        return (raw === undefined || raw === null || raw === "" || isNaN(v) || v < 0) ? -1 : Math.max(0, Math.min(100, v))
    }

    readonly property bool outlineOn: {
        const raw = root.customProps ? root.customProps.wOutline : undefined
        return raw === undefined || raw === null || raw === ""
            ? true : (raw === true || raw === 1 || raw === "1" || raw === "true")
    }
    readonly property bool wOutlineExplicit: {
        const raw = root.customProps ? root.customProps.wOutline : undefined
        return raw === true || raw === 1 || raw === "1" || raw === "true"
    }
    readonly property bool outlineOverlayVisible: !root.useUnifiedLiquid && !ThemeBackend.macosBlur && root.outlineOn
        && (root.glassBgVisible || root.wOutlineExplicit)

    // Keep auraMargin constant at 10 whenever the unified desktop backdrop can
    // cover this widget (up to 12 liquid widgets); flipping PanelWindow size by
    // +/-92px causes a Wayland layer-shell surface/buffer 46px desync.
    readonly property real auraMargin: (!root.isRedacting && root.useUnifiedLiquid && !root.coveredByBackdrop && (!root.liquidBackdrop || root.liquidBackdrop.coveredCount >= 12)) ? 56 : 10

    // Panel placement: clamp inside [0, screen - panel] so Wayland layer-shell
    // never silently shifts the window away from SurfaceRegistry.windowOrigin.
    readonly property bool _rotated90: ((Math.round(wRotation || 0) % 180) !== 0)
    readonly property real _visualW: _rotated90 ? effectiveHeight : effectiveWidth
    readonly property real _visualH: _rotated90 ? effectiveWidth : effectiveHeight
    readonly property real _panelW: _visualW + (auraMargin * 2)
    readonly property real _panelH: _visualH + (auraMargin * 2)
    readonly property real _screenW: (screen && screen.width > 0) ? screen.width : 0
    readonly property real _screenH: (screen && screen.height > 0) ? screen.height : 0
    readonly property real _panelX: Math.max(0, Math.min(animX - auraMargin, _screenW > 0 ? Math.max(0, _screenW - _panelW) : (animX - auraMargin)))
    readonly property real _panelY: Math.max(0, Math.min(animY - auraMargin, _screenH > 0 ? Math.max(0, _screenH - _panelH) : (animY - auraMargin)))
    readonly property real _contentCenterX: animX - _panelX + (_visualW / 2)
    readonly property real _contentCenterY: animY - _panelY + (_visualH / 2)

    property real dragMotion: 0
    property real _lastMotionX: animX
    property real _lastMotionY: animY
    function bumpDragMotion() {
        const dx = Math.abs(root.animX - root._lastMotionX);
        const dy = Math.abs(root.animY - root._lastMotionY);
        root._lastMotionX = root.animX;
        root._lastMotionY = root.animY;
        const d = dx + dy;
        if (d > 0.25 && root.initialized) {
            root.dragMotion = Math.min(1.0, root.dragMotion + d / 32.0);
            if (!dragMotionDecay.running) dragMotionDecay.start();
        }
    }
    FrameAnimation {
        id: dragMotionDecay
        onTriggered: {
            root.dragMotion *= Math.pow(0.88, frameTime / 0.016);
            if (root.dragMotion < 0.005) {
                root.dragMotion = 0;
                stop();
            }
        }
    }

    readonly property bool isSelected: typeof DesktopMenuController !== "undefined"
        && DesktopMenuController.isVisible
        && DesktopMenuController.mode === "widget"
        && DesktopMenuController.targetWidgetId === String(root.wId)
        && (!DesktopMenuController.screen || !root.screen || !DesktopMenuController.screen.name || !root.screen.name || DesktopMenuController.screen.name === root.screen.name)

    readonly property bool isDirectDragging: typeof DesktopMenuController !== "undefined"
        && DesktopMenuController.draggingWidgetId === String(root.wId)
        && (!DesktopMenuController.screen || !root.screen || !DesktopMenuController.screen.name || !root.screen.name || DesktopMenuController.screen.name === root.screen.name)

    function applyCustomProps() {
        let it = faceLoader.item;
        if (!it || !customProps) return;
        let ignoredProps = [
            "objectName", "destroyed", "deleteLater", "parent", "data",
            "resources", "children", "visible", "enabled", "x", "y", "z",
            "width", "height", "opacity", "rotation", "scale"
        ];
        for (let k in customProps) {
            if (!k || typeof k !== "string") continue;
            if (k.endsWith("Changed") || k.startsWith("on") || typeof customProps[k] === "function" || customProps[k] === undefined) continue;
            if (ignoredProps.includes(k)) continue;
            try {
                if (it[k] !== undefined && it[k] !== customProps[k]) {
                    it[k] = customProps[k];
                }
            } catch (e) {}
        }
    }

    onCustomPropsChanged: applyCustomProps()

    function notifyDesktopLiquid(motionDist) {
        if (root.liquidBackdrop) {
            root.liquidBackdrop.markDirty(motionDist || 0);
        }
    }

    function pokeAllGlass() {
        hostBlur.pokeTrack();
        if (liquidFieldLoader.item) {
            liquidFieldLoader.item.refreshGeometry();
            liquidFieldLoader.item.pokeTrack();
        }
    }

    onWXChanged: { pokeAllGlass(); notifyDesktopLiquid(0); }
    onWYChanged: { pokeAllGlass(); notifyDesktopLiquid(0); }
    onAnimXChanged: {
        const d = Math.abs(root.animX - root._lastMotionX) + Math.abs(root.animY - root._lastMotionY);
        bumpDragMotion();
        pokeAllGlass();
        notifyDesktopLiquid(d);
    }
    onAnimYChanged: {
        const d = Math.abs(root.animX - root._lastMotionX) + Math.abs(root.animY - root._lastMotionY);
        bumpDragMotion();
        pokeAllGlass();
        notifyDesktopLiquid(d);
    }
    onEffectiveWidthChanged: notifyDesktopLiquid(0)
    onEffectiveHeightChanged: notifyDesktopLiquid(0)
    onWRotationChanged: notifyDesktopLiquid(0)
    onLiquidRadiusChanged: notifyDesktopLiquid(0)
    onUseUnifiedLiquidChanged: notifyDesktopLiquid(0)
    onIsDirectDraggingChanged: notifyDesktopLiquid(0)
    onIsSelectedChanged: notifyDesktopLiquid(0)
    onVisibleChanged: {
        if (visible) pokeAllGlass();
        notifyDesktopLiquid(0);
    }
    onIsRedactingChanged: {
        if (!isRedacting) pokeAllGlass();
        notifyDesktopLiquid(0);
    }

    property bool isRedacting: false
    property bool initialized: false

    property bool wantsKeyboardFocus: false
    readonly property bool effectiveKeyboardFocus: wantsKeyboardFocus || (faceLoader.item && (faceLoader.item.wantsKeyboardFocus || faceLoader.item.keyboardFocus || faceLoader.item.isEditingUser)) || false

    property real animX: wX
    property real animY: wY
    Behavior on animX {
        enabled: root.initialized && !root.isRedacting && !root.isDirectDragging
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }
    Behavior on animY {
        enabled: root.initialized && !root.isRedacting && !root.isDirectDragging
        NumberAnimation {
            duration: 400
            easing.type: Easing.OutCubic
        }
    }

    property real effectiveWidth: wWidth
    property real effectiveHeight: wHeight

    onWWidthChanged: updateEffectiveSize()
    onWHeightChanged: updateEffectiveSize()
    onWVariantChanged: updateEffectiveSize()
    onWTypeChanged: updateEffectiveSize()

    WlrLayershell.namespace: "qs-widget-" + wType + "-" + wId
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: effectiveKeyboardFocus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    exclusionMode: ExclusionMode.Ignore
    focusable: effectiveKeyboardFocus

    onEffectiveKeyboardFocusChanged: {
        if (effectiveKeyboardFocus && typeof root.requestActivate === "function") {
            root.requestActivate();
        }
    }

    anchors.top: true
    anchors.left: true
    margins.left: root._panelX
    margins.top: root._panelY

    implicitWidth: root._panelW
    implicitHeight: root._panelH

    mask: Region {
        item: root.isSelected ? auraContainer : contentContainer
    }

    property Region nativeBlurRegion: Region {
        item: root.nativeBlurActive ? contentContainer : null
        radius: root.macosBlurRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && root.nativeBlurActive) ? root.nativeBlurRegion : null

    Component.onCompleted: {
        Qt.callLater(() => {
            root.initialized = true;
        });
    }

    Component.onDestruction: {
        visible = false;
        faceLoader.active = false;
        faceLoader.source = "";
    }

    function updateEffectiveSize() {
        if (!faceLoader.item) {
            root.effectiveWidth = root.wWidth;
            root.effectiveHeight = root.wHeight;
            return;
        }
        let item = faceLoader.item;
        let c = {
            minW: item.minWidth !== undefined ? item.minWidth : 10,
            minH: item.minHeight !== undefined ? item.minHeight : 10,
            maxW: item.maxWidth !== undefined ? item.maxWidth : 9999,
            maxH: item.maxHeight !== undefined ? item.maxHeight : 9999,
            minA: item.minAspect !== undefined ? item.minAspect : 0,
            maxA: item.maxAspect !== undefined ? item.maxAspect : 9999
        };
        let w = Math.max(c.minW, Math.min(c.maxW, root.wWidth));
        let h = Math.max(c.minH, Math.min(c.maxH, root.wHeight));

        let ratio = w / h;
        if (ratio < c.minA && c.minA > 0) {
            let mA = c.minA;
            let hProj = (w * mA + h) / (mA * mA + 1);
            let hMin = Math.max(c.minH, c.minW / mA);
            let hMax = Math.min(c.maxH, c.maxW / mA);
            h = Math.max(hMin, Math.min(hMax, hProj));
            w = h * mA;
        } else if (ratio > c.maxA && c.maxA > 0) {
            let mA = c.maxA;
            let hProj = (w * mA + h) / (mA * mA + 1);
            let hMin = Math.max(c.minH, c.minW / mA);
            let hMax = Math.min(c.maxH, c.maxW / mA);
            h = Math.max(hMin, Math.min(hMax, hProj));
            w = h * mA;
        }

        w = Math.max(c.minW, Math.min(c.maxW, w));
        h = Math.max(c.minH, Math.min(c.maxH, h));

        root.effectiveWidth = w;
        root.effectiveHeight = h;
    }

    Item {
        id: imgResolver
        readonly property string resolved: imgResolverLoader.item ? imgResolverLoader.item.resolved : ""
        Loader {
            id: imgResolverLoader
            active: root.wImagePath !== ""
            sourceComponent: RandomImageResolver {
                source: root.wImagePath
                intervalMs: (root.customProps && Number(root.customProps.randomInterval) > 0) ? Number(root.customProps.randomInterval) * 1000 : 300000
            }
        }
    }

    Loader {
        id: liquidFieldLoader
        anchors.fill: parent
        z: -1
        active: root.useUnifiedLiquid && !root.coveredByBackdrop && root.visible && !root.isRedacting
        sourceComponent: WidgetLiquidField {
            anchors.fill: parent
            screenName: (root.screen && root.screen.name) ? root.screen.name : ""
            widgetId: String(root.wId)
            shapeX: root.animX
            shapeY: root.animY
            shapeW: root._visualW
            shapeH: root._visualH
            shapeRadius: root.liquidRadius
            panelOriginX: root._panelX
            panelOriginY: root._panelY
            active: root.useUnifiedLiquid && !root.coveredByBackdrop && root.visible && !root.isRedacting
            motionAmount: root.dragMotion
            tint: root.wGlassEnabled ? Math.max(0.0, 0.14 * (1 - root.wGlass / 100)) : 0
        }
    }

    Item {
        id: contentContainer
        width: root.effectiveWidth
        height: root.effectiveHeight
        x: root._contentCenterX - (width / 2)
        y: root._contentCenterY - (height / 2)
        rotation: root.wRotation || 0
        opacity: root.wOpacity

        property bool isWidgetLiquidHost: true
        readonly property int liquidOverride: root.useUnifiedLiquid ? 1 : root.liquidOverride
        // Never pass a WallpaperBlur from DesktopWidgetLiquidBackdrop (different PanelWindow/QRhi context)
        // to GlassFill inside Widget.qml — cross-window QSGRhiLayer sampling crashes QRhiCommandBuffer.
        readonly property Item glassBackdropItem: liquidFieldLoader.item ? liquidFieldLoader.item.backdrop : null
        readonly property real widgetCornerRadius: root.widgetCornerRadius
        readonly property real widgetBlurOverride: root.widgetBlurOverride
        readonly property real widgetGlassOverride: root.widgetGlassOverride
        readonly property bool outlineOn: root.outlineOn

        property bool isHovered: widgetMenuArea.containsMouse
        scale: isHovered && !root.isRedacting && !root.isSelected ? 1.025 : 1.0
        Behavior on scale {
            SpringAnimation {
                spring: 3.5
                damping: 0.35
                mass: 0.8
            }
        }

        Rectangle {
            id: glassBg
            anchors.fill: parent
            radius: root.wCornerRadius
            color: "transparent"
            clip: true
            visible: root.glassBgVisible

            Loader {
                id: hostBlur
                anchors.fill: parent
                active: !ThemeBackend.brutalUi && (root.wBlurEnabled || root.liquidForcedOn)
                function pokeTrack() { if (item) item.pokeTrack(); }
                sourceComponent: WallpaperBlur {
                    anchors.fill: parent
                    radius: glassBg.radius
                    visible: root.wBlurEnabled || root.liquidForcedOn
                    surfaceEnabled: root.wBlurEnabled || root.liquidForcedOn
                    forceEnabled: true
                    blurStrength: root.wBlur / 100
                    fillAlpha: 0.0
                    tint: root.wGlassEnabled ? Math.max(0.0, 0.25 * (1 - root.wGlass / 100)) : 0
                    liquidOverride: root.liquidOverride
                    standalone: true
                }
            }

            Loader {
                anchors.fill: parent
                active: !ThemeBackend.brutalUi && root.sharedPlateOn
                sourceComponent: WallpaperBlur {
                    anchors.fill: parent
                    radius: glassBg.radius
                    visible: root.sharedPlateOn
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: {
                    if (!root.glassBgVisible) return "transparent";
                    if (root.sharedPlateOn) return ThemeBackend.macosBlur ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity);
                    let c = ThemeBackend.base;
                    if (root.wGlassEnabled) {
                        let alpha = Math.max(0.16, 0.55 * (1.0 - (root.wGlass / 100) * 0.8));
                        return Qt.rgba(c.r, c.g, c.b, alpha);
                    } else if (root.liquidForcedOn && !root.wBlurEnabled) {
                        return Qt.rgba(c.r, c.g, c.b, 0.25);
                    } else {
                        return Qt.rgba(c.r, c.g, c.b, 0.55);
                    }
                }
            }

            border.width: root.outlineOn && !root.outlineOverlayVisible ? 1 : 0
            border.color: root.wGlassEnabled
                ? Qt.rgba(1, 1, 1, Math.min(0.40, 0.12 + (root.wGlass / 100) * 0.22))
                : Qt.alpha(ThemeBackend.mauve, contentContainer.isHovered ? 0.45 : 0.15)
            Behavior on border.color {
                ColorAnimation { duration: 200 }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.wCornerRadius
            color: "transparent"
            clip: true

            Loader {
                id: faceLoader
                property string widgetId: String(root.wId)
                property string wImagePath: imgResolver.resolved
                property string imagePath: imgResolver.resolved
                property string path: imgResolver.resolved
                anchors.fill: parent
                source: WidgetRegistry.faceFile(root.wType, root.wVariant)

                onLoaded: {
                    root.faceHasCardPlate = Boolean(item && (item.hostLiquidForced !== undefined || item.wantsSharedPlate === true));
                    root.faceHasNativeBlurPlate = Boolean(item && (item.hostLiquidForced !== undefined || item.wantsSharedPlate === true || item.cardRadius !== undefined));
                    if (item) {
                        try {
                            item.visible = true;
                            if (item.widgetId !== undefined) {
                                item.widgetId = Qt.binding(() => faceLoader.widgetId);
                            }
                            if (item.imagePath !== undefined) {
                                item.imagePath = Qt.binding(() => imgResolver.resolved);
                            }
                            if (item.wImagePath !== undefined) {
                                item.wImagePath = Qt.binding(() => imgResolver.resolved);
                            }
                            if (item.path !== undefined) {
                                item.path = Qt.binding(() => imgResolver.resolved);
                            }
                            if (item.widgetCornerRadius !== undefined) {
                                item.widgetCornerRadius = Qt.binding(() => root.widgetCornerRadius);
                            }
                            if (item.source !== undefined && typeof item.source === "string") {
                                item.source = Qt.binding(() => imgResolver.resolved);
                            }
                        } catch (e) {}
                    }
                    root.applyCustomProps();
                    root.updateEffectiveSize();
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.outlineRadius
            color: "transparent"
            border.width: root.outlineOverlayVisible ? 1 : 0
            border.color: root.wGlassEnabled
                ? Qt.rgba(1, 1, 1, Math.min(0.45, 0.18 + (root.wGlass / 100) * 0.22))
                : Qt.alpha(ThemeBackend.mauve, contentContainer.isHovered ? 0.55 : 0.38)
            Behavior on border.color {
                ColorAnimation { duration: 200 }
            }
        }

        Behavior on opacity { NumberAnimation { duration: 150 } }
        Behavior on rotation { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }
    }

    // ── iRiS-Style Desktop Selection Ring + Soft Outer Glow ──
    Item {
        id: auraContainer
        readonly property real ringGap: 4
        readonly property color ringColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.peach)
            ? ThemeBackend.peach
            : "#f5a97f"
        readonly property real ringRadius: Math.min(
            Math.min(width, height) / 2,
            root.outlineRadius + ringGap
        )

        width: root.effectiveWidth + (ringGap * 2)
        height: root.effectiveHeight + (ringGap * 2)
        x: root._contentCenterX - (width / 2)
        y: root._contentCenterY - (height / 2)
        rotation: root.wRotation || 0
        visible: opacity > 0.001
        opacity: (root.isSelected && !root.isDirectDragging) ? 1.0 : 0.0
        scale: (root.isSelected && !root.isDirectDragging) ? 1.0 : 0.97

        Behavior on opacity {
            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 220; easing.type: Easing.OutQuint }
        }

        // 1. Soft Outer Glow (zero-FBO translucent halo instead of MultiEffect blur)
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: auraContainer.ringRadius + 2
            color: "transparent"
            border.width: 4
            border.color: Qt.alpha(auraContainer.ringColor, 0.24)
        }

        // 2. Main Crisp Concentric Border
        Rectangle {
            anchors.fill: parent
            radius: auraContainer.ringRadius
            color: "transparent"
            border.width: 2
            border.color: auraContainer.ringColor
        }
    }

    MouseArea {
        id: widgetMenuArea
        x: contentContainer.x
        y: contentContainer.y
        width: contentContainer.width
        height: contentContainer.height
        hoverEnabled: true
        acceptedButtons: Qt.RightButton | (DesktopMenuController.isVisible ? Qt.LeftButton : 0)
        enabled: !root.isRedacting
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                DesktopMenuController.toggle(root.screen, root.animX + mouse.x, root.animY + mouse.y, "widget", root.wId, root.wX, root.wY, root.effectiveWidth, root.effectiveHeight);
            } else {
                DesktopMenuController.hide();
            }
        }
    }
}