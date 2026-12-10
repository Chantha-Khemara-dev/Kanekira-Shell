import QtQuick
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
    property bool isWidgetLiquidHost: true

    // Frost behind the face, per widget: `wBlur` in the layout (0-100 %). Absent means off, so a widget frosts only
    // when someone asks it to (one widget's blur never spills onto its neighbours).
    readonly property real wBlur: {
        const raw = root.customProps ? root.customProps.wBlur : undefined
        const v = Number(raw)
        return raw === undefined || raw === null || raw === "" || isNaN(v) ? 0 : Math.max(0, Math.min(100, v))
    }
    readonly property bool wBlurEnabled: root.wBlur > 0

    // Per-widget glass transparency (0-100 %). Higher values make the frosted
    // background more see-through without fading the widget's contents.
    readonly property real wGlass: {
        const raw = root.customProps ? root.customProps.wGlass : undefined
        const v = Number(raw)
        return raw === undefined || raw === null || raw === "" || isNaN(v) ? 0 : Math.max(0, Math.min(100, v))
    }
    readonly property bool wGlassEnabled: root.wGlass > 0

    // Per-widget Liquid Glass (0/1 in customProps.wLiquid). Absent means
    // "follow the global theme", so widgets that never set it keep whatever
    // the theme does; setting it here changes this widget only.
    readonly property var wLiquidRaw: root.customProps ? root.customProps.wLiquid : undefined
    // -1 = cleared override ("shared", follows theme): ListModel cannot unset a role.
    readonly property bool hasLiquidOverride: root.wLiquidRaw !== undefined && root.wLiquidRaw !== null && root.wLiquidRaw !== ""
        && root.wLiquidRaw !== -1 && root.wLiquidRaw !== "-1"
    readonly property bool liquidEnabled: root.hasLiquidOverride
        ? (root.wLiquidRaw === true || root.wLiquidRaw === 1 || root.wLiquidRaw === "1" || root.wLiquidRaw === "true")
        : ThemeBackend.liquidGlass
    readonly property int liquidOverride: root.hasLiquidOverride ? (root.liquidEnabled ? 1 : 0) : -1
    // Explicitly switched on for this widget alone: enough to show its plate
    // even when Frost/Glass are both 0 and the global theme has no blur.
    readonly property bool liquidForcedOn: root.hasLiquidOverride && root.liquidEnabled
    readonly property bool glassBgVisible: root.wBlurEnabled || root.wGlassEnabled || root.liquidForcedOn
    readonly property real glassFillAlpha: root.wGlassEnabled
        ? Math.max(0.05, Math.min(1, ThemeBackend.elementOpacity * (1 - root.wGlass / 100)))
        : ThemeBackend.elementOpacity

    // Per-widget corner radius (`wRadius` in customProps, px). Absent means
    // "follow the theme", like wBlur/wGlass above.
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
    // Host → face: faces that draw their own card bind `widgetCornerRadius`
    // (set on load below) so Corners changes the face silhouette too, not
    // just the plate behind it. -1 = Auto (face keeps its theme radius).
    readonly property real widgetCornerRadius: root.cornerRadiusExplicit ? root.wCornerRadius : -1
    readonly property real outlineRadius: root.cornerRadiusExplicit ? root.wCornerRadius
        : ThemeBackend.clampedBorderRadius
    // Host → face plate overrides (Background cards): -1 = Shared (no override,
    // face keeps its own card), otherwise the slider value (0 = off).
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

    // Per-widget outline (`wOutline` 0/1). Absent keeps today's border.
    readonly property bool outlineOn: {
        const raw = root.customProps ? root.customProps.wOutline : undefined
        return raw === undefined || raw === null || raw === ""
            ? true : (raw === true || raw === 1 || raw === "1" || raw === "true")
    }
    readonly property bool wOutlineExplicit: {
        const raw = root.customProps ? root.customProps.wOutline : undefined
        return raw === true || raw === 1 || raw === "1" || raw === "true"
    }
    // Border overlay above the face (faces that draw their own opaque card
    // would otherwise hide the plate border entirely).
    readonly property bool outlineOverlayVisible: root.outlineOn
        && (root.glassBgVisible || root.wOutlineExplicit)

    readonly property real auraMargin: 8

    readonly property bool isSelected: typeof DesktopMenuController !== "undefined"
        && DesktopMenuController.isVisible
        && DesktopMenuController.mode === "widget"
        && DesktopMenuController.targetWidgetId === String(root.wId)
        && (!DesktopMenuController.screen || !root.screen || !DesktopMenuController.screen.name || !root.screen.name || DesktopMenuController.screen.name === root.screen.name)

    // This widget is being dragged directly from the desktop menu's drag
    // handle: position animation must stay off so it follows the pointer
    // exactly instead of chasing every step with a 400ms animation.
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

    // Recapture the wallpaper scene when this window moves, or when it
    // reappears after editing finishes (Done): the blur's own x/y never
    // changes in those cases, so geometry tracking would otherwise stay
    // stale from before the move.
    onWXChanged: hostBlur.pokeTrack()
    onWYChanged: hostBlur.pokeTrack()
    onVisibleChanged: if (visible) hostBlur.pokeTrack()
    onIsRedactingChanged: if (!isRedacting) hostBlur.pokeTrack()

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
    margins.left: animX - root.auraMargin
    margins.top: animY - root.auraMargin

    implicitWidth: ((Math.round(wRotation || 0) % 180 === 0) ? effectiveWidth : effectiveHeight) + (root.auraMargin * 2)
    implicitHeight: ((Math.round(wRotation || 0) % 180 === 0) ? effectiveHeight : effectiveWidth) + (root.auraMargin * 2)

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

    RandomImageResolver {
        id: imgResolver
        source: root.wImagePath
        intervalMs: (root.customProps && Number(root.customProps.randomInterval) > 0) ? Number(root.customProps.randomInterval) * 1000 : 300000
    }

    // 🌟 Container for Hover Spring Animation & Glassmorphism Background Shell
    Item {
        id: contentContainer
        width: root.effectiveWidth
        height: root.effectiveHeight
        anchors.centerIn: parent
        rotation: root.wRotation || 0
        opacity: root.wOpacity

        // Host proxy for faces: on the desktop the host root is a PanelWindow,
        // whose `.parent` chain face items can never walk up to (items stop at
        // the window's contentItem). Faces resolve their per-widget Liquid
        // Glass override by walking ancestors, so surface it here on an Item.
        property bool isWidgetLiquidHost: true
        readonly property int liquidOverride: root.liquidOverride
        readonly property real widgetCornerRadius: root.widgetCornerRadius
        readonly property real widgetBlurOverride: root.widgetBlurOverride
        readonly property real widgetGlassOverride: root.widgetGlassOverride
        readonly property bool outlineOn: root.outlineOn

        // 🌟 Smooth Spring Animation on Hover
        property bool isHovered: widgetMenuArea.containsMouse
        scale: isHovered && !root.isRedacting ? 1.025 : 1.0
        Behavior on scale {
            SpringAnimation {
                spring: 3.5
                damping: 0.35
                mass: 0.8
            }
        }

        // 🌟 Glassmorphism Background Effect (independent blur and glass controls)
        Rectangle {
            id: glassBg
            anchors.fill: parent
            radius: root.wCornerRadius
            color: "transparent"
            clip: true
            visible: root.glassBgVisible

            // 1. Wallpaper Blur layer (active and blurring strictly when wBlur > 0)
            WallpaperBlur {
                id: hostBlur
                anchors.fill: parent
                radius: parent.radius
                visible: root.wBlurEnabled || root.liquidForcedOn
                surfaceEnabled: root.wBlurEnabled || root.liquidForcedOn
                forceEnabled: true
                blurStrength: root.wBlur / 100
                fillAlpha: 0.0
                tint: root.wGlassEnabled ? Math.max(0.0, 0.25 * (1 - root.wGlass / 100)) : 0
                liquidOverride: root.liquidOverride
                standalone: true
            }

            // 2. Tinted Glass / Frosted Surface layer (independent of theme opacity)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: {
                    if (!root.glassBgVisible) return "transparent";
                    let c = ThemeBackend.base;
                    if (root.wGlassEnabled) {
                        // Glass mode: transparency scales with wGlass
                        let alpha = Math.max(0.06, 0.52 * (1.0 - (root.wGlass / 100) * 0.85));
                        return Qt.rgba(c.r, c.g, c.b, alpha);
                    } else if (root.liquidForcedOn && !root.wBlurEnabled) {
                        // Liquid only: let the liquid scene show through
                        return Qt.rgba(c.r, c.g, c.b, 0.10);
                    } else {
                        // Blur only: solid frosted container tint
                        return Qt.rgba(c.r, c.g, c.b, 0.55);
                    }
                }
            }

            // 3. Glass / hover border highlight (overlay above face owns it when visible)
            border.width: root.outlineOn && !root.outlineOverlayVisible ? 1 : 0
            border.color: root.wGlassEnabled
                ? Qt.rgba(1, 1, 1, Math.min(0.40, 0.12 + (root.wGlass / 100) * 0.22))
                : Qt.alpha(ThemeBackend.mauve, contentContainer.isHovered ? 0.45 : 0.15)
            Behavior on border.color {
                ColorAnimation { duration: 200 }
            }
        }

        // Bounds-clip the face. Rounded corners come from the host→face
        // `widgetCornerRadius` binding (a Rectangle clip is square-only).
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

        // Outline above the face (same colors as the plate border).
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

    Item {
        id: auraContainer
        width: root.effectiveWidth + (root.auraMargin * 2)
        height: root.effectiveHeight + (root.auraMargin * 2)
        anchors.centerIn: parent
        rotation: root.wRotation || 0
        visible: opacity > 0.001
        opacity: root.isSelected ? 1.0 : 0.0

        Behavior on opacity {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutQuad
            }
        }

        SelectionOutline {
            anchors.fill: parent
            running: root.isSelected && auraContainer.opacity > 0.001
        }
    }

    MouseArea {
        id: widgetMenuArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.RightButton | (DesktopMenuController.isVisible ? Qt.LeftButton : 0)
        enabled: !root.isRedacting
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                DesktopMenuController.toggle(root.screen, (root.animX - root.auraMargin) + mouse.x, (root.animY - root.auraMargin) + mouse.y, "widget", root.wId, root.wX, root.wY, root.effectiveWidth, root.effectiveHeight);
            } else {
                DesktopMenuController.hide();
            }
        }
    }
}
