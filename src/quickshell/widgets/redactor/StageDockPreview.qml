import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import "../../"

// Live dock preview used inside the redactor desktop card.
// Mirrors the real DockContainer geometry/style from Config.rawSettings.dock
// (real pinned + running apps, iconsOnly, tint, launcher, divider, position).
Item {
    id: root
    anchors.fill: parent
    enabled: false

    property int configRevision: 0
    property int windowRevision: 0

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onRawSettingsChanged() { root.configRevision++; }
    }

    Connections {
        target: typeof WindowTracker !== "undefined" ? WindowTracker : null
        function onUpdated() { root.windowRevision++; }
    }

    function s(val) { return Math.round(Scaler.s(val)); }

    function boolVal(v, def) {
        if (v === undefined || v === null) return def;
        if (typeof v === "boolean") return v;
        if (typeof v === "string") return v.toLowerCase() === "true" || v === "1";
        return Boolean(v);
    }

    readonly property var rawDock: {
        let _ = configRevision;
        return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.dock) ? Config.rawSettings.dock : ({});
    }

    readonly property var rawBar: {
        let _ = configRevision;
        return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : ({});
    }

    readonly property bool dockEnabled: boolVal(rawDock.enabled, true)
    readonly property string dockPos: rawDock.position !== undefined ? String(rawDock.position) : "bottom"
    readonly property bool isVertical: dockPos === "left" || dockPos === "right"
    readonly property bool dockFloat: boolVal(rawDock.floating, false)
    readonly property bool dockBg: boolVal(rawDock.background, true)
    readonly property bool iconsOnly: boolVal(rawDock.iconsOnly, false)
    readonly property bool tintIcons: boolVal(rawDock.tintAppIcons, boolVal(rawDock.monochromeIcons, false))
    readonly property bool showLauncher: boolVal(rawDock.showLauncherButton, true)
    readonly property bool showRunning: boolVal(rawDock.showRunningApps, true)
    readonly property bool showIndicators: boolVal(rawDock.showRunningIndicators, true)
    readonly property real rawElementSize: {
        let v = Number(rawDock.elementSize);
        return (isNaN(v) || v < 8) ? 44 : v;
    }
    readonly property real spacing: s(8)
    readonly property real padLength: s(20)
    readonly property real padThickness: s(16)

    // Same-side-as-bar offset, matching DockWindowState.
    readonly property string barPos: rawBar.position !== undefined ? String(rawBar.position) : "top"
    readonly property bool barVisible: {
        if (rawBar.enabled === false) return false;
        let eng = rawBar.engine ? String(rawBar.engine) : "";
        if (eng === "waybar" || eng === "iris") return false;
        return rawBar.autohide !== true;
    }
    readonly property bool barSolid: {
        let st = rawBar.style !== undefined ? String(rawBar.style) : "";
        if (st !== "") return st === "solid" || st === "fill";
        return rawBar.floating === false;
    }
    readonly property real barThickness: {
        let v = Number(rawBar.height);
        if (isNaN(v)) v = 40;
        return s(Math.max(28, Math.min(48, v)));
    }
    readonly property real barOffset: {
        if (!barVisible || dockPos !== barPos) return 0;
        return barThickness + (barSolid ? 0 : s(4));
    }

    // ---------------------------------------------------------------------
    // Apps: pinned list from config + running windows from WindowTracker.
    // ---------------------------------------------------------------------

    function iconSource(ic) {
        if (!ic) return "";
        ic = String(ic);
        if (ic.startsWith("file://") || ic.startsWith("image://") || ic.startsWith("http://") || ic.startsWith("https://")) return ic;
        if (ic.startsWith("/")) return "file://" + ic;
        let baseName = ic.replace(/\.(png|svg|xpm|ico)$/i, "");
        if (typeof Quickshell !== "undefined" && typeof Quickshell.iconPath === "function") {
            let resolved = Quickshell.iconPath(ic) || Quickshell.iconPath(baseName);
            if (resolved && resolved.length > 0) return resolved.startsWith("/") ? ("file://" + resolved) : resolved;
        }
        return "image://icon/" + baseName;
    }

    readonly property var pinnedApps: {
        let _ = configRevision;
        let list = rawDock.apps;
        if (!Array.isArray(list)) return [];
        let out = [];
        for (let i = 0; i < list.length; i++) {
            let a = list[i];
            if (!a) continue;
            out.push({
                name: a.name !== undefined ? String(a.name) : "",
                desktop_id: a.desktop_id !== undefined ? String(a.desktop_id) : "",
                icon: a.icon !== undefined ? String(a.icon) : ""
            });
        }
        return out;
    }

    function canonicalOf(id) {
        if (!id) return "";
        if (typeof AppMatcher !== "undefined" && AppMatcher.canonicalId) {
            return AppMatcher.canonicalId(id) || "";
        }
        let v = String(id).toLowerCase();
        return v.endsWith(".desktop") ? v.slice(0, -8) : v;
    }

    readonly property var runningMap: {
        let _ = windowRevision;
        let groups = (typeof WindowTracker !== "undefined" && WindowTracker.groups) ? WindowTracker.groups : ({});
        let out = {};
        for (let gKey in groups) {
            let grp = groups[gKey];
            if (!grp || !grp.windows || grp.windows.length === 0) continue;
            let dId = grp.desktopId ? String(grp.desktopId) : "";
            let rawApp = grp.appId ? String(grp.appId) : "";
            let info = {
                count: grp.count || grp.windows.length,
                hasWindows: true,
                isFocused: Boolean(grp.focused)
            };
            let keys = [];
            if (dId) {
                keys.push(dId, dId.toLowerCase());
                let noExt = dId.toLowerCase().endsWith(".desktop") ? dId.slice(0, -8) : dId;
                keys.push(noExt, noExt + ".desktop");
            }
            if (rawApp) keys.push(rawApp, rawApp.toLowerCase());
            let cid = canonicalOf(dId || rawApp);
            if (cid) keys.push(cid, cid + ".desktop", "app:" + cid);
            for (let k = 0; k < keys.length; k++) out[keys[k]] = info;
        }
        return out;
    }

    function runningInfoFor(desktopId) {
        let raw = String(desktopId || "").trim();
        if (raw === "") return null;
        let lower = raw.toLowerCase();
        let cid = lower.endsWith(".desktop") ? lower.slice(0, -8) : lower;
        let map = runningMap;
        return map[raw] || map[lower] || map[cid] || map[cid + ".desktop"] || map["app:" + cid]
            || map[canonicalOf(desktopId)] || null;
    }

    readonly property var runningApps: {
        let _ = windowRevision;
        let __ = configRevision;
        if (!showRunning) return [];
        let groups = (typeof WindowTracker !== "undefined" && WindowTracker.groups) ? WindowTracker.groups : ({});
        let pinnedSet = {};
        for (let p = 0; p < pinnedApps.length; p++) {
            let item = pinnedApps[p];
            let did = String(item.desktop_id || "").trim();
            if (!did) continue;
            pinnedSet[did] = true;
            let lower = did.toLowerCase();
            pinnedSet[lower] = true;
            let noExt = lower.endsWith(".desktop") ? lower.slice(0, -8) : lower;
            pinnedSet[noExt] = true;
            pinnedSet[noExt + ".desktop"] = true;
            let cid = canonicalOf(did);
            if (cid) {
                pinnedSet[cid] = true;
                pinnedSet[cid + ".desktop"] = true;
            }
            if (typeof AppMatcher !== "undefined" && AppMatcher.resolve) {
                let res = AppMatcher.resolve(did);
                if (res) {
                    pinnedSet[res] = true;
                    pinnedSet[String(res).toLowerCase()] = true;
                    let rcid = canonicalOf(res);
                    if (rcid) {
                        pinnedSet[rcid] = true;
                        pinnedSet[rcid + ".desktop"] = true;
                    }
                }
            }
        }

        let out = [];
        let seen = {};
        for (let gKey in groups) {
            let grp = groups[gKey];
            if (!grp || !grp.windows || grp.windows.length === 0) continue;
            let dId = grp.desktopId ? String(grp.desktopId) : "";
            let rawApp = grp.appId ? String(grp.appId) : "";
            if (!dId && !rawApp) continue;
            let cid = canonicalOf(dId || rawApp) || gKey;
            let isPinned = false;
            if (dId && (pinnedSet[dId] || pinnedSet[dId.toLowerCase()])) isPinned = true;
            if (!isPinned && rawApp && (pinnedSet[rawApp] || pinnedSet[rawApp.toLowerCase()])) isPinned = true;
            if (!isPinned && (pinnedSet[cid] || pinnedSet[cid.toLowerCase()])) isPinned = true;
            if (!isPinned && pinnedSet[gKey]) isPinned = true;
            if (isPinned || seen[cid]) continue;
            seen[cid] = true;

            let ent = null;
            if (typeof AppMatcher !== "undefined") {
                if (dId && AppMatcher.entry) ent = AppMatcher.entry(dId);
                if (!ent && rawApp && AppMatcher.entry && !(AppMatcher.isGenericRuntime && AppMatcher.isGenericRuntime(rawApp))) {
                    ent = AppMatcher.entry(rawApp);
                }
            }
            out.push({
                name: ent ? String(ent.name || "") : (rawApp || "App"),
                desktop_id: dId !== "" ? (dId.endsWith(".desktop") ? dId : (dId + ".desktop")) : (rawApp ? (rawApp + ".desktop") : cid),
                icon: ent ? String(ent.icon || "") : rawApp
            });
        }
        return out;
    }

    readonly property var allApps: {
        let out = [];
        for (let i = 0; i < pinnedApps.length; i++) out.push(pinnedApps[i]);
        for (let i = 0; i < runningApps.length; i++) out.push(runningApps[i]);
        return out;
    }

    readonly property int pinnedCount: pinnedApps.length
    readonly property int totalCount: allApps.length + (showLauncher ? 1 : 0)
    readonly property bool showDivider: showRunning && pinnedCount > 0 && runningApps.length > 0

    readonly property int effectiveElementSize: {
        let count = totalCount;
        if (count <= 0) return rawElementSize;
        let avail = (isVertical ? root.height : root.width) - s(40) - barOffset;
        let needed = count * s(rawElementSize) + Math.max(0, count - 1) * spacing + padLength;
        if (needed > avail) {
            let maxElemPx = (avail - padLength - Math.max(0, count - 1) * spacing) / count;
            return Math.max(20, Math.min(rawElementSize, Math.floor(maxElemPx)));
        }
        return rawElementSize;
    }

    readonly property real itemSize: s(effectiveElementSize)
    readonly property real contentLength: totalCount > 0 ? (totalCount * itemSize + Math.max(0, totalCount - 1) * spacing) : 0
    readonly property real fullLength: contentLength + padLength
    readonly property real fullThickness: itemSize + padThickness
    readonly property real margin: dockFloat ? s(8) : 0
    readonly property real dockX: {
        if (isVertical) {
            if (dockPos === "left") return barOffset + margin;
            return root.width - fullThickness - barOffset - margin;
        }
        return Math.round((root.width - fullLength) / 2);
    }
    readonly property real dockY: {
        if (isVertical) return Math.round((root.height - fullLength) / 2);
        if (dockPos === "top") return barOffset + margin;
        return root.height - fullThickness - barOffset - margin;
    }

    readonly property real cornerRadius: ThemeBackend.borderRadius
    readonly property real attachedCornerRadius: Math.max(0, Math.min(16, fullThickness * 0.5))

    visible: dockEnabled && allApps.length > 0

    // Dock background (real dock draws this through AttachedSurface).
    Rectangle {
        id: dockBackground
        visible: root.dockBg
        x: root.isVertical
            ? (root.dockFloat ? root.dockX : (root.dockPos === "left" ? 0 : root.width - root.fullThickness))
            : 0
        y: root.isVertical
            ? 0
            : (root.dockFloat ? root.dockY : (root.dockPos === "top" ? 0 : root.height - root.fullThickness))
        width: root.isVertical ? root.fullThickness : (root.dockFloat ? root.fullLength : root.width)
        height: root.isVertical ? (root.dockFloat ? root.fullLength : root.height) : root.fullThickness
        radius: root.dockFloat ? root.cornerRadius : 0
        topLeftRadius: {
            if (root.dockFloat) return root.cornerRadius;
            if (root.dockPos === "bottom") return root.attachedCornerRadius;
            if (root.dockPos === "right") return root.attachedCornerRadius;
            return 0;
        }
        topRightRadius: {
            if (root.dockFloat) return root.cornerRadius;
            if (root.dockPos === "bottom") return root.attachedCornerRadius;
            if (root.dockPos === "left") return root.attachedCornerRadius;
            return 0;
        }
        bottomLeftRadius: {
            if (root.dockFloat) return root.cornerRadius;
            if (root.dockPos === "top") return root.attachedCornerRadius;
            if (root.dockPos === "right") return root.attachedCornerRadius;
            return 0;
        }
        bottomRightRadius: {
            if (root.dockFloat) return root.cornerRadius;
            if (root.dockPos === "top") return root.attachedCornerRadius;
            if (root.dockPos === "left") return root.attachedCornerRadius;
            return 0;
        }
        color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
    }

    Grid {
        id: dockGrid
        x: root.dockX + (root.isVertical ? Math.round((root.fullThickness - root.itemSize) / 2) : root.s(10))
        y: root.dockY + (root.isVertical ? root.s(10) : Math.round((root.fullThickness - root.itemSize) / 2))
        columns: root.isVertical ? 1 : Math.max(1, root.totalCount)
        rows: root.isVertical ? Math.max(1, root.totalCount) : 1
        columnSpacing: root.spacing
        rowSpacing: root.spacing

        Repeater {
            model: root.allApps
            delegate: Item {
                id: appTile
                required property var modelData
                width: root.itemSize
                height: root.itemSize

                readonly property var runInfo: root.runningInfoFor(modelData.desktop_id)
                readonly property bool isRunning: runInfo !== null && runInfo.hasWindows
                readonly property int runCount: isRunning ? runInfo.count : 0
                readonly property bool runFocused: isRunning ? runInfo.isFocused : false

                Rectangle {
                    anchors.fill: parent
                    visible: !root.iconsOnly
                    radius: Math.round(root.s(root.effectiveElementSize * 0.28))
                    color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity)
                }

                Image {
                    id: appIcon
                    anchors.fill: parent
                    anchors.margins: root.s(Math.round(root.effectiveElementSize * 0.14))
                    sourceSize: Qt.size(96, 96)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    property bool failedLoad: false
                    visible: source !== "" && status === Image.Ready && !failedLoad && !root.tintIcons
                    source: root.iconSource(modelData.icon)
                    onStatusChanged: {
                        if (status === Image.Error) failedLoad = true;
                    }
                }

                Loader {
                    anchors.fill: appIcon
                    active: root.tintIcons && appIcon.source !== "" && appIcon.status === Image.Ready && !appIcon.failedLoad
                    sourceComponent: Item {
                        Desaturate {
                            id: desaturatedIcon
                            anchors.fill: parent
                            visible: false
                            source: appIcon
                            desaturation: 0.8
                        }
                        ColorOverlay {
                            anchors.fill: desaturatedIcon
                            source: desaturatedIcon
                            color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.10)
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: appIcon.source === "" || appIcon.failedLoad || appIcon.status !== Image.Ready
                    text: modelData.name ? String(modelData.name).charAt(0).toUpperCase() : "?"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(Math.round(root.effectiveElementSize * 0.42))
                    font.weight: Font.Bold
                    color: root.tintIcons ? ThemeBackend.mauve : ThemeBackend.text
                }

                // Running indicator, anchored to the screen edge like the real dock.
                Item {
                    id: indicator
                    visible: root.showIndicators && appTile.isRunning
                    width: root.isVertical ? root.s(4) : (appTile.runCount === 1 && appTile.runFocused ? root.s(14) : root.s(4))
                    height: root.isVertical ? (appTile.runCount === 1 && appTile.runFocused ? root.s(14) : root.s(4)) : root.s(4)
                    x: root.isVertical
                        ? (root.dockPos === "left" ? root.s(2) : parent.width - width - root.s(2))
                        : Math.round((parent.width - width) / 2)
                    y: root.isVertical
                        ? Math.round((parent.height - height) / 2)
                        : (root.dockPos === "top" ? root.s(2) : parent.height - height - root.s(2))

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        radius: width / 2
                        color: appTile.runFocused ? ThemeBackend.mauve : ThemeBackend.subtext0
                    }
                }
            }
        }

        Item {
            id: launcherButton
            visible: root.showLauncher
            width: visible ? root.itemSize : 0
            height: visible ? root.itemSize : 0

            Grid {
                anchors.centerIn: parent
                columns: 3
                rows: 3
                spacing: Math.max(2, Math.round(root.itemSize * 0.095))

                Repeater {
                    model: 9
                    Rectangle {
                        width: Math.max(3, Math.round(root.itemSize * 0.135))
                        height: width
                        radius: Math.max(1, Math.round(width * 0.35))
                        color: Qt.alpha(ThemeBackend.text, 0.86)
                    }
                }
            }
        }
    }

    // Divider between pinned and running apps (overlay, like the real dock).
    Rectangle {
        visible: root.showDivider
        readonly property real step: root.itemSize + root.spacing
        readonly property real center: root.pinnedCount * step - root.spacing / 2
        x: dockGrid.x + (root.isVertical ? Math.round((root.itemSize - width) / 2) : Math.round(center - width / 2))
        y: dockGrid.y + (root.isVertical ? Math.round(center - height / 2) : Math.round((root.itemSize - height) / 2))
        width: root.isVertical ? Math.round(root.itemSize * 0.5) : 1
        height: root.isVertical ? 1 : Math.round(root.itemSize * 0.5)
        radius: 1
        color: Qt.alpha(ThemeBackend.surface2, 0.7)
    }
}
