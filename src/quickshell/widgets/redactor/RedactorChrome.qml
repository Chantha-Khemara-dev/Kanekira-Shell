import QtQuick
import Quickshell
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

    // ── iRiS-style subtle horizontal divider between numbered rows ──
    component Hairline: Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Qt.rgba(1, 1, 1, 0.07)
    }

    // ── iRiS-style PillSlider (solid white fill bar, embedded icon & value) ──
    component PillSlider: Item {
        id: psRoot
        property real minVal: 0
        property real maxVal: 1
        property real value: 0.5
        property color accentColor: ThemeBackend.text
        property color bgColor: Qt.rgba(1, 1, 1, 0.08)
        property string leadingIcon: ""
        property string valueText: ""
        signal moved(real val)
        signal doubleClicked()

        implicitWidth: bottomChrome.s(154)
        implicitHeight: bottomChrome.s(32)

        readonly property real norm: maxVal > minVal
            ? Math.max(0, Math.min(1, (value - minVal) / (maxVal - minVal)))
            : 0
        readonly property real fillWidth: norm <= 0.001
            ? 0
            : Math.max(height, width * norm)

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: psRoot.bgColor
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)
            clip: true

            Rectangle {
                id: fillBar
                width: psRoot.fillWidth
                height: parent.height
                radius: height / 2
                color: psRoot.accentColor
                Behavior on width {
                    enabled: !psMa.pressed
                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                }
            }

            Text {
                visible: psRoot.leadingIcon !== ""
                anchors.left: parent.left
                anchors.leftMargin: bottomChrome.s(11)
                anchors.verticalCenter: parent.verticalCenter
                text: psRoot.leadingIcon
                font.family: ThemeBackend.iconFont
                font.pixelSize: bottomChrome.s(13)
                color: fillBar.width > bottomChrome.s(24) ? ThemeBackend.crust : ThemeBackend.subtext0
                Behavior on color { ColorAnimation { duration: 100 } }
            }

            Text {
                id: valLbl
                visible: psRoot.valueText !== ""
                anchors.right: parent.right
                anchors.rightMargin: bottomChrome.s(12)
                anchors.verticalCenter: parent.verticalCenter
                text: psRoot.valueText
                font.family: ThemeBackend.fontFamily
                font.pixelSize: bottomChrome.s(11)
                font.bold: true
                color: fillBar.width > (parent.width - implicitWidth - bottomChrome.s(18))
                    ? ThemeBackend.crust
                    : ThemeBackend.text
                Behavior on color { ColorAnimation { duration: 100 } }
            }
        }

        MouseArea {
            id: psMa
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function updateFromX(mx) {
                let ratio = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                psRoot.moved(psRoot.minVal + ratio * (psRoot.maxVal - psRoot.minVal));
            }
            onPressed: mouse => { bottomChrome.sliderDragging = true; updateFromX(mouse.x); }
            onDoubleClicked: psRoot.doubleClicked()
            onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
            onReleased: bottomChrome.sliderDragging = false
            onCanceled: bottomChrome.sliderDragging = false
        }
    }

    // ── iRiS-style OFF/ON segmented toggle ──
    component SegToggle: Rectangle {
        id: segRoot
        property bool value: false
        signal toggled(bool v)
        implicitWidth: bottomChrome.s(100)
        implicitHeight: bottomChrome.s(30)
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.08)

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
                    color: here ? ThemeBackend.text : "transparent"
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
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

    // ── iRiS-style monochrome pill switch ──
    component PillSwitch: Item {
        id: swRoot
        property bool value: false
        signal toggled(bool v)
        implicitWidth: bottomChrome.s(46)
        implicitHeight: bottomChrome.s(26)

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: swRoot.value ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.12)
            Behavior on color { ColorAnimation { duration: 150 } }

            Rectangle {
                width: parent.height - bottomChrome.s(6)
                height: width
                radius: width / 2
                y: (parent.height - height) / 2
                x: swRoot.value ? parent.width - width - bottomChrome.s(3) : bottomChrome.s(3)
                color: swRoot.value ? ThemeBackend.crust : ThemeBackend.text
                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }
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

    // ── Arrange tab: position pad + placement modes ──
    property string spotMode: "free" // "free" | "quiet"
    property bool quietPending: false

    readonly property var anchorNames: ["Top left", "Top center", "Top right",
        "Left", "Center", "Right", "Bottom left", "Bottom center", "Bottom right"]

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
    property bool sheetPosFrozen: false
    property real frozenAbsX: 0
    property real frozenAbsY: 0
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
        bottomChrome.liquidAllTick++;
    }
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
        bottomChrome.liquidAllTick++;
    }
    readonly property var liquidRaw: bottomChrome.currentRow ? bottomChrome.currentRow.wLiquid : undefined
    readonly property bool hasLiquidOverride: bottomChrome.liquidRaw !== undefined && bottomChrome.liquidRaw !== null && bottomChrome.liquidRaw !== ""
        && bottomChrome.liquidRaw !== -1 && bottomChrome.liquidRaw !== "-1"
    readonly property bool liquidOn: bottomChrome.hasLiquidOverride
        ? (bottomChrome.liquidRaw === true || bottomChrome.liquidRaw === 1 || bottomChrome.liquidRaw === "1" || bottomChrome.liquidRaw === "true")
        : ThemeBackend.liquidGlass
    function toggleLiquid() {
        redactorMode.setWidgetProperty("wLiquid", bottomChrome.liquidOn ? 0 : 1);
    }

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
    function applyGlassToAll() {
        const model = redactorMode.activeWidgetsModel;
        if (!model || model.count === 0) return;
        const fromCurrent = bottomChrome.bgMode === "glass";
        const blurV = fromCurrent ? bottomChrome.blurPercent : 0;
        const glassV = fromCurrent ? bottomChrome.glassPercent : 0;
        const row = bottomChrome.currentRow;
        const radiusV = (fromCurrent && !bottomChrome.cornerAuto) ? Math.round(bottomChrome.cornerVal) : -1;
        const outlineV = (row && row.wOutline !== undefined && row.wOutline !== null && row.wOutline !== "")
            ? (bottomChrome.outlineOn ? 1 : 0) : 1;
        const ids = [];
        for (let i = 0; i < model.count; i++) ids.push(String(model.get(i).wId));
        for (let j = 0; j < ids.length; j++) {
            redactorMode.setWidgetProperty("wBlur", blurV, ids[j]);
            redactorMode.setWidgetProperty("wGlass", glassV, ids[j]);
            redactorMode.setWidgetProperty("wLiquid", 1, ids[j]);
            redactorMode.setWidgetProperty("wOutline", outlineV, ids[j]);
            if (fromCurrent) redactorMode.setWidgetProperty("wRadius", radiusV, ids[j]);
        }
        bottomChrome.liquidAllTick++;
        redactorMode.commitHistory();
    }
    readonly property bool glassAllOn: {
        bottomChrome.liquidAllTick;
        const model = redactorMode.activeWidgetsModel;
        if (!model || model.count === 0) return false;
        const num = v => { const n = Number(v); return (v === undefined || v === null || v === "" || isNaN(n)) ? -1 : n; };
        const r0 = model.get(0);
        const b0 = num(r0.wBlur), g0 = num(r0.wGlass);
        if (b0 < 0 || g0 < 0) return false;
        for (let i = 0; i < model.count; i++) {
            const r = model.get(i);
            const lr = r.wLiquid;
            if (!(lr === true || lr === 1 || lr === "1" || lr === "true")) return false;
            if (num(r.wBlur) !== b0 || num(r.wGlass) !== g0) return false;
        }
        return true;
    }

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
    readonly property bool flipVertical: {
        const raw = bottomChrome.currentRow ? bottomChrome.currentRow.flipVertical : undefined;
        return raw === true || raw === 1 || raw === "1" || raw === "true";
    }
    function setFlipVertical(on) {
        redactorMode.setWidgetProperty("flipVertical", on ? 1 : 0);
    }
    readonly property bool flipSupported: widgetProxy && widgetProxy.wVariant === "prism" && widgetProxy.wType === "sysall"
    function setLiquid(on) {
        redactorMode.setWidgetProperty("wLiquid", on ? 1 : 0);
        bottomChrome.liquidAllTick++;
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
        case "shared": return "Shared · from Settings";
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
            bottomChrome.liquidAllTick++;
        } else if (mode === "none") {
            bottomChrome.setBlur(0);
            bottomChrome.setGlass(0);
            bottomChrome.setLiquid(false);
        } else if (mode === "glass") {
            bottomChrome.setBlur(0);
            bottomChrome.setGlass(0);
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

    // ── Floating Capsule Pill (Compact iRiS Style) ──
    Rectangle {
        id: chromeCard
        implicitWidth: pillRow.implicitWidth + s(12)
        implicitHeight: s(38)
        radius: height / 2
        color: chromeGlass.active ? "transparent" : Qt.rgba(0.06, 0.06, 0.08, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.13)
        opacity: bottomChrome.sheetOpen ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

        GlassFill {
            id: chromeGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.rgba(0.06, 0.06, 0.08, 1)
            tintAmount: 0.84
        }

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: s(5)

            Text {
                visible: bottomChrome.isLocked
                leftPadding: s(5)
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(12)
                color: ThemeBackend.subtext0
                text: "󰌾"
            }

            // Widget title
            Text {
                leftPadding: bottomChrome.isLocked ? s(2) : s(8)
                rightPadding: s(4)
                text: bottomChrome.widgetTitle
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(11)
                font.bold: true
                color: ThemeBackend.text
            }

            // Unlock button (locked state)
            Rectangle {
                visible: bottomChrome.isLocked
                width: s(28); height: s(28); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Unlock widget"
                ToolTip.visible: lockUnlockMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Unlock widget"
                color: lockUnlockMa.containsMouse ? Qt.lighter(ThemeBackend.blue, 1.1) : ThemeBackend.blue
                scale: lockUnlockMa.pressed ? 0.90 : 1.0
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: s(14)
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

            // Size presets group (S / M / L)
            Rectangle {
                visible: !bottomChrome.isLocked
                implicitWidth: sizeGroupRow.implicitWidth + s(6)
                implicitHeight: s(28)
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    id: sizeGroupRow
                    anchors.centerIn: parent
                    spacing: s(2)

                    Repeater {
                        model: [
                            { key: "Small", scale: 0.8, icon: "󰝣" },
                            { key: "Medium", scale: 1.0, icon: "󰜦" },
                            { key: "Large", scale: 1.35, icon: "󰕰" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: bottomChrome.sizeLabel === modelData.key
                            implicitWidth: s(28)
                            implicitHeight: s(22)
                            radius: height / 2
                            color: active ? ThemeBackend.text : (szPillMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent")
                            Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(13)
                                color: active ? ThemeBackend.crust : ThemeBackend.subtext0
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

            // Bring to front
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(28); height: s(28); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Bring to front"
                ToolTip.visible: layerMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Bring to front"
                color: layerMa.pressed ? Qt.rgba(1, 1, 1, 0.22) : layerMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                scale: layerMa.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.text; text: "󰀾"
                }
                MouseArea {
                    id: layerMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: widgetProxy.bringToFront()
                }
            }

            // Copy / Clone
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(28); height: s(28); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Copy widget"
                ToolTip.visible: cloneMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Copy / Clone widget"
                color: cloneMa.pressed ? Qt.rgba(1, 1, 1, 0.22) : cloneMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                scale: cloneMa.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.text; text: "󰆏"
                }
                MouseArea {
                    id: cloneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: redactorMode.cloneWidget(widgetProxy.wId)
                }
            }

            // Lock
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(28); height: s(28); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Lock widget"
                ToolTip.visible: lockMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Lock widget"
                color: lockMa.pressed ? Qt.rgba(1, 1, 1, 0.22) : lockMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.07)
                scale: lockMa.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.subtext0; text: "󰍀"
                }
                MouseArea {
                    id: lockMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.toggleLock()
                }
            }

            // Remove
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(28); height: s(28); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Remove widget"
                ToolTip.visible: rmMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Remove widget"
                color: rmMa.containsMouse ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.28) : Qt.rgba(1, 1, 1, 0.07)
                scale: rmMa.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(15)
                    color: rmMa.containsMouse ? ThemeBackend.red : ThemeBackend.text
                    text: "󰍴"
                }
                MouseArea {
                    id: rmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: redactorMode.removeWidget(widgetProxy.wId)
                }
            }

            // Settings toggle (crisp white circle)
            Rectangle {
                visible: !bottomChrome.isLocked
                width: s(28); height: s(28); radius: width / 2
                Accessible.role: Accessible.Button
                Accessible.name: "Widget settings"
                ToolTip.visible: tuneMa.containsMouse
                ToolTip.delay: 450
                ToolTip.text: "Widget settings"
                color: bottomChrome.sheetOpen ? ThemeBackend.blue : (tuneMa.containsMouse ? Qt.lighter(ThemeBackend.text, 1.05) : ThemeBackend.text)
                scale: tuneMa.pressed ? 0.90 : 1.0
                Behavior on color { ColorAnimation { duration: 130 } }
                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    font.family: ThemeBackend.iconFont; font.pixelSize: s(14); color: ThemeBackend.crust; text: "󰒓"
                }
                MouseArea {
                    id: tuneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: bottomChrome.sheetOpen = !bottomChrome.sheetOpen
                }
            }
        }
    }

    // ── iRiS-Style 3-Tab Settings Sheet (Smooth Open/Close + Sliding Tabs) ──
    Rectangle {
        id: settingsSheet

        readonly property bool shouldShow: bottomChrome.sheetOpen && !bottomChrome.isLocked
        property real openProgress: 0.0
        visible: openProgress > 0.001

        onShouldShowChanged: {
            if (shouldShow) {
                placeMode = "";
                placed = false;
                snapToScreen();
                sheetCloseAnim.stop();
                sheetOpenAnim.restart();
            } else {
                sheetOpenAnim.stop();
                sheetCloseAnim.restart();
            }
        }

        NumberAnimation {
            id: sheetOpenAnim
            target: settingsSheet
            property: "openProgress"
            to: 1.0
            duration: 420
            easing.type: Easing.OutQuint
        }

        NumberAnimation {
            id: sheetCloseAnim
            target: settingsSheet
            property: "openProgress"
            to: 0.0
            duration: 260
            easing.type: Easing.InOutCubic
        }

        opacity: Math.max(0.0, Math.min(1.0, openProgress * 1.35))
        transform: [
            Scale {
                origin.x: settingsSheet.width / 2
                origin.y: settingsSheet.height / 2
                xScale: 0.92 + 0.08 * settingsSheet.openProgress
                yScale: 0.92 + 0.08 * settingsSheet.openProgress
            },
            Translate {
                y: (1.0 - settingsSheet.openProgress) * bottomChrome.s(14)
            }
        ]

        width: s(364)
        readonly property real maxBodyHeight: s(470)
        height: headerBlock.implicitHeight + Math.min(maxBodyHeight, activeTabContentHeight) + s(48)
        Behavior on height {
            enabled: settingsSheet.openProgress > 0.5
            NumberAnimation { duration: 340; easing.type: Easing.OutQuint }
        }

        radius: s(22)
        color: sheetGlass.active ? "transparent" : Qt.rgba(0.07, 0.07, 0.09, 0.95)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.13)
        z: 60

        readonly property real activeTabContentHeight: {
            if (bottomChrome.sheetTab === 0) return tab0Col.implicitHeight;
            if (bottomChrome.sheetTab === 1) return tab1Col.implicitHeight;
            return tab2Col.implicitHeight;
        }

        property string placeMode: ""
        property bool placed: false

        function snapToScreen() {
            if (!shouldShow || !widgetProxy || !redactorMode) return;
            if (bottomChrome.sliderDragging) return;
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
                    desiredX = centerX;
                    desiredY = belowY;
                } else if (chosen === "above") {
                    desiredX = centerX;
                    desiredY = aboveY;
                } else {
                    desiredX = centerX;
                    desiredY = topClampedY;
                }
                settingsSheet.placed = true;
            } else {
                desiredX = Math.max(cardL + margin, Math.min(cardR - sW - margin, sTl.x));
                desiredY = Math.max(cardT + margin, Math.min(cardB - sH - margin, sTl.y));
            }

            settingsSheet.x += (desiredX - sTl.x) * (settingsSheet.width / sW);
            settingsSheet.y += (desiredY - sTl.y) * (settingsSheet.height / sH);
        }

        Timer {
            interval: 16
            repeat: true
            running: settingsSheet.shouldShow
            onTriggered: settingsSheet.snapToScreen()
        }

        GlassFill {
            id: sheetGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: Qt.rgba(0.06, 0.06, 0.08, 1)
            tintAmount: 0.86
        }

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: s(1)
            radius: parent.radius
            color: Qt.rgba(1, 1, 1, 0.14)
            z: 2
        }

        MouseArea {
            anchors.fill: parent
            drag.target: settingsSheet
            drag.axis: Drag.XAndYAxis
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        }

        ColumnLayout {
            id: sheetCol
            anchors.fill: parent
            anchors.margins: s(18)
            spacing: s(14)

            // ── Fixed Header + Sliding Segmented Tabs ──
            ColumnLayout {
                id: headerBlock
                Layout.fillWidth: true
                spacing: s(14)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: s(12)

                    Rectangle {
                        width: s(40); height: s(40); radius: s(12)
                        color: (typeof ThemeBackend !== "undefined" && ThemeBackend.lavender)
                            ? ThemeBackend.lavender
                            : ThemeBackend.blue
                        Text {
                            anchors.centerIn: parent
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(20)
                            color: "#ffffff"
                            text: bottomChrome.widgetIcon
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: s(1)
                        Text {
                            text: bottomChrome.sizeLabel + (bottomChrome.currentDesignLabel ? (" · " + bottomChrome.currentDesignLabel) : " · Serpantinum")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(11)
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            text: bottomChrome.widgetTitle
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(17)
                            font.bold: true
                            color: ThemeBackend.text
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        width: s(30); height: s(30); radius: width / 2
                        color: sheetCloseMa.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.08)
                        scale: sheetCloseMa.pressed ? 0.88 : (sheetCloseMa.containsMouse ? 1.06 : 1.0)
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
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

                Rectangle {
                    id: tabTrack
                    Layout.fillWidth: true
                    height: s(34)
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.06)

                    Rectangle {
                        id: tabIndicator
                        readonly property real pad: bottomChrome.s(3)
                        readonly property real segW: (tabTrack.width - pad * 2) / 3
                        y: pad
                        x: pad + bottomChrome.sheetTab * segW
                        width: segW
                        height: tabTrack.height - pad * 2
                        radius: height / 2
                        color: ThemeBackend.text

                        Behavior on x {
                            NumberAnimation { duration: 320; easing.type: Easing.OutQuint }
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: s(3)
                        spacing: 0

                        Repeater {
                            model: ["Widget", "Look", "Arrange"]
                            delegate: Item {
                                required property string modelData
                                required property int index
                                readonly property bool active: bottomChrome.sheetTab === index
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.bold: active
                                    color: active ? ThemeBackend.crust : (tabMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)
                                    Behavior on color { ColorAnimation { duration: 200 } }
                                }
                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        bottomChrome.sheetTab = index;
                                        sheetFlick.contentY = 0;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ── Scrollable Tab Body + Bottom Fade Hint ──
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: sheetFlick
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: settingsSheet.activeTabContentHeight
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height

                    // ════════════════ TAB 0: Widget ════════════════
                    ColumnLayout {
                        id: tab0Col
                        width: sheetFlick.width
                        spacing: s(12)
                        opacity: bottomChrome.sheetTab === 0 ? 1.0 : 0.0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        Text {
                            text: "Size"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(12)
                            color: ThemeBackend.subtext0
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: s(8)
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
                                    height: s(78)
                                    radius: s(16)
                                    color: active ? ThemeBackend.text : (szCardMa.containsMouse ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.06))
                                    scale: szCardMa.pressed ? 0.95 : 1.0
                                    Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        spacing: s(7)
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: s(22)
                                            color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                            text: modelData.icon
                                        }
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: s(12)
                                            font.bold: active
                                            color: active ? ThemeBackend.crust : ThemeBackend.subtext0
                                            text: modelData.key
                                        }
                                    }
                                    MouseArea {
                                        id: szCardMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: bottomChrome.applySizePreset(modelData.scale)
                                    }
                                }
                            }
                        }

                        Item { Layout.preferredHeight: s(2) }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: s(38)
                            spacing: s(10)
                            Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.subtext0 }
                            Text { text: "Scale"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            PillSlider {
                                Layout.preferredWidth: s(154)
                                minVal: 0.5; maxVal: 1.8
                                value: Math.max(0.5, Math.min(1.8, bottomChrome.currentScaleRatio))
                                leadingIcon: "󰩨"
                                valueText: Math.round(bottomChrome.currentScaleRatio * 100) + "%"
                                onMoved: val => bottomChrome.applySizePreset(val)
                                onDoubleClicked: bottomChrome.applySizePreset(1.0)
                            }
                        }

                        Hairline { visible: bottomChrome.hasVariants }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: s(8)
                            visible: bottomChrome.hasVariants
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: s(10)
                                Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.subtext0 }
                                Text { text: "Face"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            }

                            Flow {
                                Layout.fillWidth: true
                                spacing: s(6)
                                Repeater {
                                    model: bottomChrome.variantsList
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool active: widgetProxy.wVariant === modelData.id
                                        implicitWidth: vTxt.implicitWidth + s(16)
                                        height: s(28)
                                        radius: height / 2
                                        color: active ? ThemeBackend.text : Qt.rgba(1, 1, 1, 0.07)
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Text {
                                            id: vTxt; anchors.centerIn: parent
                                            text: modelData.label || modelData.id
                                            font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: active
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

                        Hairline { visible: topAddRep.count > 0 || botAddRep.count > 0 }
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

                    // ════════════════ TAB 1: Look ════════════════
                    ColumnLayout {
                        id: tab1Col
                        width: sheetFlick.width
                        spacing: s(10)
                        opacity: bottomChrome.sheetTab === 1 ? 1.0 : 0.0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: s(8)
                            visible: bottomChrome.hasVariants

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "Design"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.text }
                                Item { Layout.fillWidth: true }
                                Text { text: bottomChrome.currentDesignLabel || "This widget only"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            }

                            GridLayout {
                                Layout.fillWidth: true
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
                                        implicitHeight: designCol.implicitHeight + bottomChrome.s(14)
                                        radius: bottomChrome.s(14)
                                        color: active ? ThemeBackend.text : (desMa.containsMouse ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(1, 1, 1, 0.06))
                                        scale: desMa.pressed ? 0.94 : (desMa.containsMouse && !active ? 1.03 : 1.0)
                                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                                        ColumnLayout {
                                            id: designCol
                                            anchors.fill: parent
                                            anchors.margins: bottomChrome.s(7)
                                            spacing: bottomChrome.s(6)

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: bottomChrome.s(50)
                                                radius: bottomChrome.s(9)
                                                clip: true
                                                color: Qt.rgba(0.08, 0.08, 0.11, 0.94)

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: miniLoader.status !== Loader.Ready
                                                    text: modelData.icon ? String(modelData.icon) : String(modelData.label || modelData.id).charAt(0).toUpperCase()
                                                    font.family: ThemeBackend.fontFamily
                                                    font.pixelSize: bottomChrome.s(16)
                                                    font.bold: true
                                                    color: ThemeBackend.subtext0
                                                }

                                                Item {
                                                    id: miniStage
                                                    anchors.fill: parent
                                                    clip: true
                                                    readonly property var dSize: WidgetRegistry.defaultSize(widgetProxy.wType, designCard.modelData.id)
                                                    readonly property real fitScale: Math.max(
                                                        width / Math.max(1, dSize.w),
                                                        height / Math.max(1, dSize.h))
                                                    Loader {
                                                        id: miniLoader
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
                                                font.bold: designCard.active
                                                color: designCard.active ? ThemeBackend.crust : ThemeBackend.subtext0
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: desMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: widgetProxy.applyVariant(modelData.id)
                                        }
                                    }
                                }
                            }
                        }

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
                                columnSpacing: s(6)
                                rowSpacing: s(6)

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
                                        implicitHeight: bgCol.implicitHeight + bottomChrome.s(12)
                                        radius: bottomChrome.s(13)
                                        color: active ? ThemeBackend.text : (bgCardMa.containsMouse ? Qt.rgba(1, 1, 1, 0.09) : "transparent")
                                        scale: bgCardMa.pressed ? 0.93 : (bgCardMa.containsMouse && !active ? 1.04 : 1.0)
                                        Behavior on color { ColorAnimation { duration: 180; easing.type: Easing.OutCubic } }
                                        Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutBack } }

                                        ColumnLayout {
                                            id: bgCol
                                            anchors.fill: parent
                                            anchors.margins: bottomChrome.s(5)
                                            spacing: bottomChrome.s(6)

                                            Rectangle {
                                                Layout.fillWidth: true
                                                Layout.preferredHeight: bottomChrome.s(44)
                                                radius: bottomChrome.s(9)
                                                clip: true
                                                border.width: 1
                                                border.color: Qt.rgba(1, 1, 1, 0.08)

                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: Qt.rgba(0.24, 0.16, 0.22, 1) }
                                                    GradientStop { position: 1.0; color: Qt.rgba(0.10, 0.12, 0.18, 1) }
                                                }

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
                                                Rectangle { anchors.fill: parent; visible: bgCard.modelData.mode === "none"; color: Qt.rgba(0.05, 0.05, 0.07, 0.85) }
                                                Rectangle { anchors.fill: parent; visible: bgCard.modelData.mode === "solid"; color: Qt.rgba(0.06, 0.06, 0.09, 0.65) }
                                                Rectangle { anchors.fill: parent; visible: bgCard.modelData.mode === "tinted"; color: Qt.alpha(ThemeBackend.mauve, 0.45) }
                                                Rectangle { anchors.fill: parent; visible: bgCard.modelData.mode === "glass"; color: Qt.rgba(1, 1, 1, 0.14) }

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
                                                font.bold: bgCard.active
                                                color: bgCard.active ? ThemeBackend.crust : ThemeBackend.subtext0
                                                elide: Text.ElideRight
                                            }
                                        }

                                        MouseArea {
                                            id: bgCardMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: bottomChrome.applyBgMode(bgCard.modelData.mode)
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.preferredHeight: s(2) }

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(36); spacing: s(10)
                            Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Corners"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            PillSlider {
                                minVal: -1; maxVal: 48
                                value: bottomChrome.cornerAuto ? -1 : bottomChrome.cornerVal
                                leadingIcon: "󰘢"
                                valueText: bottomChrome.cornerAuto ? "Auto" : Math.round(bottomChrome.cornerVal) + "px"
                                onMoved: val => { if (val < 0) bottomChrome.setCornerAuto(); else bottomChrome.setCorner(val); }
                                onDoubleClicked: bottomChrome.setCornerAuto()
                            }
                        }

                        Hairline {}

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(36); spacing: s(10)
                            Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Surface opacity"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            PillSlider {
                                minVal: 0.1; maxVal: 1.0
                                value: widgetProxy.wOpacity
                                leadingIcon: "󰖌"
                                valueText: Math.round(widgetProxy.wOpacity * 100) + "%"
                                onMoved: val => redactorMode.setWidgetProperty("wOpacity", val)
                                onDoubleClicked: redactorMode.setWidgetProperty("wOpacity", 1.0)
                            }
                        }

                        Hairline {}

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(36); spacing: s(10)
                            Text { text: "03"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Outline"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            SegToggle {
                                value: bottomChrome.outlineOn
                                Accessible.role: Accessible.Button
                                Accessible.name: "Outline (this widget only)"
                                onToggled: v => bottomChrome.setOutline(v)
                            }
                        }

                        Hairline {}

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(36); spacing: s(10)
                            Text { text: "04"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Frost"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            PillSlider {
                                minVal: 0; maxVal: 100
                                value: bottomChrome.blurPercent
                                valueText: Math.round(bottomChrome.blurPercent) + "%"
                                onMoved: val => bottomChrome.setBlur(val)
                                onDoubleClicked: bottomChrome.setBlur(0)
                            }
                        }

                        Hairline {}

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(36); spacing: s(10)
                            Text { text: "05"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Glass"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            PillSlider {
                                minVal: 0; maxVal: 100
                                value: bottomChrome.glassPercent
                                valueText: Math.round(bottomChrome.glassPercent) + "%"
                                onMoved: val => bottomChrome.setGlass(val)
                                onDoubleClicked: bottomChrome.setGlass(0)
                            }
                        }

                        Hairline {}

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: s(36)
                            radius: s(8)
                            color: liqMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }
                            MouseArea {
                                id: liqMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.setLiquid(!bottomChrome.liquidOn)
                            }
                            RowLayout {
                                anchors.fill: parent; spacing: s(10)
                                Text { text: "06"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                                Text { text: "Liquid Glass"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                                PillSwitch {
                                    value: bottomChrome.liquidOn
                                    Accessible.role: Accessible.Button
                                    Accessible.name: "Liquid Glass (this widget only)"
                                    onToggled: v => bottomChrome.setLiquid(v)
                                }
                            }
                        }

                        Hairline {}

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: s(36)
                            radius: s(8)
                            color: blurMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }
                            MouseArea {
                                id: blurMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: bottomChrome.setBlurOn(!bottomChrome.blurOn)
                            }
                            RowLayout {
                                anchors.fill: parent; spacing: s(10)
                                Text { text: "07"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                                Text { text: "Blur"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                                PillSwitch {
                                    value: bottomChrome.blurOn
                                    Accessible.role: Accessible.Button
                                    Accessible.name: "Blur (this widget only)"
                                    onToggled: v => bottomChrome.setBlurOn(v)
                                }
                            }
                        }

                        Hairline { visible: bottomChrome.flipSupported }
                        RowLayout {
                            visible: bottomChrome.flipSupported
                            Layout.fillWidth: true; Layout.preferredHeight: s(36); spacing: s(10)
                            Text { text: "08"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Flip"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            SegToggle {
                                value: bottomChrome.flipVertical
                                Accessible.role: Accessible.Button
                                Accessible.name: "Flip label/icon (Vitals Prism)"
                                onToggled: v => bottomChrome.setFlipVertical(v)
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: s(4)
                            Layout.bottomMargin: s(8)
                            spacing: s(8)

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: s(34)
                                radius: s(10)
                                color: bottomChrome.glassAllOn
                                    ? ThemeBackend.text
                                    : (applyGlassMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.07))
                                scale: applyGlassMa.pressed ? 0.96 : 1.0
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                Row {
                                    anchors.centerIn: parent; spacing: s(6)
                                    Text { text: bottomChrome.glassAllOn ? "󰄬" : "󰌨"; font.family: ThemeBackend.iconFont; font.pixelSize: s(13); color: bottomChrome.glassAllOn ? ThemeBackend.crust : ThemeBackend.subtext0 }
                                    Text { text: bottomChrome.glassAllOn ? "Glass: All" : "Glass on all"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: bottomChrome.glassAllOn ? ThemeBackend.crust : ThemeBackend.text }
                                }
                                MouseArea {
                                    id: applyGlassMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    Accessible.role: Accessible.Button
                                    Accessible.name: "Apply this Glass look to every widget"
                                    onClicked: bottomChrome.applyGlassToAll()
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: s(34)
                                radius: s(10)
                                color: bottomChrome.liquidAllOn
                                    ? ThemeBackend.text
                                    : (liqAllMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.07))
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Row {
                                    anchors.centerIn: parent; spacing: s(6)
                                    Text { text: "󰖌"; font.family: ThemeBackend.iconFont; font.pixelSize: s(13); color: bottomChrome.liquidAllOn ? ThemeBackend.crust : ThemeBackend.subtext0 }
                                    Text { text: bottomChrome.liquidAllOn ? "Liquid: All On" : "Liquid: All Off"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: bottomChrome.liquidAllOn ? ThemeBackend.crust : ThemeBackend.text }
                                }
                                MouseArea {
                                    id: liqAllMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: bottomChrome.toggleLiquidAll()
                                }
                            }
                        }
                    }

                    // ════════════════ TAB 2: Arrange ════════════════
                    ColumnLayout {
                        id: tab2Col
                        width: sheetFlick.width
                        spacing: s(10)
                        opacity: bottomChrome.sheetTab === 2 ? 1.0 : 0.0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Position"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(12); color: ThemeBackend.text }
                            Item { Layout.fillWidth: true }
                            Text { text: bottomChrome.positionLabel; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: s(14)

                            GridLayout {
                                columns: 3
                                columnSpacing: s(6)
                                rowSpacing: s(6)
                                Layout.preferredWidth: s(126)

                                Repeater {
                                    model: [
                                        { c: 0, r: 0, g: "↖" }, { c: 1, r: 0, g: "↑" }, { c: 2, r: 0, g: "↗" },
                                        { c: 0, r: 1, g: "←" }, { c: 1, r: 1, g: "◎" }, { c: 2, r: 1, g: "→" },
                                        { c: 0, r: 2, g: "↙" }, { c: 1, r: 2, g: "↓" }, { c: 2, r: 2, g: "↘" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool here: bottomChrome.currentAnchor === modelData.r * 3 + modelData.c
                                        Layout.preferredWidth: bottomChrome.s(38)
                                        Layout.preferredHeight: bottomChrome.s(38)
                                        radius: bottomChrome.s(10)
                                        color: here ? ThemeBackend.text
                                            : (padMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.06))
                                        scale: padMa.pressed ? 0.90 : 1.0
                                        Behavior on color { ColorAnimation { duration: 150 } }
                                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.g
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: bottomChrome.s(14)
                                            font.bold: true
                                            color: parent.here ? ThemeBackend.crust : ThemeBackend.subtext0
                                        }
                                        MouseArea {
                                            id: padMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: bottomChrome.snapToPosition(modelData.c, modelData.r)
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: s(8)

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: bottomChrome.s(40)
                                    radius: height / 2
                                    color: bottomChrome.spotMode === "free"
                                        ? ThemeBackend.text
                                        : (freeMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: bottomChrome.s(14)
                                        spacing: bottomChrome.s(8)
                                        Text { text: "❖"; font.family: ThemeBackend.fontFamily; font.pixelSize: bottomChrome.s(13); color: bottomChrome.spotMode === "free" ? ThemeBackend.crust : ThemeBackend.subtext0 }
                                        Text { text: "Free position"; font.family: ThemeBackend.fontFamily; font.pixelSize: bottomChrome.s(12); font.bold: true; color: bottomChrome.spotMode === "free" ? ThemeBackend.crust : ThemeBackend.text }
                                    }
                                    MouseArea {
                                        id: freeMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: bottomChrome.spotMode = "free"
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: bottomChrome.s(40)
                                    radius: height / 2
                                    color: bottomChrome.spotMode === "quiet"
                                        ? ThemeBackend.text
                                        : (quietMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                                    Behavior on color { ColorAnimation { duration: 160 } }
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: bottomChrome.s(14)
                                        spacing: bottomChrome.s(8)
                                        Text { text: "✦"; font.family: ThemeBackend.fontFamily; font.pixelSize: bottomChrome.s(13); color: bottomChrome.spotMode === "quiet" ? ThemeBackend.crust : ThemeBackend.subtext0 }
                                        Text { text: "Quietest spot"; font.family: ThemeBackend.fontFamily; font.pixelSize: bottomChrome.s(12); font.bold: true; color: bottomChrome.spotMode === "quiet" ? ThemeBackend.crust : ThemeBackend.text }
                                    }
                                    MouseArea {
                                        id: quietMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: bottomChrome.applyQuietestSpot()
                                    }
                                }
                            }
                        }

                        Item { Layout.preferredHeight: s(4) }

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(38); spacing: s(10)
                            Text { text: "01"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Lock position"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            SegToggle { value: bottomChrome.isLocked; onToggled: v => bottomChrome.setLock(v) }
                        }

                        Hairline {}

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: s(38); radius: s(8)
                            color: frontMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }
                            RowLayout {
                                anchors.fill: parent; spacing: s(10)
                                Text { text: "02"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                                Text { text: "Bring to front"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                                Text { text: "󰀾"; font.family: ThemeBackend.iconFont; font.pixelSize: s(17); color: frontMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0 }
                            }
                            MouseArea { id: frontMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: widgetProxy.bringToFront() }
                        }

                        Hairline {}

                        RowLayout {
                            Layout.fillWidth: true; Layout.preferredHeight: s(38); spacing: s(10)
                            Text { text: "03"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                            Text { text: "Rotate"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                            Rectangle {
                                implicitWidth: rotRow.implicitWidth + s(20); height: s(28); radius: height / 2
                                color: rotMa.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08)
                                Behavior on color { ColorAnimation { duration: 130 } }
                                Row {
                                    id: rotRow; anchors.centerIn: parent; spacing: s(5)
                                    Text { text: "󰑖"; font.family: ThemeBackend.iconFont; font.pixelSize: s(13); color: ThemeBackend.subtext0 }
                                    Text { text: Math.round(widgetProxy.wRotation) + "°"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); font.bold: true; color: ThemeBackend.text }
                                }
                                MouseArea { id: rotMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: widgetProxy.rotateWidget() }
                            }
                        }

                        Hairline {}

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: s(38); radius: s(8)
                            color: resetMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }
                            RowLayout {
                                anchors.fill: parent; spacing: s(10)
                                Text { text: "04"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                                Text { text: "Reset widget"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                                Text { text: "↺"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(16); font.bold: true; color: resetMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0 }
                            }
                            MouseArea { id: resetMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: widgetProxy.resetWidgetSize() }
                        }

                        Hairline {}

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: s(38); radius: s(8)
                            color: cloneRowMa.containsMouse ? Qt.rgba(1, 1, 1, 0.05) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }
                            RowLayout {
                                anchors.fill: parent; spacing: s(10)
                                Text { text: "05"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                                Text { text: "Duplicate widget"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.text; Layout.fillWidth: true }
                                Text { text: "󰆏"; font.family: ThemeBackend.iconFont; font.pixelSize: s(16); color: cloneRowMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0 }
                            }
                            MouseArea { id: cloneRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: redactorMode.cloneWidget(widgetProxy.wId) }
                        }

                        Hairline {}

                        Rectangle {
                            Layout.fillWidth: true; Layout.preferredHeight: s(38); radius: s(8)
                            color: rmRowMa.containsMouse ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.10) : "transparent"
                            Behavior on color { ColorAnimation { duration: 130 } }
                            RowLayout {
                                anchors.fill: parent; spacing: s(10)
                                Text { text: "06"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(11); color: ThemeBackend.subtext0 }
                                Text { text: "Remove from desktop"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.red; Layout.fillWidth: true }
                                Rectangle {
                                    width: s(20); height: s(20); radius: width / 2
                                    color: ThemeBackend.red
                                    Text { anchors.centerIn: parent; text: "−"; font.family: ThemeBackend.fontFamily; font.pixelSize: s(13); font.bold: true; color: ThemeBackend.crust }
                                }
                            }
                            MouseArea { id: rmRowMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: redactorMode.removeWidget(widgetProxy.wId) }
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: s(26)
                    visible: sheetFlick.contentHeight > sheetFlick.height && (sheetFlick.contentY + sheetFlick.height < sheetFlick.contentHeight - 4)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 1.0; color: Qt.rgba(0.06, 0.06, 0.08, 0.92) }
                    }
                }
            }
        }
    }
}