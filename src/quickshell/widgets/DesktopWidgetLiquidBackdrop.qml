import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Wayland
import "../"
import "../reusables/display"

PanelWindow {
    id: backdropWin

    required property var targetScreen
    required property var widgetInstantiator
    property bool isRedacting: false

    screen: targetScreen
    color: "transparent"
    visible: true
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "qs-widget-liquid-backdrop-" + ((targetScreen && targetScreen.name) ? targetScreen.name : "default")

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // 100% click-through so every mouse/touch event goes straight to widgets & desktop.
    mask: Region {}

    readonly property string screenName: (targetScreen && targetScreen.name) ? targetScreen.name : ""

    property var coveredIds: ({})
    property int coveredCount: 0
    property int coverageRev: 0
    property real minWidgetDim: 120
    property real dragMotion: 0
    property bool _inRebuild: false

    readonly property bool hasCoverage: !ThemeBackend.brutalUi && coveredCount > 0 && width > 0 && height > 0
    readonly property bool active: hasCoverage && !isRedacting
    readonly property Item backdrop: blurLoader.item ? blurLoader.item : null

    function isCovered(wId) {
        void backdropWin.coverageRev;
        return Boolean(wId && backdropWin.coveredIds[String(wId)]);
    }

    function putV4(name, a, b, c, d) {
        const v = fieldItem[name];
        if (v.x !== a || v.y !== b || v.z !== c || v.w !== d) {
            fieldItem[name] = Qt.vector4d(a, b, c, d);
        }
    }

    function rectGap(a, b) {
        const dx = Math.max(0, Math.max(b.x - (a.x + a.w), a.x - (b.x + b.w)));
        const dy = Math.max(0, Math.max(b.y - (a.y + a.h), a.y - (b.y + b.h)));
        return Math.sqrt(dx * dx + dy * dy);
    }

    function bumpMotion(dist) {
        if (dist > 0.25) {
            backdropWin.dragMotion = Math.min(1.0, backdropWin.dragMotion + dist / 30.0);
            if (!motionDecay.running) motionDecay.start();
        }
    }

    FrameAnimation {
        id: motionDecay
        onTriggered: {
            backdropWin.dragMotion *= Math.pow(0.88, frameTime / 0.016);
            if (backdropWin.dragMotion < 0.005) {
                backdropWin.dragMotion = 0;
                stop();
            }
        }
    }

    function rebuild() {
        if (_inRebuild) return;
        _inRebuild = true;

        const mergeOn = ThemeBackend.liquidGlassMerge !== false;
        const items = [];
        // Keep widget coverage intact while redacting so widgets never flip
        // coveredByBackdrop/auraMargin or resize their PanelWindows on toggle.
        if (!ThemeBackend.brutalUi && widgetInstantiator) {
            const count = widgetInstantiator.count || 0;
            for (let i = 0; i < count; i++) {
                const w = widgetInstantiator.objectAt(i);
                if (!w || !w.visible || !w.useUnifiedLiquid) continue;
                const sw = w._visualW || 0;
                const sh = w._visualH || 0;
                if (!(sw > 0 && sh > 0)) continue;
                const rad = Math.max(0, Math.min(w.liquidRadius, Math.min(sw, sh) * 0.5));
                const k = mergeOn ? Math.min(64, Math.max(36, Math.min(sw, sh) * 0.48)) : 0;
                items.push({
                    id: String(w.wId),
                    x: w.animX,
                    y: w.animY,
                    w: sw,
                    h: sh,
                    r: rad,
                    k: k,
                    priority: (w.isDirectDragging ? 2 : (w.isSelected ? 1 : 0))
                });
            }
        }

        const MAX_SLOTS = 12;
        const barDockMergeOn = mergeOn && (ThemeBackend.liquidGlassBarDockMerge !== false);
        const candidates = [];
        if (!isRedacting && barDockMergeOn && items.length > 0 && screenName !== "") {
            const all = SurfaceField.shapesOn(screenName);
            for (const id in all) {
                const e = all[id];
                if (!e || !(e.w > 0 && e.h > 0)) continue;
                if (e.kind !== "bar" && e.kind !== "bar-pill" && e.kind !== "dock" && e.kind !== "dock-pill") continue;
                const pillMinDim = Math.min(e.w, e.h);
                const mergeThresh = Math.min(44, Math.max(24, pillMinDim * 0.85));
                let bestGap = Infinity;
                let bestPrio = -1;
                for (let j = 0; j < items.length; j++) {
                    const g = rectGap(items[j], e);
                    if (g <= mergeThresh && (g < bestGap || (g === bestGap && items[j].priority > bestPrio))) {
                        bestGap = g;
                        bestPrio = items[j].priority;
                    }
                }
                if (bestGap <= mergeThresh) {
                    candidates.push({ id: id, e: e, gap: bestGap, prio: bestPrio });
                }
            }
            candidates.sort((a, b) => (b.prio !== a.prio) ? (b.prio - a.prio) : (a.gap - b.gap));
        }

        const reservedForBarDock = Math.min(candidates.length, 4);
        const maxWidgets = MAX_SLOTS - reservedForBarDock;
        let chosen = items;
        if (items.length > maxWidgets) {
            let anchor = items.slice().sort((a, b) => b.priority - a.priority)[0];
            chosen = items.slice().sort((a, b) => {
                if (a === anchor) return -1;
                if (b === anchor) return 1;
                return rectGap(anchor, a) - rectGap(anchor, b);
            }).slice(0, maxWidgets);
        }

        const nextCov = {};
        let minD = 9999;
        const ks = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        const os = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        const slots = [];
        for (let i = 0; i < chosen.length && slots.length < MAX_SLOTS; i++) {
            const s = chosen[i];
            nextCov[s.id] = true;
            minD = Math.min(minD, Math.min(s.w, s.h));
            slots.push({ x: s.x, y: s.y, w: s.w, h: s.h, r: [s.r, s.r, s.r, s.r], k: s.k, role: 0 });
        }

        const nextMerged = {};
        if (!isRedacting && barDockMergeOn && slots.length > 0 && slots.length < MAX_SLOTS && screenName !== "") {
            for (let i = 0; i < candidates.length && slots.length < MAX_SLOTS; i++) {
                const c = candidates[i];
                const e = c.e;
                const er = e.r || [0, 0, 0, 0];
                // Use role 0 so the merging navbar/dock pill and widget fuse into
                // one uninterrupted glass shape; the pill hides its own standalone
                // backdrop while listed in SurfaceField.mergedShapes.
                slots.push({
                    x: e.x, y: e.y, w: e.w, h: e.h,
                    r: [er[0] || 0, er[1] || 0, er[2] || 0, er[3] || 0],
                    k: Math.min(44, Math.max(16, Math.min(e.w, e.h) * 0.80)),
                    role: 0
                });
                nextMerged[c.id] = true;
            }
        }
        if (screenName !== "") {
            SurfaceField.setMerged(screenName, nextMerged);
        }

        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
        for (let i = 0; i < MAX_SLOTS; i++) {
            const s = slots[i];
            if (s) {
                putV4("s" + i, s.x, s.y, s.w, s.h);
                putV4("r" + i, s.r[0], s.r[1], s.r[2], s.r[3]);
                ks[i] = s.k;
                os[i] = s.role;
                if (s.x < minX) minX = s.x;
                if (s.y < minY) minY = s.y;
                if (s.x + s.w > maxX) maxX = s.x + s.w;
                if (s.y + s.h > maxY) maxY = s.y + s.h;
            } else {
                putV4("s" + i, 0, 0, 0, 0);
                putV4("r" + i, 0, 0, 0, 0);
            }
        }
        putV4("k0", ks[0], ks[1], ks[2], ks[3]);
        putV4("k1", ks[4], ks[5], ks[6], ks[7]);
        putV4("k2", ks[8], ks[9], ks[10], ks[11]);
        putV4("o0", os[0], os[1], os[2], os[3]);
        putV4("o1", os[4], os[5], os[6], os[7]);
        putV4("o2", os[8], os[9], os[10], os[11]);

        // Crop fieldItem tightly to the active widgets' union bounding box
        // (with 64px quantization + hysteresis) so liquid_glass.frag and the
        // content FBO never waste GPU fillrate on empty screen pixels, while
        // avoiding FBO reallocations during smooth dragging.
        if (slots.length > 0 && width > 0 && height > 0) {
            const pad = 72;
            const reqX0 = Math.max(0, Math.floor((minX - pad) / 64) * 64);
            const reqY0 = Math.max(0, Math.floor((minY - pad) / 64) * 64);
            const reqX1 = Math.min(width, Math.ceil((maxX + pad) / 64) * 64);
            const reqY1 = Math.min(height, Math.ceil((maxY + pad) / 64) * 64);
            const curX0 = fieldItem.x;
            const curY0 = fieldItem.y;
            const curX1 = curX0 + fieldItem.width;
            const curY1 = curY0 + fieldItem.height;
            const anyDragging = items.some(it => it.priority >= 2);
            const fitsCurrent = fieldItem.width > 0 && fieldItem.height > 0
                && (minX - 48) >= curX0 && (minY - 48) >= curY0
                && (maxX + 48) <= curX1 && (maxY + 48) <= curY1;
            const excessSlack = (curX1 - curX0) - (reqX1 - reqX0) > 192
                || (curY1 - curY0) - (reqY1 - reqY0) > 192;
            if (!fitsCurrent || (!anyDragging && excessSlack)) {
                const bx = reqX0;
                const by = reqY0;
                const bw = Math.max(1, reqX1 - reqX0);
                const bh = Math.max(1, reqY1 - reqY0);
                if (fieldItem.x !== bx) fieldItem.x = bx;
                if (fieldItem.y !== by) fieldItem.y = by;
                if (fieldItem.width !== bw) fieldItem.width = bw;
                if (fieldItem.height !== bh) fieldItem.height = bh;
                if (fieldItem.origin.x !== bx || fieldItem.origin.y !== by) fieldItem.origin = Qt.vector2d(bx, by);
                if (fieldItem.itemSize.x !== bw || fieldItem.itemSize.y !== bh) fieldItem.itemSize = Qt.vector2d(bw, bh);
                if (blurLoader.item) blurLoader.item.refreshGeometry();
            }
        }

        minWidgetDim = minD < 9999 ? minD : 120;
        coveredIds = nextCov;
        coveredCount = chosen.length;
        coverageRev++;
        _inRebuild = false;
    }

    function markDirty(motionDist) {
        if (motionDist) bumpMotion(motionDist);
        rebuild();
    }

    onIsRedactingChanged: rebuild()
    onWidthChanged: rebuild()
    onHeightChanged: rebuild()
    Component.onDestruction: {
        if (screenName !== "") SurfaceField.setMerged(screenName, {});
    }

    Connections {
        target: SurfaceField
        function onRevisionChanged() {
            if (!backdropWin._inRebuild && backdropWin.active) {
                backdropWin.rebuild();
            }
        }
    }

    Connections {
        target: ThemeBackend
        function onBrutalUiChanged() { backdropWin.rebuild(); }
        function onLiquidGlassChanged() { backdropWin.rebuild(); }
        function onLiquidGlassMergeChanged() { backdropWin.rebuild(); }
        function onLiquidGlassBarDockMergeChanged() { backdropWin.rebuild(); }
    }

    // QQuickItem carrier for WallpaperBlur.field / LiquidGlass.field (which require Item, not PanelWindow).
    Item {
        id: fieldItem
        x: 0
        y: 0
        width: backdropWin.width
        height: backdropWin.height

        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d origin: Qt.vector2d(0, 0)
        property real smoothing: 52
        property real dpr: Screen.devicePixelRatio

        property vector4d s0: Qt.vector4d(0, 0, 0, 0)
        property vector4d s1: Qt.vector4d(0, 0, 0, 0)
        property vector4d s2: Qt.vector4d(0, 0, 0, 0)
        property vector4d s3: Qt.vector4d(0, 0, 0, 0)
        property vector4d s4: Qt.vector4d(0, 0, 0, 0)
        property vector4d s5: Qt.vector4d(0, 0, 0, 0)
        property vector4d s6: Qt.vector4d(0, 0, 0, 0)
        property vector4d s7: Qt.vector4d(0, 0, 0, 0)
        property vector4d s8: Qt.vector4d(0, 0, 0, 0)
        property vector4d s9: Qt.vector4d(0, 0, 0, 0)
        property vector4d s10: Qt.vector4d(0, 0, 0, 0)
        property vector4d s11: Qt.vector4d(0, 0, 0, 0)
        property vector4d r0: Qt.vector4d(0, 0, 0, 0)
        property vector4d r1: Qt.vector4d(0, 0, 0, 0)
        property vector4d r2: Qt.vector4d(0, 0, 0, 0)
        property vector4d r3: Qt.vector4d(0, 0, 0, 0)
        property vector4d r4: Qt.vector4d(0, 0, 0, 0)
        property vector4d r5: Qt.vector4d(0, 0, 0, 0)
        property vector4d r6: Qt.vector4d(0, 0, 0, 0)
        property vector4d r7: Qt.vector4d(0, 0, 0, 0)
        property vector4d r8: Qt.vector4d(0, 0, 0, 0)
        property vector4d r9: Qt.vector4d(0, 0, 0, 0)
        property vector4d r10: Qt.vector4d(0, 0, 0, 0)
        property vector4d r11: Qt.vector4d(0, 0, 0, 0)
        property vector4d k0: Qt.vector4d(0, 0, 0, 0)
        property vector4d k1: Qt.vector4d(0, 0, 0, 0)
        property vector4d k2: Qt.vector4d(0, 0, 0, 0)
        property vector4d o0: Qt.vector4d(0, 0, 0, 0)
        property vector4d o1: Qt.vector4d(0, 0, 0, 0)
        property vector4d o2: Qt.vector4d(0, 0, 0, 0)

        Loader {
            id: blurLoader
            anchors.fill: parent
            active: backdropWin.hasCoverage
            visible: backdropWin.active
            sourceComponent: WallpaperBlur {
                anchors.fill: parent
                standalone: true
                interactiveHover: false
                staticGeometry: true
                radius: 0
                field: fieldItem
                crystalLens: true
                liquidOverride: 1
                forceEnabled: true
                surfaceEnabled: backdropWin.hasCoverage
                visible: backdropWin.active
                motionAmount: backdropWin.dragMotion
                bezelSize: Math.max(10, Math.min(14, backdropWin.minWidgetDim * 0.14))
            }
        }
    }
}
