import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../"
import ".."
import "../../reusables"

Item {
    id: redactorMode
    anchors.fill: parent

    required property var host
    required property var redactorWindow

    function s(val) { return Scaler.s(val); }

    ListModel {
        id: activeWidgetsModel
        dynamicRoles: true
        onCountChanged: redactorMode.updateToolbarObscured()
    }

    property alias activeWidgetsModel: activeWidgetsModel
    property alias workspaceArea: workspaceArea
    property alias liquidLayer: stageLiquidLayer
    property alias toolbar: toolbar
    property alias initTimer: initTimer
    property alias toolbarCheckTimer: toolbarCheckTimer
    property alias geometry: geometry

    property string selectedId: host.targetSelectedWidgetId
    property bool gridEnabled: false
    property string nudgeTargetId: ""
    readonly property bool canNudge: selectedId !== "" && !(imagePickerLoader.item && imagePickerLoader.item.visible)
    property bool toolbarObscured: false
    property bool isReady: false
    property bool isInitializing: true
    property int topZ: 1

    readonly property var selectedWidget: {
        if (!selectedId) return null;
        for (let i = 0; i < widgetRepeater.count; i++) {
            let p = widgetRepeater.itemAt(i);
            if (p && String(p.wId) === String(selectedId)) {
                return (p.preview && p.preview.item) ? p.preview.item : p;
            }
        }
        return null;
    }

    readonly property var currentWidget: selectedWidget
    readonly property var activeWidget: selectedWidget

    onSelectedIdChanged: updateToolbarObscured()
    onWidthChanged: updateToolbarObscured()
    onHeightChanged: updateToolbarObscured()

    Connections {
        target: host
        function onTargetSelectedWidgetIdChanged() {
            redactorMode.selectedId = host.targetSelectedWidgetId;
        }
    }

    property real safeMinX: 0
    property real safeMinY: 0
    property real safeWidth: redactorMode.width
    property real safeHeight: redactorMode.height

    readonly property var _barPreview: barPreviewLoader.item
    readonly property var _dockPreview: dockPreviewLoader.item
    readonly property real safeTop: {
        let top = 0;
        if (_barPreview && _barPreview.visible && _barPreview.barPosition === "top") top = Math.max(top, _barPreview.safeInset);
        if (_dockPreview && _dockPreview.visible && _dockPreview.dockPos === "top") top = Math.max(top, _dockPreview.safeInset);
        return top;
    }
    readonly property real safeBottom: {
        let bot = 0;
        if (_barPreview && _barPreview.visible && _barPreview.barPosition === "bottom") bot = Math.max(bot, _barPreview.safeInset);
        if (_dockPreview && _dockPreview.visible && _dockPreview.dockPos === "bottom") bot = Math.max(bot, _dockPreview.safeInset);
        return bot;
    }
    readonly property real safeLeft: {
        let l = 0;
        if (_barPreview && _barPreview.visible && _barPreview.barPosition === "left") l = Math.max(l, _barPreview.safeInset);
        if (_dockPreview && _dockPreview.visible && _dockPreview.dockPos === "left") l = Math.max(l, _dockPreview.safeInset);
        return l;
    }
    readonly property real safeRight: {
        let r = 0;
        if (_barPreview && _barPreview.visible && _barPreview.barPosition === "right") r = Math.max(r, _barPreview.safeInset);
        if (_dockPreview && _dockPreview.visible && _dockPreview.dockPos === "right") r = Math.max(r, _dockPreview.safeInset);
        return r;
    }

    property int openSheetCount: 0
    readonly property bool selectedAllowsChromeOverlap: {
        if (!selectedId || !activeWidgetsModel) return false;
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let it = activeWidgetsModel.get(i);
            if (it && String(it.wId) === selectedId) {
                return geometry.allowsChromeOverlap(String(it.wType || ""));
            }
        }
        return false;
    }

    Connections {
        target: WidgetSync
        ignoreUnknownSignals: true

        function onPresetApplied(monitor, widgetsList) {
            if (String(monitor).replace(/[^a-zA-Z0-9_-]/g, "_") !== redactorWindow.safeMonitorName) return;
            redactorMode._layoutDirty = false;
            redactorMode.loadLayoutFromText(JSON.stringify(widgetsList));
        }

        function onWidgetAdded(monitor) {
            if (!redactorWindow.visible && String(monitor).replace(/[^a-zA-Z0-9_-]/g, "_") === redactorWindow.safeMonitorName)
                redactorMode._layoutDirty = true;
        }
        function onWidgetRemoved(monitor) {
            if (!redactorWindow.visible && String(monitor).replace(/[^a-zA-Z0-9_-]/g, "_") === redactorWindow.safeMonitorName)
                redactorMode._layoutDirty = true;
        }
        function onWidgetsByTypeRemoved(monitor) {
            if (!redactorWindow.visible && String(monitor).replace(/[^a-zA-Z0-9_-]/g, "_") === redactorWindow.safeMonitorName)
                redactorMode._layoutDirty = true;
        }
        function onWidgetsCleared(monitor) {
            if (!redactorWindow.visible && String(monitor).replace(/[^a-zA-Z0-9_-]/g, "_") === redactorWindow.safeMonitorName)
                redactorMode._layoutDirty = true;
        }

        function onPositionChanged(monitor, widgetId, x, y) {
            if (monitor !== redactorWindow.safeMonitorName) return;
            let target = String(widgetId).trim();
            for (let i = 0; i < activeWidgetsModel.count; i++) {
                let item = activeWidgetsModel.get(i);
                if (String(item.wId).trim() === target) {
                    activeWidgetsModel.setProperty(i, "wX", x);
                    activeWidgetsModel.setProperty(i, "wY", y);
                    redactorMode.queueUpdateToolbarObscured();
                    break;
                }
            }
        }

        function onPropertyChanged(monitor, widgetId, propName, val) {
            if (monitor && monitor !== redactorWindow.safeMonitorName) return;
            let target = String(widgetId).trim();
            for (let i = 0; i < activeWidgetsModel.count; i++) {
                let item = activeWidgetsModel.get(i);
                if (String(item.wId).trim() === target) {
                    activeWidgetsModel.setProperty(i, propName, val);
                    let proxy = widgetRepeater.itemAt(i);
                    if (proxy && proxy.preview && proxy.preview.item) {
                        try {
                            if (proxy.preview.item[propName] !== undefined) {
                                proxy.preview.item[propName] = val;
                            }
                        } catch (e) {}
                    }
                    break;
                }
            }
        }
    }
    RedactorGeometry {
        id: geometry
        safeWidth: redactorMode.safeWidth
        safeHeight: redactorMode.safeHeight
        safeLeft: redactorMode.safeLeft
        safeTop: redactorMode.safeTop
        safeRight: redactorMode.safeRight
        safeBottom: redactorMode.safeBottom
        gridEnabled: redactorMode.gridEnabled
        repeater: widgetRepeater
    }

    RedactorHistory {
        id: historyStore
        redactorMode: redactorMode
    }

    Timer {
        id: toolbarCheckTimer
        interval: 100
        repeat: false
        onTriggered: redactorMode.updateToolbarObscured()
    }

    function queueUpdateToolbarObscured() {
        toolbarCheckTimer.restart();
    }

    function removeWidget(widgetId) {
        let rmId = String(widgetId);
        if (!rmId) return;
        if (redactorMode.selectedId === rmId) {
            redactorMode.selectedId = "";
            host.targetSelectedWidgetId = "";
        }
        WidgetSync.removeWidget(redactorWindow.safeMonitorName, rmId);
        if (activeWidgetsModel) {
            for (let i = activeWidgetsModel.count - 1; i >= 0; i--) {
                if (String(activeWidgetsModel.get(i).wId) === rmId) {
                    activeWidgetsModel.remove(i, 1);
                }
            }
            if (activeWidgetsModel.count === 0) {
                redactorMode.selectedId = "";
                host.targetSelectedWidgetId = "";
            }
        }
        redactorMode.updateToolbarObscured();
    }

    // Copy/clone: duplicate a widget with all its look/settings, nudged so
    // the copy doesn't hide exactly underneath the original. The copy
    // becomes the selection and is synced to the desktop like a new widget.
    function cloneWidget(widgetId) {
        let srcId = String(widgetId);
        if (!srcId || !activeWidgetsModel) return;
        let src = null;
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let it = activeWidgetsModel.get(i);
            if (String(it.wId) === srcId) { src = it; break; }
        }
        if (!src) return;

        let w = Number(src.wWidth) || 0;
        let h = Number(src.wHeight) || 0;
        let off = s(24);
        let sx = Number(src.wX) || 0;
        let sy = Number(src.wY) || 0;
        let wType = String(src.wType || "");
        let rawX = sx + off;
        let rawY = sy + off;
        let clamped = geometry.clampBounds(wType, rawX, rawY, w, h);
        let nx = clamped.x;
        let ny = clamped.y;
        if (nx === sx && sx > off) nx = geometry.clampBounds(wType, sx - off, ny, w, h).x;
        if (ny === sy && sy > off) ny = geometry.clampBounds(wType, nx, sy - off, w, h).y;

        let newId = "w_" + Date.now() + "_" + Math.floor(Math.random() * 1000);
        let entry = {};
        for (let k in src) entry[k] = src[k];
        entry.wId = newId;
        entry.wX = nx;
        entry.wY = ny;
        activeWidgetsModel.append(entry);

        redactorMode.topZ += 1;
        redactorMode.selectedId = newId;
        host.targetSelectedWidgetId = newId;
        WidgetSync.addWidget(redactorWindow.safeMonitorName, newId, String(src.wType), nx, ny, w, h, Number(src.wOpacity), String(src.wImagePath || ""), Number(src.wRotation) || 0, String(src.wVariant || ""));
        // Copy every custom setting (wLiquid, wBlur, colors, ...) across.
        for (let k in src) {
            if (WidgetRegistry.standardKeys.includes(k)) continue;
            WidgetSync.setProperty(redactorWindow.safeMonitorName, newId, k, src[k]);
        }
        WidgetSync.bringToFront(redactorWindow.safeMonitorName, newId);
        redactorMode.updateToolbarObscured();
    }

    function removeAllWidgets() {
        redactorMode.selectedId = "";
        host.targetSelectedWidgetId = "";
        activeWidgetsModel.clear();
        WidgetSync.clearWidgets(redactorWindow.safeMonitorName);
        redactorMode.updateToolbarObscured();
    }

    function updateToolbarObscured() {
        if (!activeWidgetsModel || activeWidgetsModel.count === 0) {
            toolbarObscured = false;
            return;
        }

        let margin = s(50);
        let tbW = toolbar.width;
        let tbH = toolbar.height;
        let tbX = (redactorMode.width - tbW) / 2;
        let tbY = toolbar.y;

        let zX1 = tbX - margin;
        let zX2 = tbX + tbW + margin;
        let zY1 = tbY - margin;
        let zY2 = redactorMode.height;

        let obscured = false;
        let repCount = widgetRepeater.count;

        if (repCount > 0) {
            for (let i = 0; i < repCount; i++) {
                let proxy = widgetRepeater.itemAt(i);
                if (!proxy) continue;

                let isSel = (redactorMode.selectedId === proxy.wId);
                let gap = isSel ? s(20) : 0;
                let chromeH = isSel ? s(90) : 0;

                let wX1 = proxy.x - gap;
                let wY1 = proxy.y - gap;
                let wX2 = proxy.x + proxy.width + gap;
                let wY2 = proxy.y + proxy.height + gap + chromeH;

                if (wX1 < zX2 && wX2 > zX1 && wY1 < zY2 && wY2 > zY1) {
                    obscured = true;
                    break;
                }
            }
        } else {
            for (let i = 0; i < activeWidgetsModel.count; i++) {
                let item = activeWidgetsModel.get(i);
                if (!item) continue;
                let rot = (item.wRotation !== undefined && !isNaN(item.wRotation)) ? Math.abs(Math.round(item.wRotation)) : 0;
                let bw = (rot % 180 === 0) ? item.wWidth : item.wHeight;
                let bh = (rot % 180 === 0) ? item.wHeight : item.wWidth;
                let isSel = (redactorMode.selectedId === item.wId);
                let gap = isSel ? s(20) : 0;
                let chromeH = isSel ? s(90) : 0;

                let wX1 = item.wX - gap;
                let wY1 = item.wY - gap;
                let wX2 = item.wX + bw + gap;
                let wY2 = item.wY + bh + gap + chromeH;

                if (wX1 < zX2 && wX2 > zX1 && wY1 < zY2 && wY2 > zY1) {
                    obscured = true;
                    break;
                }
            }
        }
        toolbarObscured = obscured;
    }

    function proxyFor(widgetId) {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let p = widgetRepeater.itemAt(i);
            if (p && String(p.wId) === String(widgetId)) return p;
        }
        return null;
    }

    Timer {
        id: nudgeTimer
        interval: 600
        repeat: false
        onTriggered: redactorMode.finishNudge()
    }

    function finishNudge() {
        nudgeTimer.stop();
        let proxy = proxyFor(nudgeTargetId);
        nudgeTargetId = "";
        if (proxy) proxy.finalizeSync();
        else geometry.clearOverlay();
    }

    function nudgeSelected(dx, dy, large) {
        let proxy = proxyFor(selectedId);
        if (!proxy) return;
        if (nudgeTargetId !== "" && nudgeTargetId !== String(proxy.wId)) finishNudge();

        let x = proxy.x;
        let y = proxy.y;
        let step = large ? 10 : 1;
        if (gridEnabled) {
            let gridStep = s(20);
            step = gridStep * (large ? 5 : 1);
            x = Math.round(x / gridStep) * gridStep;
            y = Math.round(y / gridStep) * gridStep;
        }
        let clampedNudge = geometry.clampBounds(proxy, x + dx * step, y + dy * step, proxy.width, proxy.height);
        x = clampedNudge.x;
        y = clampedNudge.y;

        activeWidgetsModel.setProperty(proxy.wIndex, "wX", x);
        activeWidgetsModel.setProperty(proxy.wIndex, "wY", y);
        proxy.triggerSync();
        geometry.presentOverlay(proxy, { l: x, t: y, r: x + proxy.width, b: y + proxy.height }, null);
        nudgeTargetId = String(proxy.wId);
        nudgeTimer.restart();
    }

    function snapAllWidgetsToGrid() {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let proxy = widgetRepeater.itemAt(i);
            if (!proxy || !proxy.preview || proxy.preview.status !== Loader.Ready) continue;

            let row = activeWidgetsModel.get(i);
            if (!row) continue;
            let res = geometry.snapBoxToGrid(proxy.preview.item, row.wX, row.wY, row.wWidth, row.wHeight);

            if (res.x !== row.wX || res.y !== row.wY || res.w !== row.wWidth || res.h !== row.wHeight) {
                activeWidgetsModel.setProperty(i, "wX", res.x);
                activeWidgetsModel.setProperty(i, "wY", res.y);
                activeWidgetsModel.setProperty(i, "wWidth", res.w);
                activeWidgetsModel.setProperty(i, "wHeight", res.h);
                proxy.finalizeSync();
            }
        }
    }

    function openImagePicker(targetIdx, targetId, curImg, isRound, widgetType) {
        imagePickerLoader.active = true;
        let trigger = () => {
            if (imagePickerLoader.item) {
                imagePickerLoader.item.targetWidgetIndex = targetIdx;
                imagePickerLoader.item.targetWidgetId = String(targetId);
                imagePickerLoader.item.targetWidgetType = widgetType || "image";
                imagePickerLoader.item.openPicker(curImg, isRound);
            }
        };
        if (imagePickerLoader.status === Loader.Ready) {
            trigger();
        } else {
            let conn = function() {
                if (imagePickerLoader.status === Loader.Ready) {
                    imagePickerLoader.statusChanged.disconnect(conn);
                    trigger();
                }
            };
            imagePickerLoader.statusChanged.connect(conn);
        }
    }

    function addWidget(typeKey, customX, customY) {
        let t = WidgetRegistry.types[typeKey];
        if (!t) return;
        if (t.requiresFilePicker) {
            openImagePicker(-1, "", "", false, typeKey);
            return;
        }
        let defVariant = WidgetRegistry.defaultVariant(typeKey);
        let def = WidgetRegistry.defaultSize(typeKey, defVariant);
        let defW = def.w;
        let defH = def.h;
        let spawnX = (customX !== undefined) ? customX : Math.max(0, (redactorMode.safeWidth - s(defW)) / 2);
        let spawnY = (customY !== undefined) ? customY : Math.max(0, (redactorMode.safeHeight - s(defH)) / 2);
        let spawnPos = geometry.clampBounds(typeKey, spawnX, spawnY, defW, defH);
        spawnX = spawnPos.x;
        spawnY = spawnPos.y;
        let newId = "w_" + Date.now() + "_" + Math.floor(Math.random() * 1000);

        if (redactorMode.gridEnabled) {
            let snapped = geometry.snapBoxToGrid(null, spawnX, spawnY, defW, defH);
            spawnX = snapped.x;
            spawnY = snapped.y;
            defW = snapped.w;
            defH = snapped.h;
        }

        activeWidgetsModel.append({
            "wType": typeKey,
            "wVariant": defVariant,
            "wX": spawnX,
            "wY": spawnY,
            "wWidth": defW,
            "wHeight": defH,
            "wOpacity": 1.0,
            "wRotation": 0,
            "wImagePath": "",
            "wId": newId
        });

        redactorMode.topZ += 1;
        redactorMode.selectedId = newId;
        host.targetSelectedWidgetId = newId;
        WidgetSync.addWidget(redactorWindow.safeMonitorName, newId, typeKey, spawnX, spawnY, defW, defH, 1.0, "", 0, defVariant);
        WidgetSync.bringToFront(redactorWindow.safeMonitorName, newId);
        redactorMode.updateToolbarObscured();
    }

    property string dragWidgetType: ""
    property real dragScreenX: 0
    property real dragScreenY: 0
    property bool dragOverStage: false
    property real dragSnapX: 0
    property real dragSnapY: 0
    property real dragSnapW: 0
    property real dragSnapH: 0
    readonly property bool isPickerDragging: dragWidgetType !== ""

    function pickerStageCoords(sx, sy) {
        let localPt = redactorMode.mapToItem(workspaceArea, sx, sy);
        let t = WidgetRegistry.types[dragWidgetType];
        let defVar = t ? WidgetRegistry.defaultVariant(dragWidgetType) : "default";
        let def = WidgetRegistry.defaultSize(dragWidgetType, defVar);
        let pos = geometry.clampBounds(dragWidgetType, localPt.x - def.w / 2, localPt.y - def.h / 2, def.w, def.h);
        return { x: pos.x, y: pos.y, w: def.w, h: def.h };
    }

    function beginPickerDrag(typeKey, sx, sy) {
        dragWidgetType = typeKey;
        updatePickerDrag(sx, sy);
    }

    function updatePickerDrag(sx, sy) {
        dragScreenX = sx;
        dragScreenY = sy;
        if (dragWidgetType === "") return;
        if (sy < toolbar.y) {
            let box = pickerStageCoords(sx, sy);
            let snap = geometry.calculateSnap({ wType: dragWidgetType, width: box.w, height: box.h }, box.x, box.y, false);
            geometry.presentOverlay(null, snap.box, snap);
            dragOverStage = true;
            dragSnapX = snap.x;
            dragSnapY = snap.y;
            dragSnapW = box.w;
            dragSnapH = box.h;
        } else {
            dragOverStage = false;
            geometry.clearOverlay();
        }
    }

    function endPickerDrag(sx, sy) {
        let wType = dragWidgetType;
        dragWidgetType = "";
        dragOverStage = false;
        if (wType !== "" && sy < toolbar.y) {
            let localPt = redactorMode.mapToItem(workspaceArea, sx, sy);
            let defVar = WidgetRegistry.defaultVariant(wType);
            let def = WidgetRegistry.defaultSize(wType, defVar);
            let pos = geometry.clampBounds(wType, localPt.x - def.w / 2, localPt.y - def.h / 2, def.w, def.h);
            let snapped = geometry.calculateSnap({ wType: wType, width: def.w, height: def.h }, pos.x, pos.y, false);
            geometry.clearOverlay();
            addWidget(wType, snapped.x, snapped.y);
        } else {
            geometry.clearOverlay();
        }
    }

    function cancelPickerDrag() {
        dragWidgetType = "";
        dragOverStage = false;
        geometry.clearOverlay();
    }

    function setWidgetProperty(propName, val, targetId) {
        let tid = targetId || redactorMode.selectedId;
        if (!tid) return;
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let row = activeWidgetsModel.get(i);
            if (String(row.wId) === String(tid)) {
                activeWidgetsModel.setProperty(i, propName, val);
                let proxy = widgetRepeater.itemAt(i);
                if (proxy) {
                    if (proxy.preview && proxy.preview.item) {
                        try {
                            if (proxy.preview.item[propName] !== undefined) {
                                proxy.preview.item[propName] = val;
                            }
                        } catch (e) {}
                    }
                    if (typeof WidgetSync !== "undefined") {
                        if (typeof WidgetSync.setProperty === "function") {
                            WidgetSync.setProperty(redactorWindow.safeMonitorName, String(tid), propName, val);
                        } else if (typeof WidgetSync.setWidgetProperty === "function") {
                            WidgetSync.setWidgetProperty(redactorWindow.safeMonitorName, String(tid), propName, val);
                        } else if (typeof WidgetSync.setCustomProperty === "function") {
                            WidgetSync.setCustomProperty(redactorWindow.safeMonitorName, String(tid), propName, val);
                        }
                    }
                    proxy.finalizeSync();
                }
                break;
            }
        }
    }

    function updateWidgetProperty(target, propName, val) {
        let tid = (target && (target.wId || target.id)) ? (target.wId || target.id) : redactorMode.selectedId;
        setWidgetProperty(propName, val, tid);
    }

    readonly property bool canUndo: historyStore ? historyStore.canUndo : false
    readonly property bool canRedo: historyStore ? historyStore.canRedo : false

    function resetHistory() {
        historyStore.resetHistory();
    }

    function commitHistory() {
        historyStore.commitHistory();
    }

    function undo() {
        historyStore.undo();
    }

    function redo() {
        historyStore.redo();
    }

    Timer {
        id: historyTimer
        interval: 400
        repeat: false
        onTriggered: redactorMode.commitHistory()
    }

    Connections {
        target: activeWidgetsModel
        function onCountChanged() { historyTimer.restart(); }
    }

    function saveConfig() {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let proxy = widgetRepeater.itemAt(i);
            if (proxy) proxy.finalizeSync();
        }
    }

    function save() {
        saveConfig();
    }

    // ── Saved Styles (WidgetPicker Style tab) ──
    // Snapshot of the live editor layout as plain JSON objects so a style
    // file can store widgets + theme and be re-applied later.
    function currentStyleWidgets() {
        saveConfig();
        let out = [];
        for (let i = 0; i < activeWidgetsModel.count; i++) {
            let row = activeWidgetsModel.get(i);
            if (!row) continue;
            let entry = {};
            for (let key in row) {
                entry[key] = row[key];
            }
            out.push(entry);
        }
        return out;
    }

    function applyStyleWidgets(widgetsList) {
        let list = Array.isArray(widgetsList) ? widgetsList : [];
        let mon = redactorWindow.safeMonitorName;
        if (!mon) return;
        // Force the next loadLayoutFromText() to rebuild even if the style
        // JSON matches what was loaded last (dedup guard would skip it).
        redactorMode._lastLayoutText = "__style_apply_" + Date.now() + "_" + Math.floor(Math.random() * 100000);
        Quickshell.execDetached(["bash", "-c",
            "mkdir -p \"$1\" && printf '%s' \"$2\" > \"$1/layout.json\"",
            "_", Caching.getStateDir("widgets/" + mon), JSON.stringify(list)]);
        if (list.length > 0) {
            WidgetSync.applyPreset(mon, list, true);
        } else {
            WidgetSync.clearWidgets(mon);
            redactorMode.loadLayoutFromText("[]");
        }
    }

    function handleAdditionalAction(action, itemIndex, itemId, proxy, extraArg) {
        if (action === "fillScreen") {
            let item = (itemIndex >= 0 && itemIndex < activeWidgetsModel.count) ? activeWidgetsModel.get(itemIndex) : null;
            if (!item) return;
            // Clamp to the face constraints the desktop host enforces, so
            // the filled size in the redactor matches the desktop size.
            let fitW = redactorMode.safeWidth;
            let fitH = redactorMode.safeHeight;
            if (proxy && proxy.preview && proxy.preview.item) {
                let clamped = geometry.clampResize(proxy.preview.item, fitW, fitH, 0, 0, true);
                fitW = clamped.w;
                fitH = clamped.h;
            }
            activeWidgetsModel.setProperty(itemIndex, "wX", 0);
            activeWidgetsModel.setProperty(itemIndex, "wY", 0);
            activeWidgetsModel.setProperty(itemIndex, "wWidth", fitW);
            activeWidgetsModel.setProperty(itemIndex, "wHeight", fitH);
            activeWidgetsModel.setProperty(itemIndex, "wRotation", 0);
            proxy.finalizeSync();
        } else if (action === "pickImage") {
            let row = (itemIndex >= 0 && itemIndex < activeWidgetsModel.count) ? activeWidgetsModel.get(itemIndex) : null;
            let curImg = row ? (row.wImagePath || "") : "";
            openImagePicker(itemIndex, itemId, curImg, proxy.wVariant === "round", proxy.wType);
        } else if (action === "stretchWidth") {
            let item = (itemIndex >= 0 && itemIndex < activeWidgetsModel.count) ? activeWidgetsModel.get(itemIndex) : null;
            if (!item) return;

            let rot = Math.abs(Math.round(proxy.wRotation || 0)) % 360;
            let targetW = (rot % 180 === 0) ? redactorMode.safeWidth : redactorMode.safeHeight;
            let clampedW = targetW;
            let clampedH = item.wHeight;
            if (proxy.preview && proxy.preview.item) {
                let clamped = geometry.clampResize(proxy.preview.item, targetW, item.wHeight, 1, 0, false);
                clampedW = clamped.w;
                clampedH = clamped.h;
            }
            if (rot % 180 === 0) {
                activeWidgetsModel.setProperty(itemIndex, "wX", 0);
            } else {
                activeWidgetsModel.setProperty(itemIndex, "wY", 0);
            }
            activeWidgetsModel.setProperty(itemIndex, "wWidth", clampedW);
            activeWidgetsModel.setProperty(itemIndex, "wHeight", clampedH);
            proxy.finalizeSync();
        } else if (extraArg !== undefined) {
            setWidgetProperty(action, extraArg, itemId);
        }
    }

    function resolveThemeColor(colorName) {
        if (colorName === "mauve") return ThemeBackend.mauve;
        if (colorName === "surface0") return ThemeBackend.surface0;
        if (colorName === "surface1") return ThemeBackend.surface1;
        if (colorName === "crust") return ThemeBackend.crust;
        if (colorName === "base") return ThemeBackend.base;
        if (colorName === "red") return ThemeBackend.red;
        return ThemeBackend.text;
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.55 * redactorMode.stageProgress)
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        // Deselect on press (not click): click is a composed event that
        // also reaches this background when pressing pill buttons or sheet
        // controls, which would instantly deselect the widget (and close
        // its settings sheet). A press goes only to the topmost accepting
        // MouseArea, so presses on widgets/buttons/sheet never reach here.
        onPressed: {
            redactorMode.selectedId = "";
            host.targetSelectedWidgetId = "";
        }
    }

    // Keep stage geometry steady (no zoom-in/zoom-out jump) and use a crisp
    // pure-opacity crossfade when opening/closing the redactor.
    property real stageProgress: 1.0
    property real stageFade: 0.0
    readonly property real stageScale: 0.80
    // While a widget is selected or its settings sheet is open, the whole
    // workspace lifts above the stage bar/dock previews (z:55), so the
    // pill/handles/sheet are never covered by the navbar or dock when
    // they sit at the card's top/bottom edges.
    readonly property bool anyEditorChromeVisible: {
        for (let i = 0; i < widgetRepeater.count; i++) {
            let p = widgetRepeater.itemAt(i);
            if (p && (p.sheetOpen || p.isSelected)) return true;
        }
        return false;
    }
    property bool stageEntered: false
    property bool stageExiting: false
    property bool _layoutDirty: true
    property string _lastLayoutText: ""
    property var _exitCallback: null
    readonly property bool stageAnimating: stageEnterAnim.running || stageExitAnim.running

    readonly property string _screenName: (redactorWindow && redactorWindow.screen && redactorWindow.screen.name) ? redactorWindow.screen.name : ""
    readonly property string bgSnapshotPath: Caching.getCacheDir("wallpaper") + (_screenName !== "" ? ("/current_wallpaper_" + _screenName + ".png") : "/current_wallpaper.png")
    readonly property string bgSnapshotUrl: "file://" + bgSnapshotPath

    readonly property var liveEngine: _screenName !== "" ? (Wallpaper.engines[_screenName] || null) : null
    Binding {
        target: redactorMode.liveEngine
        property: "livePaused"
        value: redactorMode.redactorWindow ? (redactorMode.redactorWindow.visible === true && redactorMode.stageFade > 0.95 && !redactorMode.stageExiting) : false
        when: redactorMode.liveEngine !== null
    }

    function prepareForOpen() {
        enterFallbackTimer.stop();
        enterSettleTimer.stop();
        stageExitAnim.stop();
        stageEnterAnim.stop();
        redactorMode.stageExiting = false;
        redactorMode.stageEntered = false;
        redactorMode.stageProgress = 1.0;
        redactorMode.stageFade = 0.0;
        if (!redactorMode.isReady || redactorMode._layoutDirty) {
            redactorMode._layoutDirty = false;
            redactorMode.reloadLayout();
        }
        enterFallbackTimer.restart();
        redactorMode.tryBeginEnter();
    }

    function allPreviewsSettled() {
        if (!redactorMode.isReady) return false;
        if (stageFrameImg.status === Image.Loading || stageBgImg.status === Image.Loading) return false;
        if (barPreviewLoader.status === Loader.Loading || dockPreviewLoader.status === Loader.Loading) return false;
        for (let i = 0; i < widgetRepeater.count; i++) {
            let p = widgetRepeater.itemAt(i);
            if (p && p.preview && p.preview.status === Loader.Loading) return false;
        }
        return true;
    }

    function beginEnterNow() {
        if (!redactorWindow || !redactorWindow.visible) return;
        if (redactorMode.stageEntered || redactorMode.stageExiting) return;
        enterFallbackTimer.stop();
        enterSettleTimer.stop();
        redactorMode.stageProgress = 1.0;
        redactorMode.stageEntered = true;
        WidgetSync.setRedactMode(redactorWindow.safeMonitorName, true);
        stageEnterAnim.restart();
    }

    function tryBeginEnter() {
        if (!redactorWindow || !redactorWindow.visible) return;
        if (redactorMode.stageEntered || redactorMode.stageExiting) return;
        if (redactorMode.allPreviewsSettled()) {
            enterSettleTimer.restart();
        }
    }

    function startExit(onDone) {
        if (redactorMode.stageExiting) return;
        redactorMode.stageExiting = true;
        redactorMode._exitCallback = onDone || null;
        enterFallbackTimer.stop();
        enterSettleTimer.stop();
        stageEnterAnim.stop();
        if (!redactorMode.stageEntered || redactorMode.stageFade <= 0.01) {
            redactorMode.stageEntered = false;
            redactorMode.stageFade = 0.0;
            redactorMode.stageExiting = false;
            let cb = redactorMode._exitCallback;
            redactorMode._exitCallback = null;
            if (cb) cb();
            return;
        }
        stageExitAnim.from = redactorMode.stageFade;
        stageExitAnim.restart();
    }

    NumberAnimation {
        id: stageEnterAnim
        target: redactorMode
        property: "stageFade"
        from: 0.0
        to: 1.0
        duration: 110
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: stageExitAnim
        target: redactorMode
        property: "stageFade"
        to: 0.0
        duration: 90
        easing.type: Easing.InCubic
        onFinished: {
            redactorMode.stageEntered = false;
            redactorMode.stageExiting = false;
            let cb = redactorMode._exitCallback;
            redactorMode._exitCallback = null;
            if (cb) cb();
        }
    }

    Timer {
        id: enterSettleTimer
        interval: 16
        repeat: false
        onTriggered: redactorMode.beginEnterNow()
    }

    Timer {
        id: enterFallbackTimer
        interval: 140
        repeat: false
        onTriggered: redactorMode.beginEnterNow()
    }

    // Pre-baked 1/8-res blurred wallpaper backdrop behind the scaled desktop card
    Rectangle {
        anchors.fill: parent
        color: ThemeBackend.crust
        opacity: redactorMode.stageFade
        z: -10

        Image {
            id: stageBgImg
            anchors.fill: parent
            visible: false
            source: redactorMode.bgSnapshotUrl
            sourceSize: Qt.size(Math.max(1, Math.round(redactorMode.width / 8)), Math.max(1, Math.round(redactorMode.height / 8)))
            fillMode: Image.PreserveAspectCrop
            asynchronous: false
            cache: true
            onStatusChanged: if (status !== Image.Loading) redactorMode.tryBeginEnter()
        }

        Item {
            id: stageBgBlurWrap
            anchors.fill: parent
            layer.enabled: redactorWindow.visible
            layer.smooth: true

            MultiEffect {
                anchors.fill: parent
                source: stageBgImg
                visible: redactorWindow.visible && stageBgImg.status === Image.Ready
                blurEnabled: true
                blur: 1.0
                blurMax: 24
                saturation: -0.15
                autoPaddingEnabled: false
            }

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.44)
            }
        }
    }

    // Scaled desktop card (like iNiS/iRiS Edit Stage)
    Item {
        id: desktopStage

        // Stage glass capture: while editing, every WallpaperBlur inside the
        // card (widget previews, face-internal surfaces, bar/dock previews)
        // must sample the stage's snapshot wallpaper in stage coordinates,
        // the same image the card itself shows. Without this they capture
        // the live wallpaper engine at real screen coordinates, which is
        // offset/scaled wrong inside the scaled card. WallpaperBlur picks
        // this up through glassScreen/glassSpace ancestor inheritance; after
        // Done the desktop windows go back to the live engine scene.
        readonly property var glassScreen: redactorMode.redactorWindow ? redactorMode.redactorWindow.screen : null
        readonly property Item glassSpace: stageClipContainer
        // Inside the redactor the stage is a still wallpaper, so its glass
        // must sample the still PNG too; following the live engine here made
        // cards shimmer against a frozen background (and kept grab work alive
        // while editing). Other snapshot surfaces (lock, notifications) keep
        // the live default.
        readonly property bool glassLiveSnapshot: false

        width: redactorMode.width
        height: redactorMode.height
        scale: redactorMode.stageScale
        transformOrigin: Item.Top
        y: s(10)
        opacity: redactorMode.stageEntered ? redactorMode.stageFade : 0.0
        visible: redactorWindow.visible

        Rectangle {
            id: stageCardMask
            anchors.fill: parent
            radius: s(22) * redactorMode.stageProgress
            color: "black"
            visible: false
            layer.enabled: redactorWindow.visible
            layer.smooth: true
        }

        Item {
            id: stageClipContainer
            anchors.fill: parent
            layer.enabled: redactorWindow.visible
            layer.smooth: true
            layer.mipmap: redactorMode.stageAnimating
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: stageCardMask
            }

            // Desktop frame & wallpaper inside the card
            Rectangle {
                id: stageFrame
                anchors.fill: parent
                color: ThemeBackend.base

                // Still wallpaper: decode once, no per-frame reload. The
                // previous double-buffered live frame pipeline caused visible
                // flicker/judder in the stage and cards while editing.
                Image {
                    id: stageFrameImg
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: redactorMode.bgSnapshotUrl
                    sourceSize: Qt.size(Math.max(1, redactorMode.width), Math.max(1, redactorMode.height))
                    asynchronous: false
                    cache: true
                    onStatusChanged: if (status !== Image.Loading) redactorMode.tryBeginEnter()
                }
            }

            RedactorSnapOverlay {
                z: 50
                guideLines: geometry.guideLines
                measureLines: geometry.measureLines
            }

            // Real TopBar / SideBar + Dock live preview inside desktopStage (loaded asynchronously off main thread)
            Item {
                id: stageShellChromePreview
                anchors.fill: parent
                // Match live desktop layering (bar & dock sit above bottom
                // desktop widgets like the audio visualizer), while dropping
                // below workspaceArea whenever a settings sheet is open or a
                // chrome-overlapping widget (e.g. visualizer) is selected.
                z: (redactorMode.openSheetCount > 0 || redactorMode.selectedAllowsChromeOverlap) ? 55 : 65
                enabled: false

                Loader {
                    id: barPreviewLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: redactorMode.isReady || redactorWindow.visible
                    onLoaded: redactorMode.tryBeginEnter()
                    sourceComponent: StageBarPreview {
                        hostScreen: redactorWindow.screen
                    }
                }

                // Real dock live preview (pinned + running apps, position, style)
                Loader {
                    id: dockPreviewLoader
                    anchors.fill: parent
                    asynchronous: true
                    active: redactorMode.isReady || redactorWindow.visible
                    onLoaded: redactorMode.tryBeginEnter()
                    sourceComponent: StageDockPreview {}
                }
            }

            Item {
                id: workspaceArea
                readonly property var owner: redactorMode
                anchors.fill: parent
                // Always above the bar/dock previews (z:55) while editing.
                // The conditional lift via anyEditorChromeVisible proved
                // unreliable (its JS-loop binding did not re-evaluate when
                // a settings sheet opened), leaving the sheet covered by
                // the dock/bar previews at the card's top/bottom edges.
                // Previews stay visible as backdrop context; widgets and
                // editing chrome simply draw over them at overlaps.
                z: 60

                Loader {
                    anchors.fill: parent
                    active: redactorMode.gridEnabled
                    sourceComponent: ShaderEffect {
                        id: gridShader
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real stepSize: s(20)
                        property real lineWidth: 1.0
                        property color lineColor: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1)

                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/grid_pattern.frag.qsb"
                    }
                }

                RedactorLiquidLayer {
                    id: stageLiquidLayer
                    anchors.fill: parent
                    z: -1
                    repeater: widgetRepeater
                    selectedId: redactorMode.selectedId
                    active: redactorWindow.visible && !ThemeBackend.brutalUi
                }

                Repeater {
                    id: widgetRepeater
                    model: redactorMode.activeWidgetsModel
                    delegate: WidgetProxy {}
                    onCountChanged: stageLiquidLayer.markDirty(0)
                }

                // Snapped drop-preview directly on the desktop stage (iRiS style)
                Rectangle {
                    id: stageDropPreview
                    visible: redactorMode.isPickerDragging && redactorMode.dragOverStage
                    x: redactorMode.dragSnapX
                    y: redactorMode.dragSnapY
                    width: redactorMode.dragSnapW
                    height: redactorMode.dragSnapH
                    z: 45
                    radius: s(20)
                    color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.72)
                    border.width: 2
                    border.color: ThemeBackend.blue

                    readonly property var tInfo: redactorMode.dragWidgetType !== "" ? WidgetRegistry.types[redactorMode.dragWidgetType] : null

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: s(6)
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: s(30)
                            color: ThemeBackend.blue
                            text: (stageDropPreview.tInfo && stageDropPreview.tInfo.icon) ? stageDropPreview.tInfo.icon : "󰀻"
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(13)
                            font.bold: true
                            color: ThemeBackend.text
                            text: (stageDropPreview.tInfo && stageDropPreview.tInfo.name) ? stageDropPreview.tInfo.name : redactorMode.dragWidgetType
                        }
                    }
                }
            }
        }

        // Crisp hairline border around the scaled desktop card
        Rectangle {
            id: stageBorderRing
            anchors.fill: parent
            radius: s(22) * redactorMode.stageProgress
            color: "transparent"
            border.width: Math.max(1.5, s(2))
            border.color: Qt.rgba(1, 1, 1, 0.22)
            opacity: redactorMode.stageProgress
            antialiasing: true
            z: 100
        }
    }

    RedactorEmptyState {
        anchors.centerIn: desktopStage
        visible: redactorMode.stageEntered && redactorMode.isReady && (redactorMode.activeWidgetsModel ? redactorMode.activeWidgetsModel.count === 0 : true)
        opacity: redactorMode.stageProgress
    }

    FileView {
        id: layoutFile
        path: (Caching.getStateDir && redactorWindow.safeMonitorName) ? (Caching.getStateDir("widgets/" + redactorWindow.safeMonitorName) + "/layout.json") : ""
        watchChanges: false
        onLoaded: redactorMode.loadLayoutFromText(text())
        onLoadFailed: redactorMode.loadLayoutFromText("[]")
    }

    function loadLayoutFromText(content) {
        let trimmed = (content || "").trim();
        if (redactorMode.isReady && trimmed === redactorMode._lastLayoutText) {
            redactorMode.updateToolbarObscured();
            Qt.callLater(() => redactorMode.tryBeginEnter());
            return;
        }
        redactorMode._lastLayoutText = trimmed;
        activeWidgetsModel.clear();
        redactorMode.isInitializing = true;
        if (trimmed !== "" && trimmed !== "[]") {
            try {
                let data = JSON.parse(trimmed);
                redactorMode.topZ = data.length + 10;
                for (let i = 0; i < data.length; i++) {
                    let item = data[i];
                    let type = item.wType || item.type || "time";
                    let variant = item.wVariant || item.variant || WidgetRegistry.defaultVariant(type);
                    let sVal = item.wScale !== undefined ? parseFloat(item.wScale) : 1.0;
                    let defSize = WidgetRegistry.defaultSize(type, variant);
                    let defW = defSize.w;
                    let defH = defSize.h;
                    let w = item.wWidth !== undefined ? parseFloat(item.wWidth) : defW * sVal;
                    let h = item.wHeight !== undefined ? parseFloat(item.wHeight) : defH * sVal;
                    let op = item.wOpacity !== undefined ? parseFloat(item.wOpacity) : 1.0;
                    let rot = (item.wRotation !== undefined) ? parseFloat(item.wRotation) : (item.rotation !== undefined ? parseFloat(item.rotation) : 0);
                    if (isNaN(rot)) rot = 0;
                    rot = ((Math.round(rot) % 360) + 360) % 360;
                    let imgPath = item.wImagePath || item.imagePath || item.path || "";

                    let entry = {
                        wType: type,
                        wVariant: variant,
                        wX: item.wX !== undefined ? parseFloat(item.wX) : 100,
                        wY: item.wY !== undefined ? parseFloat(item.wY) : 100,
                        wWidth: w,
                        wHeight: h,
                        wOpacity: op,
                        wRotation: rot,
                        wImagePath: imgPath,
                        wId: String(item.wId || item.id || ("w_" + Date.now() + "_" + i))
                    };

                    for (let key in item) {
                        if (entry[key] === undefined && !WidgetRegistry.standardKeys.includes(key)) {
                            entry[key] = item[key];
                        }
                    }

                    activeWidgetsModel.append(entry);
                }
            } catch (e) {}
        }
        redactorMode.isReady = true;
        redactorMode._layoutDirty = false;
        redactorMode.updateToolbarObscured();
        initTimer.resetHistoryOnTrigger = true;
        initTimer.interval = 220;
        initTimer.restart();
        Qt.callLater(() => redactorMode.tryBeginEnter());
    }

    Timer {
        id: initTimer
        interval: 220
        repeat: false
        // True only for a fresh layout load (start a new history stack).
        // Undo/redo restores set this false: they reuse this timer just to
        // clear isInitializing after the rebuild, and must NOT wipe the
        // stack — resetting there made Ctrl+Z work exactly once.
        property bool resetHistoryOnTrigger: true
        onTriggered: {
            redactorMode.isInitializing = false;
            if (resetHistoryOnTrigger) redactorMode.resetHistory();
        }
    }

    function reloadLayout() {
        layoutFile.reload();
    }

    Connections {
        target: redactorWindow
        function onSafeMonitorNameChanged() {
            redactorMode._layoutDirty = true;
            redactorMode.reloadLayout();
        }
    }

    Component.onCompleted: {
        let envData = Quickshell.env("QS_WIDGET_DATA") || Quickshell.env("QS_LAYOUT_DATA") || Quickshell.env("QS_LAYOUT_JSON");
        if (envData && envData.trim() !== "") {
            redactorMode.loadLayoutFromText(envData);
        }
        if (redactorWindow && redactorWindow.visible) {
            redactorMode.prepareForOpen();
        }
    }

    RedactorToolbar {
        id: toolbar
        redactor: redactorMode
        host: redactorMode.host
        redactorWindow: redactorMode.redactorWindow
    }

    RedactorImagePicker {
        id: imagePickerLoader
        host: redactorMode.host
        redactorMode: redactorMode
        redactorWindow: redactorMode.redactorWindow
    }

    // Floating drag ghost when dragging a widget from the bottom picker onto the desktop stage
    Rectangle {
        id: dragGhost
        visible: redactorMode.isPickerDragging && !redactorMode.dragOverStage
        z: 300000
        readonly property var tInfo: redactorMode.dragWidgetType !== "" ? WidgetRegistry.types[redactorMode.dragWidgetType] : null
        readonly property var defSz: redactorMode.dragWidgetType !== "" ? WidgetRegistry.defaultSize(redactorMode.dragWidgetType, WidgetRegistry.defaultVariant(redactorMode.dragWidgetType)) : ({ w: 200, h: 120 })
        width: Math.max(s(120), defSz.w * redactorMode.stageScale)
        height: Math.max(s(80), defSz.h * redactorMode.stageScale)
        x: redactorMode.dragScreenX - width / 2
        y: redactorMode.dragScreenY - height / 2
        radius: s(18)
        color: Qt.rgba(ThemeBackend.base.r, ThemeBackend.base.g, ThemeBackend.base.b, 0.85)
        border.width: 2
        border.color: ThemeBackend.blue

        ColumnLayout {
            anchors.centerIn: parent
            spacing: s(6)
            Text {
                Layout.alignment: Qt.AlignHCenter
                font.family: ThemeBackend.iconFont
                font.pixelSize: s(28)
                color: ThemeBackend.blue
                text: (dragGhost.tInfo && dragGhost.tInfo.icon) ? dragGhost.tInfo.icon : "󰀻"
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                font.family: ThemeBackend.fontFamily
                font.pixelSize: s(12)
                font.bold: true
                color: ThemeBackend.text
                text: (dragGhost.tInfo && dragGhost.tInfo.name) ? dragGhost.tInfo.name : redactorMode.dragWidgetType
            }
        }
    }
}
