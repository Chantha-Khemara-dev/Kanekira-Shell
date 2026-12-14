import QtQuick
import QtQuick.Window
import Quickshell
import "../"
import "../reusables/display"

Item {
    id: fieldRoot

    property string screenName: ""
    property string widgetId: ""
    property real shapeX: 0
    property real shapeY: 0
    property real shapeW: 0
    property real shapeH: 0
    property real shapeRadius: 18
    property real panelOriginX: 0
    property real panelOriginY: 0
    property bool active: false
    property real mergeRadius: Math.min(54, Math.max(28, Math.min(shapeW, shapeH) * 0.42))
    property real motionAmount: 0
    property real tint: 0

    readonly property string surfaceId: "widget:" + widgetId
    readonly property bool isLive: active && screenName !== "" && widgetId !== "" && shapeW > 0 && shapeH > 0
    readonly property Item backdrop: blur

    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d origin: Qt.vector2d(panelOriginX, panelOriginY)
    property real smoothing: mergeRadius
    property real dpr: Screen.devicePixelRatio

    property vector4d s0: Qt.vector4d(0, 0, 0, 0)
    property vector4d s1: Qt.vector4d(0, 0, 0, 0)
    property vector4d s2: Qt.vector4d(0, 0, 0, 0)
    property vector4d s3: Qt.vector4d(0, 0, 0, 0)
    property vector4d s4: Qt.vector4d(0, 0, 0, 0)
    property vector4d s5: Qt.vector4d(0, 0, 0, 0)
    property vector4d r0: Qt.vector4d(0, 0, 0, 0)
    property vector4d r1: Qt.vector4d(0, 0, 0, 0)
    property vector4d r2: Qt.vector4d(0, 0, 0, 0)
    property vector4d r3: Qt.vector4d(0, 0, 0, 0)
    property vector4d r4: Qt.vector4d(0, 0, 0, 0)
    property vector4d r5: Qt.vector4d(0, 0, 0, 0)
    property vector4d k0: Qt.vector4d(0, 0, 0, 0)
    property vector4d k1: Qt.vector4d(0, 0, 0, 0)
    property vector4d o0: Qt.vector4d(0, 0, 0, 0)
    property vector4d o1: Qt.vector4d(0, 0, 0, 0)

    property bool _ready: false
    property bool _inRebuild: false
    property string _lastScreen: ""
    property string _lastId: ""

    function pokeTrack() {
        if (blur) blur.pokeTrack();
    }

    function refreshGeometry() {
        if (blur) blur.refreshGeometry();
    }

    function putV4(name, a, b, c, d) {
        const v = fieldRoot[name];
        if (v.x !== a || v.y !== b || v.z !== c || v.w !== d) {
            fieldRoot[name] = Qt.vector4d(a, b, c, d);
        }
    }

    function rectGap(ax, ay, aw, ah, bx, by, bw, bh) {
        const dx = Math.max(0, Math.max(bx - (ax + aw), ax - (bx + bw)));
        const dy = Math.max(0, Math.max(by - (ay + ah), ay - (by + bh)));
        return Math.sqrt(dx * dx + dy * dy);
    }

    function rebuild(publishSelf) {
        if (!_ready || _inRebuild) return;
        _inRebuild = true;

        const rad = Math.max(0, Math.min(shapeRadius, Math.min(shapeW, shapeH) * 0.5));
        const k = Math.max(0, mergeRadius);

        if (origin.x !== panelOriginX || origin.y !== panelOriginY) {
            origin = Qt.vector2d(panelOriginX, panelOriginY);
        }
        if (itemSize.x !== width || itemSize.y !== height) {
            itemSize = Qt.vector2d(width, height);
        }
        if (smoothing !== k) {
            smoothing = k;
        }

        if (publishSelf) {
            if (isLive) {
                SurfaceField.publish(screenName, surfaceId, {
                    kind: "widget",
                    attachTo: ["widget", "bar", "dock"],
                    smoothing: k,
                    x: shapeX,
                    y: shapeY,
                    w: shapeW,
                    h: shapeH,
                    r: [rad, rad, rad, rad]
                });
            } else if (_lastScreen !== "" && _lastId !== "") {
                SurfaceField.withdraw(_lastScreen, _lastId);
            }
        }

        const mergeOn = ThemeBackend.liquidGlassMerge !== false;
        const slots = [];
        const roles = [];
        if (isLive) {
            slots.push({ x: shapeX, y: shapeY, w: shapeW, h: shapeH, r: [rad, rad, rad, rad], k: mergeOn ? k : 0 });
            roles.push(0);

            if (mergeOn) {
                const barDockMergeOn = ThemeBackend.liquidGlassBarDockMerge !== false;
                const all = SurfaceField.shapesOn(screenName);
                const candidates = [];
                for (const id in all) {
                    if (id === surfaceId) continue;
                    const e = all[id];
                    if (!e || !(e.w > 0 && e.h > 0)) continue;
                    const isBarOrDock = (e.kind === "bar" || e.kind === "bar-pill" || e.kind === "dock" || e.kind === "dock-pill");
                    if (e.kind !== "widget" && !(barDockMergeOn && isBarOrDock)) continue;
                    const gap = rectGap(shapeX, shapeY, shapeW, shapeH, e.x, e.y, e.w, e.h);
                    const maxReach = Math.max(k, e.smoothing || 0) + 120;
                    if (gap <= maxReach) {
                        candidates.push({ id: id, shape: e, gap: gap });
                    }
                }
                candidates.sort((a, b) => a.gap - b.gap);

                for (let i = 0; i < candidates.length && slots.length < 6; i++) {
                    const c = candidates[i];
                    const e = c.shape;
                    const er = e.r || [0, 0, 0, 0];
                    // Deterministic peer tie-breaker for widgets: higher surfaceId
                    // renders the liquid bridge clipped cleanly at the lower surfaceId's
                    // boundary (role 1 = owner/cutout, role 2 = dependent/no-bridge).
                    // Bar & dock always act as owners (role 1).
                    const role = (e.kind === "bar" || e.kind === "bar-pill" || e.kind === "dock" || e.kind === "dock-pill")
                        ? 1
                        : (c.id < surfaceId ? 1 : 2);
                    slots.push({
                        x: e.x,
                        y: e.y,
                        w: e.w,
                        h: e.h,
                        r: [er[0] || 0, er[1] || 0, er[2] || 0, er[3] || 0],
                        k: Math.max(k, e.smoothing || 0)
                    });
                    roles.push(role);
                }
            }
        }

        const ks = [0, 0, 0, 0, 0, 0];
        const os = [0, 0, 0, 0, 0, 0];
        for (let i = 0; i < 6; i++) {
            const s = slots[i];
            if (s) {
                putV4("s" + i, s.x, s.y, s.w, s.h);
                putV4("r" + i, s.r[0], s.r[1], s.r[2], s.r[3]);
                ks[i] = s.k;
                os[i] = roles[i];
            } else {
                putV4("s" + i, 0, 0, 0, 0);
                putV4("r" + i, 0, 0, 0, 0);
            }
        }
        putV4("k0", ks[0], ks[1], ks[2], ks[3]);
        putV4("k1", ks[4], ks[5], 0, 0);
        putV4("o0", os[0], os[1], os[2], os[3]);
        putV4("o1", os[4], os[5], 0, 0);

        _inRebuild = false;
    }

    onShapeXChanged: rebuild(true)
    onShapeYChanged: rebuild(true)
    onShapeWChanged: rebuild(true)
    onShapeHChanged: rebuild(true)
    onShapeRadiusChanged: rebuild(true)
    onMergeRadiusChanged: rebuild(true)
    onPanelOriginXChanged: rebuild(false)
    onPanelOriginYChanged: rebuild(false)
    onWidthChanged: rebuild(false)
    onHeightChanged: rebuild(false)
    onActiveChanged: rebuild(true)

    onScreenNameChanged: {
        if (_lastScreen !== "" && _lastId !== "") SurfaceField.withdraw(_lastScreen, _lastId);
        _lastScreen = screenName;
        _lastId = surfaceId;
        rebuild(true);
    }

    onSurfaceIdChanged: {
        if (_lastScreen !== "" && _lastId !== "") SurfaceField.withdraw(_lastScreen, _lastId);
        _lastScreen = screenName;
        _lastId = surfaceId;
        rebuild(true);
    }

    Connections {
        target: SurfaceField
        function onRevisionChanged() {
            if (!fieldRoot._inRebuild && fieldRoot.isLive) {
                fieldRoot.rebuild(false);
            }
        }
    }

    Connections {
        target: ThemeBackend
        function onLiquidGlassMergeChanged() { fieldRoot.rebuild(false); }
        function onLiquidGlassBarDockMergeChanged() { fieldRoot.rebuild(false); }
    }

    Component.onCompleted: {
        _ready = true;
        _lastScreen = screenName;
        _lastId = surfaceId;
        rebuild(true);
    }

    Component.onDestruction: {
        _ready = false;
        if (_lastScreen !== "" && _lastId !== "") {
            SurfaceField.withdraw(_lastScreen, _lastId);
        }
    }

    WallpaperBlur {
        id: blur
        anchors.fill: parent
        standalone: true
        radius: 0
        field: fieldRoot
        crystalLens: true
        liquidOverride: 1
        forceEnabled: true
        surfaceEnabled: fieldRoot.isLive
        visible: fieldRoot.isLive
        tint: fieldRoot.tint
        motionAmount: fieldRoot.motionAmount
        bezelSize: Math.max(10, Math.min(15, Math.min(fieldRoot.shapeW, fieldRoot.shapeH) * 0.14))
    }
}
