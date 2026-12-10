import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import ".."
import "../../reusables"

Item {
    id: bottomChrome

    readonly property var widgetProxy: parent
    readonly property var preview: parent.preview
    readonly property var redactorMode: parent.redactorMode
    required property Item backdropItem
    property bool dragging: false
    // True while any PillSlider in the settings sheet is being dragged.
    // Sheet snapping is frozen during the drag (see snapToScreen).
    property bool sliderDragging: false

    function s(val) { return Scaler.s(val); }

    component PillSlider: Item {
        id: psRoot
        property real minVal: 0
        property real maxVal: 1
        property real value: 0.5
        property color accentColor: ThemeBackend.text
        property color bgColor: Qt.rgba(1, 1, 1, 0.14)
        signal moved(real val)
        signal doubleClicked()
        implicitHeight: bottomChrome.s(30)

        readonly property real norm: maxVal > minVal ? Math.max(0, Math.min(1, (value - minVal) / (maxVal - minVal))) : 0

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: psRoot.bgColor
            clip: true

            Rectangle {
                width: Math.max(height, parent.width * psRoot.norm)
                height: parent.height
                radius: height / 2
                color: psRoot.accentColor
            }
        }

        // iRiS knob: big white circle riding the pill (slides smoothly).
        Rectangle {
            width: psRoot.height - bottomChrome.s(6)
            height: width
            radius: width / 2
            y: (psRoot.height - height) / 2
            x: bottomChrome.s(3) + psRoot.norm * Math.max(0, psRoot.width - width - bottomChrome.s(6))
            color: ThemeBackend.text
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.18)
            Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function updateFromX(mx) {
                let ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                psRoot.moved(psRoot.minVal + ratio * (psRoot.maxVal - psRoot.minVal));
            }
            // Freeze sheet snapping for the whole drag: resizing the
            // widget (Scale) re-glues the sheet to the widget's new edge
            // every 16ms, which slid the sheet — and this slider — under
            // the cursor, feeding back into the value and shaking.
            onPressed: mouse => { bottomChrome.sliderDragging = true; updateFromX(mouse.x); }
            onDoubleClicked: psRoot.doubleClicked()
            onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
            onReleased: bottomChrome.sliderDragging = false
            onCanceled: bottomChrome.sliderDragging = false
        }
    }

    // iRiS-style OFF/ON segmented toggle (Look tab rows).
    component SegToggle: Rectangle {
        id: segRoot
        property bool value: false
        signal toggled(bool v)
        implicitWidth: bottomChrome.s(96)
        implicitHeight: bottomChrome.s(28)
        radius: bottomChrome.s(14)
        color: Qt.rgba(1, 1, 1, 0.07)
        RowLayout {
            anchors.fill: parent
            anchors.margins: bottomChrome.s(3)
            spacing: bottomChrome.s(2)
            Repeater {
                model: [
                    { v: false, label: "OFF" },
                    { v: true, label: "ON" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool here: segRoot.value === modelData.v
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: height / 2
                    color: here ? ThemeBackend.mauve : "transparent"
                    Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: bottomChrome.s(10)
                        font.bold: true
                        color: parent.here ? ThemeBackend.crust : ThemeBackend.subtext0
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: segRoot.toggled(modelData.v)
                    }
                }
            }
        }
    }

    // iRiS-style pill switch (Look tab rows): whole row toggles, knob slides.
    component PillSwitch: Item {
        id: swRoot
        property bool value: false
        signal toggled(bool v)
        implicitWidth: bottomChrome.s(46)
        implicitHeight: bottomChrome.s(26)
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: swRoot.value ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.14)
            border.width: 1
            border.color: swRoot.value ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.16)
            Behavior on color { ColorAnimation { duration: 160 } }
            Rectangle {
                width: parent.height - bottomChrome.s(5)
                height: width
                radius: width / 2
                y: (parent.height - height) / 2
                x: swRoot.value ? parent.width - width - bottomChrome.s(3) : bottomChrome.s(3)
                color: swRoot.value ? ThemeBackend.crust : ThemeBackend.text
                Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 160 } }
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: swRoot.toggled(!swRoot.value)
        }
    }

    // Off-screen sampler for "Quietest spot" (wallpaper pixels → calmest area).
    Canvas {
        id: quietCanvas
        x: -1000; y: -1000
        width: 72; height: 40
        property string imageUrl: ""
        onImageLoaded: {
            quietFallbackTimer.stop();
            try {
                let W = 72, H = 40;
                let ctx = getContext("2d");
                ctx.drawImage(imageUrl, 0, 0, W, H);
                let img = ctx.getImageData(0, 0, W, H);
                let d = img.data;
                if (!d || d.length < W * H * 4) throw new Error("no pixels");
                let lum = new Array(W * H);
                let lumSum = 0;
                for (let i = 0; i < W * H; i++) {
                    lum[i] = 0.2126 * d[i * 4] + 0.7152 * d[i * 4 + 1] + 0.0722 * d[i * 4 + 2];
                    lumSum += lum[i];
                }
                if (lumSum <= 0) throw new Error("blank sample");
                // Integral image of edge energy, then slide a widget-sized window.
                let integ = new Array((W + 1) * (H + 1)).fill(0);
                for (let y = 0; y < H; y++) {
                    for (let x = 0; x < W; x++) {
                        let e = 0;
                        if (x + 1 < W) e += Math.abs(lum[y * W + x] - lum[y * W + x + 1]);
                        if (y + 1 < H) e += Math.abs(lum[y * W + x] - lum[(y + 1) * W + x]);
                        let ii = (y + 1) * (W + 1) + (x + 1);
                        integ[ii] = e + integ[y * (W + 1) + (x + 1)]
                            + integ[(y + 1) * (W + 1) + x] - integ[y * (W + 1) + x];
                    }
                }
                let tl = bottomChrome.dispTopLeft;
                let cw = Math.max(4, Math.min(W, Math.round(tl.w / Math.max(1, bottomChrome.redactorMode.safeWidth) * W)));
                let ch = Math.max(3, Math.min(H, Math.round(tl.h / Math.max(1, bottomChrome.redactorMode.safeHeight) * H)));
                let best = Infinity, bx = 0, by = 0;
                for (let yy = 0; yy + ch <= H; yy += 2) {
                    for (let xx = 0; xx + cw <= W; xx += 2) {
                        let ssum = integ[(yy + ch) * (W + 1) + (xx + cw)]
                            - integ[yy * (W + 1) + (xx + cw)]
                            - integ[(yy + ch) * (W + 1) + xx]
                            + integ[yy * (W + 1) + xx];
                        if (ssum < best) { best = ssum; bx = xx; by = yy; }
                    }
                }
                bottomChrome.quietPending = false;
                bottomChrome.moveWidgetCenterTo(
                    (bx + cw / 2) / W * bottomChrome.redactorMode.safeWidth,
                    (by + ch / 2) / H * bottomChrome.redactorMode.safeHeight);
            } catch (e) {
                bottomChrome.quietFallbackCenter();
            }
        }
    }

    Timer {
        id: quietFallbackTimer
        interval: 1200
        onTriggered: bottomChrome.quietFallbackCenter()
    }

    property Item glassBackdropItem: backdropItem
    z: 40
    scale: (redactorMode && redactorMode.stageScale > 0.1) ? (1.0 / redactorMode.stageScale) : 1.0
    transformOrigin: posMode === 1 ? Item.Bottom : (posMode === 0 ? Item.Top : Item.Center)
    opacity: (widgetProxy.isSelected && !dragging) ? 1.0 : 0.0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 150 } }

    implicitWidth: chromeCard.implicitWidth
    implicitHeight: chromeCard.implicitHeight
    width: implicitWidth
    height: implicitHeight

    property bool sheetOpen: false
    property int sheetTab: 0 // 0=Widget, 1=Look, 2=Arrange

    Connections {
        target: widgetProxy
        function onIsSelectedChanged() {
            if (!widgetProxy.isSelected) bottomChrome.sheetOpen = false;
        }
    }

    readonly property var typeInfo: WidgetRegistry.types ? WidgetRegistry.types[widgetProxy.wType] : null
    readonly property string widgetTitle: (typeInfo && typeInfo.name) ? typeInfo.name : widgetProxy.wType
    readonly property string widgetIcon: (typeInfo && typeInfo.icon) ? typeInfo.icon : "󰀻"
    readonly property bool isLocked: Boolean(widgetProxy.isLocked)

    readonly property var defaultSize: widgetProxy.getDefaultSize(preview.item)
    readonly property real currentScaleRatio: defaultSize.w > 0 ? (widgetProxy.model.wWidth / defaultSize.w) : 1.0
    readonly property string sizeLabel: currentScaleRatio < 0.9 ? "Small" : (currentScaleRatio > 1.18 ? "Large" : "Medium")

    function applySizePreset(scaleVal) {
        let d = widgetProxy.getDefaultSize(preview.item);
        let nw = Math.round(d.w * scaleVal);
        let nh = Math.round(d.h * scaleVal);
        // Clamp with the same constraints the desktop host applies on
        // load, otherwise preset/scale enlargements get clamped again
        // on the desktop and the size there differs from the redactor.
        if (redactorMode && redactorMode.geometry && preview.item) {
            let clamped = redactorMode.geometry.clampResize(preview.item, nw, nh, 0, 0, true);
            nw = clamped.w;
            nh = clamped.h;
        }
        redactorMode.activeWidgetsModel.setProperty(widgetProxy.wIndex, "wWidth", nw);
        redactorMode.activeWidgetsModel.setProperty(widgetProxy.wIndex, "wHeight", nh);
        widgetProxy.finalizeSync();
    }

    function setLock(v) {
        if (v === bottomChrome.isLocked) return;
        redactorMode.setWidgetProperty("wLocked", v);
        if (v) bottomChrome.sheetOpen = false;
    }

    function toggleLock() {
        bottomChrome.setLock(!bottomChrome.isLocked);
    }

    // ── Arrange tab: position pad + placement modes (iRiS-style) ──
    property string spotMode: "free" // "free" | "quiet"
    property bool quietPending: false

    readonly property var anchorNames: ["Top left", "Top center", "Top right",
        "Left", "Center", "Right", "Bottom left", "Bottom center", "Bottom right"]

    // Displayed (rotation-aware) top-left of the widget in safe-area coords.
    readonly property var dispTopLeft: {
        if (!widgetProxy.model) return ({ x: 0, y: 0 });
        let rot90 = Math.abs(Math.round(widgetProxy.wRotation || 0)) % 180 !== 0;
        let dw = rot90 ? widgetProxy.model.wHeight : widgetProxy.model.wWidth;
        let dh = rot90 ? widgetProxy.model.wWidth : widgetProxy.model.wHeight;
        return ({
            x: widgetProxy.model.wX + (widgetProxy.model.wWidth - dw) / 2,
            y: widgetProxy.model.wY + (widgetProxy.model.wHeight - dh) / 2,
            w: dw, h: dh
        });
    }

    readonly property int currentAnchor: {
        if (spotMode === "quiet" || !widgetProxy.model) return -1;
        let tl = dispTopLeft;
        let m = s(12);
        let xs = [m, Math.max(m, (redactorMode.safeWidth - tl.w) / 2),
            Math.max(m, redactorMode.safeWidth - tl.w - m)];
        let ys = [m, Math.max(m, (redactorMode.safeHeight - tl.h) / 2),
            Math.max(m, redactorMode.safeHeight - tl.h - m)];
        let thr = s(30);
        for (let r = 0; r < 3; r++) {
            for (let c = 0; c < 3; c++) {
                if (Math.abs(tl.x - xs[c]) <= thr && Math.abs(tl.y - ys[r]) <= thr)
                    return r * 3 + c;
            }
        }
        return -1;
    }

    readonly property string positionLabel: spotMode === "quiet" ? "Quietest spot"
        : (currentAnchor >= 0 ? anchorNames[currentAnchor] : "Free position")

    function moveWidgetCenterTo(cx, cy) {
        if (!widgetProxy.model) return;
        let nw = widgetProxy.model.wWidth;
        let nh = widgetProxy.model.wHeight;
        let nx = Math.max(0, Math.min(Math.max(0, redactorMode.safeWidth - nw), cx - nw / 2));
        let ny = Math.max(0, Math.min(Math.max(0, redactorMode.safeHeight - nh), cy - nh / 2));
        if (redactorMode.gridEnabled && preview.item) {
            let snapped = redactorMode.geometry.snapBoxToGrid(preview.item, nx, ny, nw, nh);
            nx = snapped.x;
            ny = snapped.y;
        }
        widgetProxy.model.wX = nx;
        widgetProxy.model.wY = ny;
        widgetProxy.finalizeSync();
    }

    // 3×3 pad: snap the widget to the matching screen position (iRiS-style).
    function snapToPosition(col, row) {
        if (!widgetProxy.model) return;
        let tl = dispTopLeft;
        let m = s(12);
        let dx = col === 0 ? m
            : col === 1 ? Math.max(m, (redactorMode.safeWidth - tl.w) / 2)
            : Math.max(m, redactorMode.safeWidth - tl.w - m);
        let dy = row === 0 ? m
            : row === 1 ? Math.max(m, (redactorMode.safeHeight - tl.h) / 2)
            : Math.max(m, redactorMode.safeHeight - tl.h - m);
        spotMode = "free";
        moveWidgetCenterTo(dx + tl.w / 2, dy + tl.h / 2);
    }

    // Quietest spot: sample the wallpaper (or its video still) on a coarse
    // grid, find the calmest rectangle the size of the widget, move there.
    // Falls back to screen center when sampling is unavailable.
    function applyQuietestSpot() {
        if (!widgetProxy.model) return;
        spotMode = "quiet";
        quietPending = true;
        let p = "";
        try {
            p = Wallpaper.getWallpaperPath(redactorMode.redactorWindow.safeMonitorName) || "";
        } catch (e) { p = ""; }
        if (!p) {
            try { p = Wallpaper.getWallpaperPath("") || ""; } catch (e) { p = ""; }
        }
        let img = p;
        if (/\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(p)) {
            let base = p.split("/").pop().replace(/\.[^.]+$/, "");
            img = Quickshell.env("HOME") + "/Pictures/Wallpapers/video-stills/" + base + ".png";
        }
        quietCanvas.imageUrl = img.startsWith("file://") ? img : ("file://" + img);
        quietFallbackTimer.restart();
        if (img) quietCanvas.loadImage(quietCanvas.imageUrl);
        else {
            quietPending = false;
            moveWidgetCenterTo(redactorMode.safeWidth / 2, redactorMode.safeHeight / 2);
        }
    }

    function quietFallbackCenter() {
        if (!quietPending) return;
        quietPending = false;
        moveWidgetCenterTo(redactorMode.safeWidth / 2, redactorMode.safeHeight / 2);
    }

    readonly property real limitY: (redactorMode.toolbar.opacity > 0.1 && !redactorMode.toolbarObscured) ? redactorMode.toolbar.y : redactorMode.safeHeight
    readonly property bool fitsAbove: (widgetProxy.y - widgetProxy.selectionGap - implicitHeight - s(10)) >= 0
    readonly property bool fitsBelow: (widgetProxy.y + widgetProxy.height + widgetProxy.selectionGap + implicitHeight + s(10)) <= limitY
    readonly property bool fitsRight: (widgetProxy.x + widgetProxy.width + widgetProxy.selectionGap + implicitWidth + s(10)) <= redactorMode.safeWidth
    readonly property bool fitsLeft: (widgetProxy.x - widgetProxy.selectionGap - implicitWidth - s(10)) >= 0

    readonly property int calculatedPosMode: {
        if (fitsAbove) return 1;
        if (fitsBelow) return 0;
        if (fitsRight) return 2;
        if (fitsLeft) return 3;
        return 4;
    }

    property int posMode: 1
    // While the settings sheet is open, freeze this chrome's position in
    // scene coordinates: the x/y bindings below (and posMode flips) track
    // the widget's size/position, so scaling or moving the widget carried
    // the whole sheet along and made it jump/shake. The sheet must stay
    // exactly where it is; only its own drag (or card-edge clamping) may
    // move it. Unfreezing on close lets the pill re-glue to the widget.
    property bool sheetPosFrozen: false
    property real frozenAbsX: 0
    property real frozenAbsY: 0
    // Card-edge clamp for the pill itself: the x/y bindings below clamp to
    // the window's safe rect, but the pill is drawn inside
    // stageClipContainer, masked to the scaled desktop card. A widget near
    // the card's left edge put the pill's left half past the card edge, so
    // it was cut off (the widget name showing as "nage"). Measured in scene
    // coordinates like the sheet's snapToScreen, applied as offsets on the
    // bindings; each tick only adds the measured overflow, so it converges
    // in a tick and follows the widget as it moves.
    property real clampDx: 0
    property real clampDy: 0
    function clampPillToCard() {
        if (!visible || sheetOpen || !redactorMode || !widgetProxy) return;
        let tl = mapToItem(null, 0, 0);
        let br = mapToItem(null, width, height);
        let sceneW = Math.abs(br.x - tl.x);
        let sceneH = Math.abs(br.y - tl.y);
        if (sceneW <= 0 || sceneH <= 0) return;
        let winTl = redactorMode.mapToItem(null, 0, 0);
        let sScale = (redactorMode.stageScale > 0.1) ? redactorMode.stageScale : 1.0;
        let originX = redactorMode.width / 2;
        let cardL = winTl.x + originX + sScale * (0 - originX);
        let cardR = winTl.x + originX + sScale * (redactorMode.width - originX);
        let cardT = winTl.y + s(10) * redactorMode.stageProgress;
        let cardB = cardT + sScale * redactorMode.height;
        let margin = 8;
        let wantX = Math.max(cardL + margin, Math.min(Math.max(cardL + margin, cardR - sceneW - margin), tl.x));
        let wantY = Math.max(cardT + margin, Math.min(Math.max(cardT + margin, cardB - sceneH - margin), tl.y));
        // wantX/wantY are the current corner clamped inside the card; shift
        // the offsets by the measured overflow (scene px -> local units).
        let nextDx = clampDx + (wantX - tl.x) * (width / sceneW);
        let nextDy = clampDy + (wantY - tl.y) * (height / sceneH);
        if (Math.abs(nextDx - clampDx) > 0.5) clampDx = nextDx;
        if (Math.abs(nextDy - clampDy) > 0.5) clampDy = nextDy;
    }
    Timer {
        interval: 16
        running: bottomChrome.visible && !bottomChrome.sheetOpen
        onTriggered: bottomChrome.clampPillToCard()
    }
    onSheetOpenChanged: {
        if (sheetOpen) {
            frozenAbsX = widgetProxy.x + x;
            frozenAbsY = widgetProxy.y + y;
            sheetPosFrozen = true;
        } else {
            sheetPosFrozen = false;
            posMode = calculatedPosMode;
        }
    }
    onCalculatedPosModeChanged: if (!dragging && !sheetOpen) posMode = calculatedPosMode
    Component.onCompleted: posMode = calculatedPosMode

    x: {
        let bx;
        if (sheetPosFrozen) bx = frozenAbsX - widgetProxy.x;
        else if (posMode === 2) bx = widgetProxy.width + widgetProxy.selectionGap + s(8);
        else if (posMode === 3) bx = -widgetProxy.selectionGap - implicitWidth - s(8);
        else {
            let idealX = (widgetProxy.width - implicitWidth) / 2;
            let screenX = widgetProxy.x + idealX;
            let clampedScreenX = Math.max(s(8), Math.min(redactorMode.safeWidth - implicitWidth - s(8), screenX));
            bx = clampedScreenX - widgetProxy.x;
        }
        return bx + clampDx;
    }

    y: {
        let by;
        if (sheetPosFrozen) by = frozenAbsY - widgetProxy.y;
        else if (posMode === 1) by = -widgetProxy.selectionGap - implicitHeight - s(10);
        else if (posMode === 0) by = widgetProxy.height + widgetProxy.selectionGap + s(10);
        else if (posMode === 2 || posMode === 3) {
            let idealY = (widgetProxy.height - implicitHeight) / 2;
            let screenY = widgetProxy.y + idealY;
            by = Math.max(s(8), Math.min(limitY - implicitHeight - s(8), screenY)) - widgetProxy.y;
        } else by = Math.min(limitY - implicitHeight - s(15), Math.max(s(15), widgetProxy.y + widgetProxy.height - implicitHeight - s(15))) - widgetProxy.y;
        return by + clampDy;
    }

    property var variantsList: WidgetRegistry.variantList(widgetProxy.wType)
    property bool hasVariants: variantsList.length > 1

    readonly property var currentRow: (redactorMode && redactorMode.activeWidgetsModel && widgetProxy
        && widgetProxy.wIndex >= 0 && widgetProxy.wIndex < redactorMode.activeWidgetsModel.count)
        ? redactorMode.activeWidgetsModel.get(widgetProxy.wIndex) : null

    readonly property real blurPercent: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wBlur : undefined;
        const v = Number(raw);
        return (raw === undefined || raw === null || raw === "" || isNaN(v)) ? 0 : Math.max(0, Math.min(100, v));
    }
    property real lastBlur: 70
    function setBlur(percent) {
        const v = Math.round(Math.max(0, Math.min(100, percent)));
        if (v > 0) bottomChrome.lastBlur = v;
        redactorMode.setWidgetProperty("wBlur", v);
    }
    // Per-widget Blur card (frosted plate, no liquid refraction). The
    // Frost slider sets the strength; this button toggles this widget
    // only, like the Liquid Glass switch below. Turning Blur on also
    // clears this widget's wLiquid so the result is a plain blur card.
    readonly property bool blurOn: bottomChrome.blurPercent > 0
    function toggleBlur() {
        if (bottomChrome.blurOn) {
            bottomChrome.lastBlur = bottomChrome.blurPercent;
            bottomChrome.setBlur(0);
        } else {
            bottomChrome.setBlur(bottomChrome.lastBlur);
            redactorMode.setWidgetProperty("wLiquid", 0);
            bottomChrome.liquidAllTick++;
        }
    }

    readonly property real glassPercent: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wGlass : undefined;
        const v = Number(raw);
        return (raw === undefined || raw === null || raw === "" || isNaN(v)) ? 0 : Math.max(0, Math.min(100, v));
    }
    property real lastGlass: 35
    function setGlass(percent) {
        const v = Math.round(Math.max(0, Math.min(100, percent)));
        if (v > 0) bottomChrome.lastGlass = v;
        redactorMode.setWidgetProperty("wGlass", v);
    }
    // Per-widget Liquid Glass (0/1 in the model row). Absent = follow the
    // global theme. The button writes the opposite of the effective state,
    // and setWidgetProperty changes this widget only (model + preview +
    // desktop sync), never its neighbours.
    readonly property var liquidRaw: bottomChrome.currentRow ? bottomChrome.currentRow.wLiquid : undefined
    readonly property bool hasLiquidOverride: bottomChrome.liquidRaw !== undefined && bottomChrome.liquidRaw !== null && bottomChrome.liquidRaw !== ""
        && bottomChrome.liquidRaw !== -1 && bottomChrome.liquidRaw !== "-1"
    readonly property bool liquidOn: bottomChrome.hasLiquidOverride
        ? (bottomChrome.liquidRaw === true || bottomChrome.liquidRaw === 1 || bottomChrome.liquidRaw === "1" || bottomChrome.liquidRaw === "true")
        : ThemeBackend.liquidGlass
    function toggleLiquid() {
        redactorMode.setWidgetProperty("wLiquid", bottomChrome.liquidOn ? 0 : 1);
    }
    // Liquid Glass for ALL widgets (the wLiquid switch itself, not just
    // the wGlass percent). applyGlassToAll previously only wrote wGlass,
    // so with the global theme liquid off, "apply to all" visibly did
    // nothing on widgets without their own wLiquid=1.
    property int liquidAllTick: 0
    function liquidEffective(row) {
        const raw = row ? row.wLiquid : undefined;
        if (raw !== undefined && raw !== null && raw !== "" && raw !== -1 && raw !== "-1")
            return raw === true || raw === 1 || raw === "1" || raw === "true";
        return ThemeBackend.liquidGlass;
    }
    function liquidAllIsOn() {
        const model = redactorMode.activeWidgetsModel;
        if (!model || model.count === 0) return false;
        for (let i = 0; i < model.count; i++) {
            if (!bottomChrome.liquidEffective(model.get(i))) return false;
        }
        return true;
    }
    readonly property bool liquidAllOn: {
        bottomChrome.liquidAllTick;
        return bottomChrome.liquidAllIsOn();
    }
    function setLiquidAll(on) {
        const model = redactorMode.activeWidgetsModel;
        if (!model || model.count === 0) return;
        const ids = [];
        for (let i = 0; i < model.count; i++) ids.push(String(model.get(i).wId));
        for (let j = 0; j < ids.length; j++)
            redactorMode.setWidgetProperty("wLiquid", on ? 1 : 0, ids[j]);
        bottomChrome.liquidAllTick++;
        redactorMode.commitHistory();
    }
    function toggleLiquidAll() {
        bottomChrome.setLiquidAll(!bottomChrome.liquidAllIsOn());
    }
    function applyGlassToAll(percent) {
        const model = redactorMode.activeWidgetsModel;
        if (!model) return;
        const v = Math.round(Math.max(0, Math.min(100, percent)));
        const mon = redactorMode.redactorWindow.safeMonitorName;
        for (let i = 0; i < model.count; i++) {
            const id = String(model.get(i).wId);
            model.setProperty(i, "wGlass", v);
            model.setProperty(i, "wLiquid", 1);
            WidgetSync.setProperty(mon, id, "wGlass", v);
            WidgetSync.setProperty(mon, id, "wLiquid", 1);
        }
        bottomChrome.liquidAllTick++;
        redactorMode.commitHistory();
    }

    // ── Look tab: Corners / Outline (iRiS rows) ──
    readonly property real cornerVal: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wRadius : undefined;
        const v = Number(raw);
        return (raw === undefined || raw === null || raw === "" || isNaN(v) || v < 0)
            ? ThemeBackend.borderRadius : Math.max(0, Math.min(64, v));
    }
    function setCorner(v) {
        redactorMode.setWidgetProperty("wRadius", Math.round(Math.max(0, Math.min(64, v))));
    }
    readonly property bool outlineOn: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wOutline : undefined;
        return (raw === undefined || raw === null || raw === "")
            ? true : (raw === true || raw === 1 || raw === "1" || raw === "true");
    }
    function setOutline(on) {
        redactorMode.setWidgetProperty("wOutline", on ? 1 : 0);
    }
    function setLiquid(on) {
        redactorMode.setWidgetProperty("wLiquid", on ? 1 : 0);
    }
    function setBlurOn(on) {
        if (on !== bottomChrome.blurOn) bottomChrome.toggleBlur();
    }
    readonly property string currentDesignLabel: {
        for (let i = 0; i < bottomChrome.variantsList.length; i++) {
            const vd = bottomChrome.variantsList[i];
            if (vd && vd.id === widgetProxy.wVariant) return vd.label || vd.id;
        }
        return "";
    }

    // ── Look tab: Background plate modes (iRiS cards) ──
    // ListModel.setProperty cannot unset a role (undefined/null are no-ops,
    // verified), so "cleared" is the -1 sentinel (iRiS: range min -1 = Theme).
    readonly property bool cornerAuto: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wRadius : undefined;
        return raw === undefined || raw === null || raw === "" || Number(raw) < 0;
    }
    function setCornerAuto() {
        redactorMode.setWidgetProperty("wRadius", -1);
    }
    readonly property bool hasBlurOverride: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wBlur : undefined;
        return raw !== undefined && raw !== null && raw !== "" && Number(raw) >= 0;
    }
    readonly property bool hasGlassOverride: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.wGlass : undefined;
        return raw !== undefined && raw !== null && raw !== "" && Number(raw) >= 0;
    }
    // Derived plate mode for the Background cards ("" = custom mix, none selected).
    readonly property string bgMode: {
        if (!bottomChrome.hasBlurOverride && !bottomChrome.hasGlassOverride
            && !bottomChrome.hasLiquidOverride) return "shared";
        if (bottomChrome.liquidOn) return "glass";
        if (bottomChrome.blurPercent > 0 && bottomChrome.glassPercent <= 0) return "solid";
        if (bottomChrome.glassPercent > 0 && bottomChrome.blurPercent <= 0) return "tinted";
        if (bottomChrome.blurPercent <= 0 && bottomChrome.glassPercent <= 0) return "none";
        return "";
    }
    readonly property string bgModeLabel: {
        switch (bottomChrome.bgMode) {
        case "shared": return "Shared";
        case "glass": return "Glass";
        case "solid": return "Solid";
        case "tinted": return "Tinted";
        case "none": return "None";
        default: return "Custom";
        }
    }
    function applyBgMode(mode) {
        if (mode === "shared") {
            redactorMode.setWidgetProperty("wBlur", -1);
            redactorMode.setWidgetProperty("wGlass", -1);
            redactorMode.setWidgetProperty("wLiquid", -1);
        } else if (mode === "none") {
            bottomChrome.setBlur(0);
            bottomChrome.setGlass(0);
            bottomChrome.setLiquid(false);
        } else if (mode === "glass") {
            bottomChrome.setLiquid(true);
        } else if (mode === "solid") {
            if (bottomChrome.blurPercent <= 0) bottomChrome.setBlur(bottomChrome.lastBlur);
            bottomChrome.setGlass(0);
            bottomChrome.setLiquid(false);
        } else if (mode === "tinted") {
            if (bottomChrome.glassPercent <= 0) bottomChrome.setGlass(bottomChrome.lastGlass);
            bottomChrome.setBlur(0);
            bottomChrome.setLiquid(false);
        }
    }
    // Wallpaper still for the Background "Aa" thumbnails (video → its still frame).
    readonly property string bgThumbSource: {
        let p = "";
        try { p = Wallpaper.getWallpaperPath(redactorMode.redactorWindow.safeMonitorName) || ""; } catch (e) { p = ""; }
        if (!p) { try { p = Wallpaper.getWallpaperPath("") || ""; } catch (e) { p = ""; } }
        if (!p) return "";
        if (/\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(p)) {
            let base = p.split("/").pop().replace(/\.[^.]+$/, "");
            p = Quickshell.env("HOME") + "/Pictures/Wallpapers/video-stills/" + base + ".png";
        }
        return p.startsWith("file://") ? p : ("file://" + p);
    }

    Component {
        id: defaultAdditionalButtonComponent
        IconButton {
            id: defBtn
            property var settingData: null
            size: s(28)
            cornerRadius: s(9)
            buttonIcon: (defBtn.settingData && defBtn.settingData.icon) ? defBtn.settingData.icon : ""
            iconFontSize: s((defBtn.settingData && defBtn.settingData.iconFontSize) ? Math.min(14, defBtn.settingData.iconFontSize) : 14)
            accentColor: Qt.rgba(1, 1, 1, 0.08)
            textColor: redactorMode.resolveThemeColor((defBtn.settingData && defBtn.settingData.textColor) ? defBtn.settingData.textColor : "mauve")
            onClicked: {
                if (defBtn.settingData && defBtn.settingData.action) {
                    redactorMode.handleAdditionalAction(defBtn.settingData.action, widgetProxy.wIndex, widgetProxy.wId, widgetProxy);
                }
            }
        }
    }

    // ── Floating Capsule Pill (like iRiS Screenshots 1, 2, 3) ──
    Rectangle {
        id: chromeCard
        implicitWidth: pillRow.implicitWidth + s(20)
        implicitHeight: s(48)
        radius: height / 2
        color: chromeGlass.active ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        // Hide the pill while the settings sheet is open: the sheet often
        // clamps against the card edge right where the pill sits, and the
        // pill then peeks out from behind/through the sheet's glass. The
        // sheet has its own × close button in its header.
        opacity: bottomChrome.sheetOpen ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 150 } }

        GlassFill {
            id: chromeGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.crust
            tintAmount: 0.78
        }

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: s(10)

            // Locked icon prefix (Screenshot 3)
            Text {
                visible: bottomChrome.isLocked
                leftPadding: s(6)
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(14)
                color: ThemeBackend.subtext0
                text: "󰌾"
            }

            // Widget title
            Text {
                leftPadding: bottomChrome.isLocked ? s(2) : s(8)
                rightPadding: s(4)
                text: bottomChrome.widgetTitle
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(12)
                font.bold: true
                color: ThemeBackend.text
            }

            // Locked blue unlock circle (Screenshot 3)
            Rectangle {
                visible: bottomChrome.isLocked
                width: s(36)
                height: s(36)
                radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Unlock widget"
                ToolTip.visible: lockUnlockMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Unlock widget"
                color: lockUnlockMa.containsMouse ? Qt.lighter(ThemeBackend.blue, 1.1) : ThemeBackend.blue
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(17)
                    color: ThemeBackend.crust
                    text: "󰌾"
                }
                MouseArea {
                    id: lockUnlockMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.toggleLock()
                }
            }

            // Unlocked controls (Screenshots 1 & 2)
            Rectangle {
                visible: !bottomChrome.isLocked
                implicitWidth: sizeGroupRow.implicitWidth + s(10)
                implicitHeight: s(36)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    id: sizeGroupRow
                    anchors.centerIn: parent
                    spacing: s(4)

                    Repeater {
                        model: [
                            { key: "Small", scale: 0.8, icon: "󰝣" },
                            { key: "Medium", scale: 1.0, icon: "󰜦" },
                            { key: "Large", scale: 1.35, icon: "󰕰" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: bottomChrome.sizeLabel === modelData.key
                            implicitWidth: s(38)
                            implicitHeight: s(30)
                            radius: height / 2
                            color: active ? ThemeBackend.text : (szPillMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent")
                            Text {
                                anchors.centerIn: parent
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(16)
                                color: active ? ThemeBackend.crust : ThemeBackend.text
                                text: modelData.icon
                            }
                            MouseArea {
                                id: szPillMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.applySizePreset(modelData.scale)
                            }
                        }
                    }
                }
            }

            // Bring to front: raises this widget above overlapping widgets.
            // (Icon was U+F0528 md-tooltip_text, which rendered as a chat bubble.)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(36); height: s(36); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Bring to front"
                ToolTip.visible: layerMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Bring to front"
                color: layerMa.pressed ? Qt.rgba(1, 1, 1, 0.22) : layerMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(17); color: ThemeBackend.text; text: "󰀾"
                }
                MouseArea {
                    id: layerMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: widgetProxy.bringToFront()
                }
            }

            // Copy / Clone: duplicate this widget with all its settings,
            // offset so the copy doesn't hide underneath the original.
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(36); height: s(36); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Copy widget"
                ToolTip.visible: cloneMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Copy / Clone widget"
                color: cloneMa.pressed ? Qt.rgba(1, 1, 1, 0.22) : cloneMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(17); color: ThemeBackend.text; text: "󰆏"
                }
                MouseArea {
                    id: cloneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: redactorMode.cloneWidget(widgetProxy.wId)
                }
            }

            // Lock button: fixes this widget in place (no drag/resize on the desktop).
            // Shown only while unlocked, so it draws the open lock, not the closed one.
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(36); height: s(36); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Lock widget"
                ToolTip.visible: lockMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Lock widget"
                color: lockMa.pressed ? Qt.rgba(1, 1, 1, 0.22) : lockMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(17); color: ThemeBackend.subtext0; text: "󰍀"
                }
                MouseArea {
                    id: lockMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.toggleLock()
                }
            }

            // Remove (minus circle)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(36); height: s(36); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Remove widget"
                ToolTip.visible: rmMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Remove widget"
                color: rmMa.containsMouse ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.28) : Qt.rgba(1, 1, 1, 0.07)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(18)
                    color: rmMa.containsMouse ? ThemeBackend.red : ThemeBackend.text
                    text: "󰍴"
                }
                MouseArea {
                    id: rmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: redactorMode.removeWidget(widgetProxy.wId)
                }
            }

            // Settings sheet toggle (white circle like Screenshot 1 & 2)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(36); height: s(36); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Widget settings"
                ToolTip.visible: tuneMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Widget settings"
                color: bottomChrome.sheetOpen ? ThemeBackend.blue : (tuneMa.containsMouse ? Qt.lighter(ThemeBackend.text, 1.05) : ThemeBackend.text)
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(17); color: ThemeBackend.crust; text: "󰒓"
                }
                MouseArea {
                    id: tuneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.sheetOpen = !bottomChrome.sheetOpen
                }
            }
        }
    }

    // ── iRiS-Style 3-Tab Settings Sheet (Screenshot 4) ──
    Rectangle {
        id: settingsSheet
        visible: bottomChrome.sheetOpen && !bottomChrome.isLocked
        width: s(336)
        height: sheetCol.implicitHeight + s(28)
        radius: s(20)
        color: sheetGlass.active ? "transparent" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
        z: 60
        // Last placement side chosen by snapToScreen (hysteresis): the
        // sheet keeps its current side while it still fits, instead of
        // flip-flopping right<->left/below when a resizing widget's edge
        // oscillates around the fit threshold.
        property string placeMode: ""
        // True once the sheet has been placed for this open. After that
        // the sheet is DETACHED from the widget: resizing/moving the
        // widget no longer moves the sheet (that glued following is what
        // shook while scaling), the user can drag the sheet freely, and
        // snapToScreen only clamps it back inside the card.
        property bool placed: false

        // Keep the sheet fully on screen, glued to the widget: prefer its
        // right side, then its left; when the widget spans the full card
        // width (so neither side fits), place the sheet below or above
        // the widget instead of overlapping it; else clamp centered.
        // Placement is
        // done empirically in scene (window) coordinates via mapToItem(),
        // then converted back to sheet-local units by the measured
        // scene/local ratio. This avoids hand-inverting the stacked
        // transforms above the sheet (desktopStage scale about its
        // top-center origin + bottomChrome inverse scale about its own
        // origin), whose algebra kept landing the sheet shifted — the
        // measured mapping converges in one correction regardless.
        function snapToScreen() {
            if (!visible || !widgetProxy || !redactorMode) return;
            // While a sheet slider is being dragged the sheet must not
            // move at all: Scale changes resize the widget, and re-gluing
            // to its moving edge slid the slider under the cursor and
            // shook (feedback loop). Snapping resumes on release.
            if (bottomChrome.sliderDragging) return;
            // Scene rects measured through the real transform chain.
            let wTl = widgetProxy.mapToItem(null, 0, 0);
            let wTr = widgetProxy.mapToItem(null, widgetProxy.width, 0);
            let wBl = widgetProxy.mapToItem(null, 0, widgetProxy.height);
            let wBr = widgetProxy.mapToItem(null, widgetProxy.width, widgetProxy.height);
            let wLeft = Math.min(wTl.x, wTr.x, wBl.x, wBr.x);
            let wRight = Math.max(wTl.x, wTr.x, wBl.x, wBr.x);
            let wTop = Math.min(wTl.y, wTr.y, wBl.y, wBr.y);
            let wBottom = Math.max(wTl.y, wTr.y, wBl.y, wBr.y);
            let winTl = redactorMode.mapToItem(null, 0, 0);
            let sTl = settingsSheet.mapToItem(null, 0, 0);
            let sTr = settingsSheet.mapToItem(null, settingsSheet.width, 0);
            let sBl = settingsSheet.mapToItem(null, 0, settingsSheet.height);
            let sW = Math.abs(sTr.x - sTl.x);
            let sH = Math.abs(sBl.y - sTl.y);
            if (sW <= 0 || sH <= 0) return;

            // The sheet lives inside stageClipContainer, whose layer is
            // masked to the scaled desktop card — anything past the card
            // edge is clipped away (the card right edge sits ~10% inside
            // the screen, hence a correctly-placed sheet still looked cut
            // off at a hard vertical edge). So clamp to the CARD's scene
            // rect, not the window's: desktopStage is scaled by
            // stageScale about its top-center origin and offset by
            // s(10)*stageProgress, with size = redactorMode size.
            let sScale = (redactorMode.stageScale > 0.1) ? redactorMode.stageScale : 1.0;
            let originX = redactorMode.width / 2;
            let cardL = winTl.x + originX + sScale * (0 - originX);
            let cardR = winTl.x + originX + sScale * (redactorMode.width - originX);
            let cardT = winTl.y + s(10) * redactorMode.stageProgress;
            let cardB = cardT + sScale * redactorMode.height;

            let gap = s(14);
            let margin = s(12);
            let maxY = Math.max(cardT + margin, cardB - sH - margin);
            let topClampedY = Math.max(cardT + margin, Math.min(maxY, wTop));
            let centerX = Math.max(cardL + margin, Math.min(cardR - sW - margin, (wLeft + wRight - sW) / 2));
            let rightX = wRight + gap;
            let leftX = wLeft - gap - sW;
            let belowY = wBottom + gap;
            let aboveY = wTop - gap - sH;

            let desiredX;
            let desiredY;
            if (!settingsSheet.placed) {
                // First placement for this open: glue next to the widget
                // (right -> left -> below -> above -> center). Hysteresis
                // on placeMode keeps the chosen side stable if this runs
                // again before `placed` settles.
                let fitsRight = rightX + sW <= cardR - margin;
                let fitsLeft = leftX >= cardL + margin;
                let fitsBelow = belowY + sH <= cardB - margin;
                let fitsAbove = aboveY >= cardT + margin;
                let chosen = "";
                if (settingsSheet.placeMode === "right" && fitsRight) chosen = "right";
                else if (settingsSheet.placeMode === "left" && fitsLeft) chosen = "left";
                else if (settingsSheet.placeMode === "below" && fitsBelow) chosen = "below";
                else if (settingsSheet.placeMode === "above" && fitsAbove) chosen = "above";
                else if (fitsRight) chosen = "right";
                else if (fitsLeft) chosen = "left";
                else if (fitsBelow) chosen = "below";
                else if (fitsAbove) chosen = "above";
                else chosen = "center";
                settingsSheet.placeMode = chosen;

                if (chosen === "right" || chosen === "left") {
                    desiredX = chosen === "right" ? rightX : leftX;
                    desiredY = topClampedY;
                } else if (chosen === "below") {
                    // Full-width widget with room underneath: sit below it,
                    // centered, instead of covering it.
                    desiredX = centerX;
                    desiredY = belowY;
                } else if (chosen === "above") {
                    // No room below either (e.g. full-width widget docked at
                    // the card bottom): sit above it instead.
                    desiredX = centerX;
                    desiredY = aboveY;
                } else {
                    desiredX = centerX;
                    desiredY = topClampedY;
                }
                settingsSheet.placed = true;
            } else {
                // Detached: the sheet stays exactly where the user left
                // it (draggable) — resizing/moving the widget never moves
                // it. Only clamp back inside the card if it (or a taller
                // tab) would spill past an edge.
                desiredX = Math.max(cardL + margin, Math.min(cardR - sW - margin, sTl.x));
                desiredY = Math.max(cardT + margin, Math.min(cardB - sH - margin, sTl.y));
            }

            // Scene px -> sheet-local units (measured ratio), then nudge.
            settingsSheet.x += (desiredX - sTl.x) * (settingsSheet.width / sW);
            settingsSheet.y += (desiredY - sTl.y) * (settingsSheet.height / sH);
        }

        onVisibleChanged: if (visible) { placeMode = ""; placed = false; snapToScreen(); }

        Timer {
            interval: 16
            repeat: true
            running: settingsSheet.visible
            onTriggered: settingsSheet.snapToScreen()
        }

        GlassFill {
            id: sheetGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.crust
            tintAmount: 0.80
        }

        // Dragging the sheet by any non-control area (header, gaps)
        // moves it freely; snapToScreen afterwards only clamps it inside
        // the card. Controls above this MouseArea keep their own presses.
        MouseArea {
            anchors.fill: parent
            drag.target: settingsSheet
            drag.axis: Drag.XAndYAxis
            cursorShape: Qt.OpenHandCursor
        }

        ColumnLayout {
            id: sheetCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: s(14)
            spacing: s(12)

            // Header: Icon badge + subtitle + title + close
            RowLayout {
                Layout.fillWidth: true
                spacing: s(10)

                Rectangle {
                    width: s(36); height: s(36); radius: s(10)
                    color: ThemeBackend.peach
                    Text {
                        anchors.centerIn: parent
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: s(18)
                        color: ThemeBackend.crust
                        text: bottomChrome.widgetIcon
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(1)
                    Text {
                        text: bottomChrome.sizeLabel + " · Serpantinum"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(10)
                        color: ThemeBackend.subtext0
                    }
                    Text {
                        text: bottomChrome.widgetTitle
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(15)
                        font.bold: true
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    width: s(28); height: s(28); radius: width / 2
                    color: sheetCloseMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)
                    Text {
                        anchors.centerIn: parent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(12)
                        color: ThemeBackend.text
                        text: "✕"
                    }
                    MouseArea {
                        id: sheetCloseMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: bottomChrome.sheetOpen = false
                    }
                }
            }

            // Segmented Tabs: Widget | Look | Arrange
            Rectangle {
                Layout.fillWidth: true
                height: s(32)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: s(3)
                    spacing: s(2)

                    Repeater {
                        model: ["Widget", "Look", "Arrange"]
                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            readonly property bool active: bottomChrome.sheetTab === index
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: height / 2
                            color: active ? ThemeBackend.text : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(11)
                                font.bold: true
                                color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.sheetTab = index
                            }
                        }
                    }
                }
            }

            // ── TAB 0: Widget ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(10)
                visible: bottomChrome.sheetTab === 0

                Text {
                    text: "Size"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(11)
                    color: ThemeBackend.subtext0
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(6)
                    Repeater {
                        model: [
                            { key: "Small", scale: 0.8, icon: "󰝣" },
                            { key: "Medium", scale: 1.0, icon: "󰜦" },
                            { key: "Large", scale: 1.35, icon: "󰕰" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: bottomChrome.sizeLabel === modelData.key
                            Layout.fillWidth: true
                            height: s(58)
                            radius: s(12)
                            color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.06)

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: s(4)
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: s(18)
                                    color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    text: modelData.icon
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                    font.bold: true
                                    color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    text: modelData.key
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.applySizePreset(modelData.scale)
                            }
                        }
                    }
                }

                // 01 Scale
                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(8)
                    Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Scale"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    PillSlider {
                        Layout.preferredWidth: s(120)
                        minVal: 0.5; maxVal: 1.8
                        value: Math.max(0.5, Math.min(1.8, bottomChrome.currentScaleRatio))
                        accentColor: ThemeBackend.text
                        bgColor: Qt.rgba(1, 1, 1, 0.14)
                        onMoved: val => bottomChrome.applySizePreset(val)
                    }
                    Text {
                        text: Math.round(bottomChrome.currentScaleRatio * 100) + "%"
                        font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.text
                    }
                }

                // 02 Face / Variant
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(6)
                    visible: bottomChrome.hasVariants
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: s(6)
                        Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        Text { text: "Face"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: s(4)
                        Repeater {
                            model: bottomChrome.variantsList
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: widgetProxy.wVariant === modelData.id
                                implicitWidth: vTxt.implicitWidth + s(14)
                                height: s(24)
                                radius: height / 2
                                color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.08)
                                Text {
                                    id: vTxt; anchors.centerIn: parent
                                    text: modelData.label || modelData.id
                                    font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true
                                    color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetProxy.applyVariant(modelData.id)
                                }
                            }
                        }
                    }
                }

                // Additional widget-specific actions (e.g. Pick Image, Edit Text)
                Flow {
                    Layout.fillWidth: true
                    spacing: s(6)
                    visible: topAddRep.count > 0 || botAddRep.count > 0
                    Repeater {
                        id: topAddRep
                        model: WidgetRegistry.additionalSettings(widgetProxy.wType, "top", widgetProxy.wVariant)
                        delegate: RedactorSettingLoader {
                            ownerProxy: widgetProxy; faceLoader: preview; ownerRedactor: redactorMode; defaultComponent: defaultAdditionalButtonComponent
                        }
                    }
                    Repeater {
                        id: botAddRep
                        model: WidgetRegistry.additionalSettings(widgetProxy.wType, "bottom", widgetProxy.wVariant)
                        delegate: RedactorSettingLoader {
                            ownerProxy: widgetProxy; faceLoader: preview; ownerRedactor: redactorMode; defaultComponent: defaultAdditionalButtonComponent
                        }
                    }
                }
            }

            // ── TAB 1: Look (iRiS-style: Design cards + numbered rows) ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(12)
                visible: bottomChrome.sheetTab === 1

                // Design — face variants as iRiS cards (hidden for single-face widgets)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(8)
                    visible: bottomChrome.hasVariants

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Design"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.text }
                        Item { Layout.fillWidth: true }
                        Text { text: bottomChrome.currentDesignLabel; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        // iRiS: up to 4 design cards per row, filling the row.
                        columns: Math.max(1, Math.min(4, bottomChrome.variantsList.length))
                        columnSpacing: s(8)
                        rowSpacing: s(8)

                        Repeater {
                            model: bottomChrome.variantsList
                            delegate: Rectangle {
                                id: designCard
                                required property var modelData
                                readonly property bool active: widgetProxy.wVariant === modelData.id
                                Layout.fillWidth: true
                                implicitHeight: designCol.implicitHeight + bottomChrome.s(16)
                                radius: bottomChrome.s(12)
                                color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.10)
                                scale: active ? 1.0 : 0.96
                                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                ColumnLayout {
                                    id: designCol
                                    anchors.fill: parent
                                    anchors.margins: bottomChrome.s(8)
                                    spacing: bottomChrome.s(6)

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: bottomChrome.s(56)
                                        radius: bottomChrome.s(9)
                                        clip: true
                                        // Faces are drawn for a dark plate, so the preview
                                        // stays dark even on the selected (white) card.
                                        color: Qt.rgba(0.07, 0.07, 0.10, 0.92)

                                        // Fallback glyph (shown until/if the real face loads)
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.icon ? String(modelData.icon) : String(modelData.label || modelData.id).charAt(0).toUpperCase()
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: bottomChrome.s(18)
                                            font.bold: true
                                            color: ThemeBackend.text
                                        }

                                        // Real miniature of this design's face (iRiS-style).
                                        Item {
                                            id: miniStage
                                            anchors.fill: parent
                                            clip: true
                                            readonly property var dSize: WidgetRegistry.defaultSize(widgetProxy.wType, designCard.modelData.id)
                                            // Fill-crop (like iRiS glyph tiles): face fills the tile, edges clip.
                                            readonly property real fitScale: Math.max(
                                                width / Math.max(1, dSize.w),
                                                height / Math.max(1, dSize.h))
                                            Loader {
                                                asynchronous: true
                                                visible: status === Loader.Ready && item !== null
                                                width: miniStage.dSize.w
                                                height: miniStage.dSize.h
                                                x: (miniStage.width - width * miniStage.fitScale) / 2
                                                y: (miniStage.height - height * miniStage.fitScale) / 2
                                                transform: Scale {
                                                    origin.x: 0; origin.y: 0
                                                    xScale: miniStage.fitScale
                                                    yScale: miniStage.fitScale
                                                }
                                                source: bottomChrome.sheetTab === 1
                                                    ? WidgetRegistry.faceFile(widgetProxy.wType, designCard.modelData.id) : ""
                                                onLoaded: {
                                                    if (item) {
                                                        try {
                                                            if (item.previewMode !== undefined) item.previewMode = true;
                                                        } catch (e) {}
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData.label || modelData.id
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: bottomChrome.s(11)
                                        font.bold: true
                                        color: designCard.active ? ThemeBackend.crust : ThemeBackend.text
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    visible: designCard.active
                                    z: 3
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: bottomChrome.s(6)
                                    width: bottomChrome.s(18); height: bottomChrome.s(18); radius: bottomChrome.s(9)
                                    color: ThemeBackend.mauve
                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: bottomChrome.s(11)
                                        font.bold: true
                                        color: ThemeBackend.crust
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: widgetProxy.applyVariant(modelData.id)
                                }
                            }
                        }
                    }
                }

                // Background — plate mode cards (iRiS): wallpaper "Aa" thumbnails.
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: s(8)

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "Background"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.text }
                        Item { Layout.fillWidth: true }
                        Text { text: bottomChrome.bgModeLabel; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 5
                        columnSpacing: s(7)
                        rowSpacing: s(7)

                        Repeater {
                            model: [
                                { mode: "none", label: "None" },
                                { mode: "shared", label: "Shared" },
                                { mode: "glass", label: "Glass" },
                                { mode: "solid", label: "Solid" },
                                { mode: "tinted", label: "Tinted" }
                            ]
                            delegate: Rectangle {
                                id: bgCard
                                required property var modelData
                                readonly property bool active: bottomChrome.bgMode === modelData.mode
                                Layout.fillWidth: true
                                implicitHeight: bgCol.implicitHeight + bottomChrome.s(14)
                                radius: bottomChrome.s(11)
                                color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.06)
                                border.width: 1
                                border.color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.10)
                                scale: active ? 1.0 : 0.96
                                Behavior on color { ColorAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                                ColumnLayout {
                                    id: bgCol
                                    anchors.fill: parent
                                    anchors.margins: bottomChrome.s(7)
                                    spacing: bottomChrome.s(5)

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: bottomChrome.s(46)
                                        radius: bottomChrome.s(7)
                                        clip: true
                                        color: Qt.rgba(0.10, 0.10, 0.14, 1)

                                        Image {
                                            anchors.fill: parent
                                            source: bottomChrome.bgThumbSource
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: false
                                            visible: status === Image.Ready
                                            layer.enabled: bgCard.modelData.mode === "glass" || bgCard.modelData.mode === "solid"
                                            layer.effect: MultiEffect {
                                                blurEnabled: true
                                                blurMax: 32
                                                blur: bgCard.modelData.mode === "solid" ? 0.92 : 0.55
                                            }
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: bgCard.modelData.mode === "none"
                                            color: Qt.rgba(0, 0, 0, 0.55)
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: bgCard.modelData.mode === "solid"
                                            color: Qt.rgba(0.05, 0.05, 0.08, 0.38)
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: bgCard.modelData.mode === "tinted"
                                            color: Qt.alpha(ThemeBackend.mauve, 0.42)
                                        }
                                        Rectangle {
                                            anchors.fill: parent
                                            visible: bgCard.modelData.mode === "glass"
                                            color: Qt.rgba(1, 1, 1, 0.10)
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            text: "Aa"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: bottomChrome.s(13)
                                            font.bold: true
                                            color: bgCard.modelData.mode === "none" ? ThemeBackend.subtext0 : "#ffffff"
                                        }
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        horizontalAlignment: Text.AlignHCenter
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: bottomChrome.s(10)
                                        font.bold: true
                                        color: bgCard.active ? ThemeBackend.crust : ThemeBackend.text
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bottomChrome.applyBgMode(bgCard.modelData.mode)
                                }
                            }
                        }
                    }
                }

                // iRiS range rows: number + name left, pill slider + value right on one line.
                // 01 Corners — pill slider; value reads Auto (theme) until dragged, double-click resets to Auto
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8); Layout.preferredHeight: s(30)
                    Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Corners"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    Item {
                        Layout.preferredWidth: s(138); Layout.preferredHeight: s(30)
                        PillSlider {
                            id: cornerPill
                            anchors.fill: parent
                            // iRiS range: min -1 = Auto/Theme at far left, then 0..48 px.
                            minVal: -1; maxVal: 48
                            value: bottomChrome.cornerAuto ? -1 : bottomChrome.cornerVal
                            accentColor: ThemeBackend.text; bgColor: Qt.rgba(1, 1, 1, 0.10)
                            onMoved: val => { if (val < 0) bottomChrome.setCornerAuto(); else bottomChrome.setCorner(val); }
                            onDoubleClicked: bottomChrome.setCornerAuto()
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: s(11); anchors.verticalCenter: parent.verticalCenter
                            text: bottomChrome.cornerAuto ? "Auto" : Math.round(bottomChrome.cornerVal) + "px"
                            font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true
                            color: cornerPill.norm > 0.8 ? ThemeBackend.crust : ThemeBackend.text
                        }
                    }
                }

                // 02 Opacity — pill slider with droplet glyph (iRiS Surface opacity pill)
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8); Layout.preferredHeight: s(30)
                    Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Opacity"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    Item {
                        Layout.preferredWidth: s(138); Layout.preferredHeight: s(30)
                        PillSlider {
                            id: opacityPill
                            anchors.fill: parent
                            minVal: 0.1; maxVal: 1.0; value: widgetProxy.wOpacity
                            accentColor: ThemeBackend.blue; bgColor: Qt.rgba(1, 1, 1, 0.10)
                            onMoved: val => redactorMode.setWidgetProperty("wOpacity", val)
                        }
                        Text {
                            anchors.left: parent.left; anchors.leftMargin: s(10); anchors.verticalCenter: parent.verticalCenter
                            text: "󰖌"
                            font.family: ThemeBackend.iconFont; font.pixelSize: s(11)
                            color: opacityPill.norm > 0.16 ? ThemeBackend.crust : ThemeBackend.blue
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: s(11); anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(widgetProxy.wOpacity * 100) + "%"
                            font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true
                            color: opacityPill.norm > 0.8 ? ThemeBackend.crust : ThemeBackend.text
                        }
                    }
                }

                // 03 Outline — OFF/ON segmented (iRiS)
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8); Layout.preferredHeight: s(30)
                    Text { text: "03"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Outline"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    SegToggle {
                        value: bottomChrome.outlineOn
                        Accessible.role: Accessible.Button
                        Accessible.name: "Outline (this widget only)"
                        onToggled: v => bottomChrome.setOutline(v)
                    }
                }

                // 04 Frost — pill slider
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8); Layout.preferredHeight: s(30)
                    Text { text: "04"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Frost"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    Item {
                        Layout.preferredWidth: s(138); Layout.preferredHeight: s(30)
                        PillSlider {
                            id: frostPill
                            anchors.fill: parent
                            minVal: 0; maxVal: 100; value: bottomChrome.blurPercent
                            accentColor: ThemeBackend.mauve; bgColor: Qt.rgba(1, 1, 1, 0.10)
                            onMoved: val => bottomChrome.setBlur(val)
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: s(11); anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(bottomChrome.blurPercent) + "%"
                            font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true
                            color: frostPill.norm > 0.8 ? ThemeBackend.crust : ThemeBackend.text
                        }
                    }
                }

                // 05 Glass — pill slider
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8); Layout.preferredHeight: s(30)
                    Text { text: "05"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Glass"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    Item {
                        Layout.preferredWidth: s(138); Layout.preferredHeight: s(30)
                        PillSlider {
                            id: glassPill
                            anchors.fill: parent
                            minVal: 0; maxVal: 100; value: bottomChrome.glassPercent
                            accentColor: ThemeBackend.green; bgColor: Qt.rgba(1, 1, 1, 0.10)
                            onMoved: val => bottomChrome.setGlass(val)
                        }
                        Text {
                            anchors.right: parent.right; anchors.rightMargin: s(11); anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(bottomChrome.glassPercent) + "%"
                            font.family: ThemeBackend.fontFamily; font.pixelSize: s(10); font.bold: true
                            color: glassPill.norm > 0.8 ? ThemeBackend.crust : ThemeBackend.text
                        }
                    }
                }

                // 06 Liquid Glass: this widget only, neighbours untouched
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: s(34)
                    radius: s(9)
                    color: liqMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                    Behavior on color { ColorAnimation { duration: 130 } }
                    MouseArea {
                        id: liqMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bottomChrome.setLiquid(!bottomChrome.liquidOn)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: s(4); anchors.rightMargin: s(4); spacing: s(8)
                        Text { text: "06"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        Text { text: "Liquid Glass"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                        PillSwitch {
                            value: bottomChrome.liquidOn
                            Accessible.role: Accessible.Button
                            Accessible.name: "Liquid Glass (this widget only)"
                            onToggled: v => bottomChrome.setLiquid(v)
                        }
                    }
                }

                // 07 Blur: frosted card for this widget only (no liquid)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: s(34)
                    radius: s(9)
                    color: blurMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                    Behavior on color { ColorAnimation { duration: 130 } }
                    MouseArea {
                        id: blurMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: bottomChrome.setBlurOn(!bottomChrome.blurOn)
                    }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: s(4); anchors.rightMargin: s(4); spacing: s(8)
                        Text { text: "07"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        Text { text: "Blur"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                        PillSwitch {
                            value: bottomChrome.blurOn
                            Accessible.role: Accessible.Button
                            Accessible.name: "Blur (this widget only)"
                            onToggled: v => bottomChrome.setBlurOn(v)
                        }
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: s(30)
                    cornerRadius: s(10)
                    buttonIcon: "󰌨"
                    buttonText: "Apply Glass to All"
                    textFontSize: s(11)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    textColor: ThemeBackend.text
                    onClicked: bottomChrome.applyGlassToAll(bottomChrome.glassPercent)
                }

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: s(30)
                    cornerRadius: s(10)
                    buttonIcon: "󰖌"
                    buttonText: bottomChrome.liquidAllOn ? "Liquid Glass: All Items — On" : "Liquid Glass: All Items — Off"
                    textFontSize: s(11)
                    accentColor: bottomChrome.liquidAllOn ? Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.22) : Qt.rgba(1, 1, 1, 0.08)
                    textColor: bottomChrome.liquidAllOn ? ThemeBackend.blue : ThemeBackend.text
                    Accessible.role: Accessible.Button
                    Accessible.name: "Liquid Glass for all widgets"
                    onClicked: bottomChrome.toggleLiquidAll()
                }
            }

            // ── TAB 2: Arrange (iRiS-style: Position pad + numbered rows) ──
            ColumnLayout {
                Layout.fillWidth: true
                spacing: s(12)
                visible: bottomChrome.sheetTab === 2

                // Position header: section label left, where the widget sits right
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Position"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.text }
                    Item { Layout.fillWidth: true }
                    Text { text: bottomChrome.positionLabel; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(12)

                    // 3×3 snap pad
                    GridLayout {
                        columns: 3
                        columnSpacing: s(6)
                        rowSpacing: s(6)
                        Layout.preferredWidth: s(114)

                        Repeater {
                            model: [
                                { c: 0, r: 0, g: "↖" }, { c: 1, r: 0, g: "↑" }, { c: 2, r: 0, g: "↗" },
                                { c: 0, r: 1, g: "←" }, { c: 1, r: 1, g: "◎" }, { c: 2, r: 1, g: "→" },
                                { c: 0, r: 2, g: "↙" }, { c: 1, r: 2, g: "↓" }, { c: 2, r: 2, g: "↘" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool here: bottomChrome.currentAnchor === modelData.r * 3 + modelData.c
                                Layout.preferredWidth: bottomChrome.s(34)
                                Layout.preferredHeight: bottomChrome.s(34)
                                radius: bottomChrome.s(9)
                                color: here ? ThemeBackend.text
                                    : (padMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07))
                                Behavior on color { ColorAnimation { duration: 130 } }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.g
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: bottomChrome.s(14)
                                    font.bold: true
                                    color: parent.here ? ThemeBackend.crust : ThemeBackend.text
                                }
                                MouseArea {
                                    id: padMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bottomChrome.snapToPosition(modelData.c, modelData.r)
                                }
                            }
                        }
                    }

                    // Placement mode pills
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: s(8)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: bottomChrome.s(32)
                            radius: height / 2
                            color: bottomChrome.spotMode === "free" ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.07)
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Row {
                                anchors.centerIn: parent
                                spacing: bottomChrome.s(7)
                                Text {
                                    text: "↔"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: bottomChrome.s(12)
                                    font.bold: true
                                    color: bottomChrome.spotMode === "free" ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                                Text {
                                    text: "Free position"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: bottomChrome.s(11)
                                    font.bold: true
                                    color: bottomChrome.spotMode === "free" ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.spotMode = "free"
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: bottomChrome.s(32)
                            radius: height / 2
                            color: bottomChrome.spotMode === "quiet" ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.07)
                            Behavior on color { ColorAnimation { duration: 130 } }
                            Row {
                                anchors.centerIn: parent
                                spacing: bottomChrome.s(7)
                                Text {
                                    text: "✦"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: bottomChrome.s(12)
                                    color: bottomChrome.spotMode === "quiet" ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                                Text {
                                    text: "Quietest spot"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: bottomChrome.s(11)
                                    font.bold: true
                                    color: bottomChrome.spotMode === "quiet" ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.applyQuietestSpot()
                            }
                        }
                    }
                }

                // 01 Lock position (OFF/ON segmented, iRiS-style)
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Lock position"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredWidth: bottomChrome.s(96)
                        Layout.preferredHeight: bottomChrome.s(28)
                        radius: height / 2
                        color: Qt.rgba(1, 1, 1, 0.07)
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: bottomChrome.s(3)
                            spacing: bottomChrome.s(2)
                            Repeater {
                                model: [
                                    { v: false, label: "OFF" },
                                    { v: true, label: "ON" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: height / 2
                                    color: bottomChrome.isLocked === modelData.v ? ThemeBackend.text : "transparent"
                                    Behavior on color { ColorAnimation { duration: 130 } }
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: bottomChrome.s(10)
                                        font.bold: true
                                        color: bottomChrome.isLocked === modelData.v ? ThemeBackend.crust : ThemeBackend.subtext0
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: bottomChrome.setLock(modelData.v)
                                    }
                                }
                            }
                        }
                    }
                }

                // 02 Bring to front
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: bottomChrome.s(28)
                    color: "transparent"
                    RowLayout {
                        anchors.fill: parent
                        spacing: s(8)
                        Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        Text { text: "Bring to front"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                        Text {
                            text: "󰀾"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(16)
                            color: frontMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0
                        }
                    }
                    MouseArea {
                        id: frontMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetProxy.bringToFront()
                    }
                }

                // 03 Rotate (kept: widgets here rotate by 15° steps)
                RowLayout {
                    Layout.fillWidth: true; spacing: s(8)
                    Text { text: "03"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                    Text { text: "Rotate"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                    ClickButton {
                        implicitHeight: s(28); cornerRadius: s(14); horizontalPadding: s(12)
                        buttonIcon: "󰑖"; buttonText: Math.round(widgetProxy.wRotation) + "°"; textFontSize: s(11)
                        accentColor: Qt.rgba(1, 1, 1, 0.08); textColor: ThemeBackend.text
                        onClicked: widgetProxy.rotateWidget()
                    }
                }

                // 04 Reset widget
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: bottomChrome.s(28)
                    color: "transparent"
                    RowLayout {
                        anchors.fill: parent
                        spacing: s(8)
                        Text { text: "04"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        Text { text: "Reset widget"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                        Text {
                            text: "↺"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(15)
                            font.bold: true
                            color: resetMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0
                        }
                    }
                    MouseArea {
                        id: resetMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetProxy.resetWidgetSize()
                    }
                }

                // 05 Remove from desktop (destructive, red like iRiS)
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: bottomChrome.s(28)
                    color: "transparent"
                    RowLayout {
                        anchors.fill: parent
                        spacing: s(8)
                        Text { text: "05"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.red }
                        Text { text: "Remove from desktop"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); font.bold: true; color: ThemeBackend.red; Layout.fillWidth: true }
                        Text {
                            text: "󰆴"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(16)
                            color: ThemeBackend.red
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: redactorMode.removeWidget(widgetProxy.wId)
                    }
                }

                ClickButton {
                    Layout.fillWidth: true
                    implicitHeight: s(32)
                    cornerRadius: s(10)
                    buttonIcon: "󰆏"
                    buttonText: "Copy / Clone Widget"
                    textFontSize: s(11)
                    accentColor: Qt.rgba(1, 1, 1, 0.08)
                    textColor: ThemeBackend.text
                    onClicked: redactorMode.cloneWidget(widgetProxy.wId)
                }
            }
        }
    }
}
