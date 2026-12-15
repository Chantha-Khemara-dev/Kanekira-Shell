import QtQuick
import QtQuick.Window
import "../../"
import "../../reusables/display"

Item {
    id: stageField

    required property var repeater
    required property string selectedId
    property bool active: false

    property vector2d itemSize: Qt.vector2d(width, height)
    property vector2d origin: Qt.vector2d(0, 0)
    property real smoothing: 46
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

    property var coveredIds: ({})
    property int coveredCount: 0
    property int coverageRev: 0
    property real minWidgetDim: 120
    property real dragMotion: 0
    readonly property Item backdrop: stageBlur

    function isCovered(wId) {
        void stageField.coverageRev;
        return Boolean(wId && stageField.coveredIds[String(wId)]);
    }

    function putV4(name, a, b, c, d) {
        const v = stageField[name];
        if (v.x !== a || v.y !== b || v.z !== c || v.w !== d) {
            stageField[name] = Qt.vector4d(a, b, c, d);
        }
    }

    function rectGap(a, b) {
        const dx = Math.max(0, Math.max(b.x - (a.x + a.w), a.x - (b.x + b.w)));
        const dy = Math.max(0, Math.max(b.y - (a.y + a.h), a.y - (b.y + b.h)));
        return Math.sqrt(dx * dx + dy * dy);
    }

    function bumpMotion(dist) {
        if (dist > 0.25) {
            stageField.dragMotion = Math.min(1.0, stageField.dragMotion + dist / 30.0);
            if (!motionDecay.running) motionDecay.start();
        }
    }

    FrameAnimation {
        id: motionDecay
        onTriggered: {
            stageField.dragMotion *= Math.pow(0.88, frameTime / 0.016);
            if (stageField.dragMotion < 0.005) {
                stageField.dragMotion = 0;
                stop();
            }
        }
    }

    function rebuild() {
        if (itemSize.x !== width || itemSize.y !== height) {
            itemSize = Qt.vector2d(width, height);
        }

        const mergeOn = ThemeBackend.liquidGlassMerge !== false;
        const items = [];
        if (active && repeater && !ThemeBackend.brutalUi) {
            const count = repeater.count || 0;
            for (let i = 0; i < count; i++) {
                const it = repeater.itemAt(i);
                if (!it || !it.visible || !it.useUnifiedLiquid) continue;
                if (!(it.width > 0 && it.height > 0)) continue;
                const rad = Math.max(0, Math.min(it.liquidRadius, Math.min(it.width, it.height) * 0.5));
                const k = mergeOn ? Math.min(64, Math.max(36, Math.min(it.width, it.height) * 0.48)) : 0;
                items.push({
                    id: String(it.wId),
                    x: it.x,
                    y: it.y,
                    w: it.width,
                    h: it.height,
                    r: rad,
                    k: k,
                    selected: String(it.wId) === String(selectedId)
                });
            }
        }

        const MAX_SLOTS = 12;
        let chosen = items;
        if (items.length > MAX_SLOTS) {
            let anchor = items.find(it => it.selected) || items[0];
            chosen = items.slice().sort((a, b) => {
                if (a === anchor) return -1;
                if (b === anchor) return 1;
                return rectGap(anchor, a) - rectGap(anchor, b);
            }).slice(0, MAX_SLOTS);
        }

        const nextCov = {};
        let minD = 9999;
        const ks = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];
        for (let i = 0; i < MAX_SLOTS; i++) {
            const s = chosen[i];
            if (s) {
                nextCov[s.id] = true;
                minD = Math.min(minD, Math.min(s.w, s.h));
                putV4("s" + i, s.x, s.y, s.w, s.h);
                putV4("r" + i, s.r, s.r, s.r, s.r);
                ks[i] = s.k;
            } else {
                putV4("s" + i, 0, 0, 0, 0);
                putV4("r" + i, 0, 0, 0, 0);
            }
        }
        putV4("k0", ks[0], ks[1], ks[2], ks[3]);
        putV4("k1", ks[4], ks[5], ks[6], ks[7]);
        putV4("k2", ks[8], ks[9], ks[10], ks[11]);
        putV4("o0", 0, 0, 0, 0);
        putV4("o1", 0, 0, 0, 0);
        putV4("o2", 0, 0, 0, 0);

        minWidgetDim = minD < 9999 ? minD : 120;
        coveredIds = nextCov;
        coveredCount = chosen.length;
        coverageRev++;
    }

    function markDirty(motionDist) {
        if (motionDist) bumpMotion(motionDist);
        rebuild();
    }

    onActiveChanged: rebuild()
    onSelectedIdChanged: rebuild()
    onWidthChanged: rebuild()
    onHeightChanged: rebuild()

    Connections {
        target: ThemeBackend
        function onLiquidGlassMergeChanged() { stageField.rebuild(); }
    }

    WallpaperBlur {
        id: stageBlur
        anchors.fill: parent
        standalone: true
        interactiveHover: false
        staticGeometry: true
        radius: 0
        field: stageField
        crystalLens: true
        liquidOverride: 1
        forceEnabled: true
        surfaceEnabled: stageField.active && stageField.coveredCount > 0 && !ThemeBackend.brutalUi
        visible: stageField.active && stageField.coveredCount > 0 && !ThemeBackend.brutalUi
        motionAmount: stageField.dragMotion
        bezelSize: Math.max(10, Math.min(15, stageField.minWidgetDim * 0.14))
    }
}
