import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../../../reusables"
import "../../../"
import "../../"

Item {
    id: root

    property var module: null
    property var widget: root

    function themeAccent(moduleId) {
        let fallback = BarModuleRegistry.defaultAccent(moduleId) || "mauve";
        let raw = "";
        if (widget && widget !== root && widget[moduleId + "Accent"] !== undefined)
            raw = String(widget[moduleId + "Accent"]);
        if (!raw && module && module[moduleId + "Accent"] !== undefined)
            raw = String(module[moduleId + "Accent"]);
        let dummy = configRevision;
        if (!raw && typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar
                && Config.rawSettings.bar[moduleId + "Accent"] !== undefined) {
            raw = String(Config.rawSettings.bar[moduleId + "Accent"]);
        }
        return ThemeBackend[ThemeBackend.accentNames.indexOf(raw) !== -1 ? raw : fallback];
    }

    readonly property color moduleAccent: themeAccent("workspaces")

    property string orientation: module ? module.orientation : "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    readonly property bool isCompact: module ? module.isCompact : false
    readonly property var barWindow: module ? module.barWindow : null
    readonly property bool moduleActive: module ? module.moduleActive : true
    readonly property bool isRightBar: (module && module.isRightBar !== undefined) ? Boolean(module.isRightBar) : (barWindow ? (barWindow.barPosition === "right") : false)

    readonly property string myOutput: (barWindow && barWindow.screen && barWindow.screen.name) ? barWindow.screen.name : ""
    readonly property int niriActiveIndex: NiriState.activeIndexFor(myOutput)
    readonly property var niriOccupiedMap: NiriState.occupiedMap
    readonly property var niriExistingMap: NiriState.existingMap
    readonly property int niriMaxWorkspaceIndex: NiriState.maxWorkspaceIndex
    property bool niriSubscribed: false

    function syncNiriSubscription() {
        let want = Compositor.name === "niri" && moduleActive;
        if (want === niriSubscribed) return;
        niriSubscribed = want;
        if (want) NiriState.subscribe();
        else NiriState.unsubscribe();
    }

    readonly property int mangoActiveIndex: MangoState.activeIndexFor(myOutput)
    readonly property var mangoOccupiedMap: MangoState.occupiedByOutput
    readonly property int mangoTagCount: MangoState.tagCount
    property bool mangoSubscribed: false

    function syncMangoSubscription() {
        let want = Compositor.name === "mango" && moduleActive;
        if (want === mangoSubscribed) return;
        mangoSubscribed = want;
        if (want) MangoState.subscribe();
        else MangoState.unsubscribe();
    }
    readonly property int swayActiveIndex: SwayState.activeIndexFor(myOutput)
    readonly property var swayOccupiedMap: SwayState.occupiedMap
    property bool swaySubscribed: false

    function syncSwaySubscription() {
        let want = Compositor.name === "sway" && moduleActive;
        if (want === swaySubscribed) return;
        swaySubscribed = want;
        if (want) SwayState.subscribe();
        else SwayState.unsubscribe();
    }

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() { root.configRevision++; }
        function onRawSettingsChanged() { root.configRevision++; }
    }

    property string workspacesStyle: {
        let dummy = configRevision;
        if (module && module.variant) return module.variant;
        if (isVertical) {
            let bs = (typeof Config !== "undefined") ? Config.getSetting("bar", {}) : {};
            if (bs && bs.workspacesStyle) return bs.workspacesStyle;
        } else if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            if (Config.rawSettings.bar.workspacesStyle) return Config.rawSettings.bar.workspacesStyle;
            if (Config.rawSettings.bar.workspaces && Config.rawSettings.bar.workspaces.style) return Config.rawSettings.bar.workspaces.style;
        }
        return "pills";
    }

    property int baseWorkspaceCount: {
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings) {
            if (Config.rawSettings.bar && Config.rawSettings.bar.workspaceCount !== undefined) {
                return Math.max(2, Math.min(10, Config.rawSettings.bar.workspaceCount));
            }
            if (Config.rawSettings.general && Config.rawSettings.general.workspaceCount !== undefined) {
                return Math.max(2, Math.min(10, Config.rawSettings.general.workspaceCount));
            }
            if (Config.rawSettings.workspaceCount !== undefined) {
                return Math.max(2, Math.min(10, Config.rawSettings.workspaceCount));
            }
        }
        return 9;
    }

    readonly property var workspacesSettings: {
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.workspaces)
            return Config.rawSettings.bar.workspaces;
        return {};
    }

    readonly property bool perMonitorNumbering: Compositor.name === "hyprland" && workspacesSettings.perMonitorNumbering === true
    readonly property var monitorBlock: {
        let m = workspacesSettings.monitors;
        return (perMonitorNumbering && m && m[myOutput]) ? m[myOutput] : null;
    }
    readonly property int blockSize: {
        let n = monitorBlock ? Math.floor(Number(monitorBlock.count)) : 0;
        return n >= 1 ? n : 0;
    }
    readonly property int hyprBase: {
        let n = monitorBlock ? Math.floor(Number(monitorBlock.first)) : 0;
        return (blockSize > 0 && n >= 1) ? n - 1 : 0;
    }

    readonly property int hyprActiveId: {
        if (Compositor.name !== "hyprland") return -1;
        const mon = Hyprland.monitors.values.find(m => m.name === myOutput);
        const ws = (mon && mon.activeWorkspace) ? mon.activeWorkspace : Hyprland.focusedWorkspace;
        return ws ? ws.id : -1;
    }

    property bool autoWorkspaceCount: {
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar
                && Config.rawSettings.bar.autoWorkspaceCount !== undefined) {
            return Boolean(Config.rawSettings.bar.autoWorkspaceCount);
        }
        return Compositor.name === "niri";
    }

    property int workspaceCount: {
        if (autoWorkspaceCount) {
            if (Compositor.name === "niri") {
                let nCount = Math.max(niriMaxWorkspaceIndex + 1, activeIndex + 1);
                return Math.max(1, Math.min(24, nCount));
            }
            if (Compositor.name === "hyprland") {
                let maxIdx = Math.max(0, activeIndex);
                if (Hyprland.workspaces && Hyprland.workspaces.values) {
                    for (let i = 0; i < Hyprland.workspaces.values.length; i++) {
                        let w = Hyprland.workspaces.values[i];
                        if (w && w.id > 0 && w.id <= 9) {
                            let idx = w.id - 1 - hyprBase;
                            if (idx > maxIdx && (blockSize <= 0 || idx < blockSize))
                                maxIdx = idx;
                        }
                    }
                }
                return Math.max(2, Math.min(9, maxIdx + 1));
            }
        }
        let base = baseWorkspaceCount;
        let act = activeIndex;
        let count = base;
        if (act >= count) count = act + 1;
        if (Compositor.name === "niri" && niriMaxWorkspaceIndex >= count) count = niriMaxWorkspaceIndex + 1;
        if (Compositor.name === "mango" && mangoTagCount > 0) count = Math.min(count, mangoTagCount);
        if (blockSize > 0) count = Math.min(count, blockSize);
        return Math.max(2, Math.min(Compositor.name === "niri" ? 24 : 9, count));
    }

    property bool hideEmptyWorkspaces: {
        let dummy = configRevision;
        if (isVertical) {
            let bs = (typeof Config !== "undefined") ? Config.getSetting("bar", {}) : {};
            if (bs && bs.hideEmptyWorkspaces !== undefined) return Boolean(bs.hideEmptyWorkspaces);
        } else if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            if (Config.rawSettings.bar.hideEmptyWorkspaces !== undefined)
                return Boolean(Config.rawSettings.bar.hideEmptyWorkspaces);
        }
        return false;
    }

    ListModel {
        id: workspaceListModel
    }

    readonly property ListModel slotModel: ListModel {}

    function syncSlots() {
        while (slotModel.count < workspaceCount) slotModel.append({ slot: slotModel.count });
        while (slotModel.count > workspaceCount) slotModel.remove(slotModel.count - 1);
    }

    function syncModel() {
        let target = workspaceCount;
        while (workspaceListModel.count < target) {
            workspaceListModel.append({ "modelData": workspaceListModel.count });
        }
        while (workspaceListModel.count > target) {
            workspaceListModel.remove(workspaceListModel.count - 1);
        }
        syncSlots();
    }

    onWorkspaceCountChanged: syncModel()

    readonly property var shownIndices: {
        let _c = workspaceCount;
        let _a = activeIndex;
        let _h = hideEmptyWorkspaces;
        let _no = niriOccupiedMap;
        let _ne = niriExistingMap;
        let _mo = mangoOccupiedMap;
        let _so = swayOccupiedMap;
        let ids = [];
        for (let i = 0; i < _c; i++) {
            if (isShown(i)) ids.push(i);
        }
        return ids;
    }
    readonly property int shownCount: shownIndices.length

    function findRepeater(obj) {
        if (!obj) return null;
        if (obj.model !== undefined && obj.count !== undefined && typeof obj.itemAt === "function") {
            return obj;
        }
        if (obj.children) {
            for (let i = 0; i < obj.children.length; i++) {
                let res = findRepeater(obj.children[i]);
                if (res) return res;
            }
        }
        if (obj.data) {
            for (let j = 0; j < obj.data.length; j++) {
                let res = findRepeater(obj.data[j]);
                if (res) return res;
            }
        }
        return null;
    }

    function attachModel() {
        if (faceLoader.item) {
            faceLoader.item.widget = root;
            if (root.workspacesStyle === "christmas" || root.workspacesStyle === "christmas-2") return;
            let rep = findRepeater(faceLoader.item);
            if (rep && rep.model !== workspaceListModel && !faceLoader.item.ownsModel) {
                rep.model = workspaceListModel;
            }
        }
    }

    function s(val) {
        if (barWindow && typeof barWindow.s === "function") return barWindow.cs(val);
        if (typeof Scaler !== "undefined" && typeof Scaler.s === "function") return Math.round(Scaler.s(val));
        return val;
    }

    function wsForId(id) {
        if (Compositor.name !== "hyprland") return null;
        return Hyprland.workspaces.values.find(w => w.id === id) ?? null;
    }

    function isOccupied(index) {
        if (Compositor.name === "niri") return !!(niriExistingMap[index] && niriOccupiedMap[index]);
        if (Compositor.name === "sway") return !!swayOccupiedMap[index];
        if (Compositor.name === "mango") return !!(mangoOccupiedMap && MangoState.isOccupied(myOutput, index));
        let ws = wsForId(hyprBase + index + 1);
        return ws !== null && ws.toplevels && ws.toplevels.values && ws.toplevels.values.length > 0;
    }

    function isShown(index) {
        if (!hideEmptyWorkspaces) return true;
        if (index === activeIndex) return true;
        // Niri creates real, empty workspaces when one is added to the strip.
        // Keep those visible; hideEmptyWorkspaces should only hide slots that
        // have not been created yet. Occupancy alone incorrectly hid new Niri workspaces.
        if (Compositor.name === "niri") {
            return Boolean(niriExistingMap[index]) || index <= niriMaxWorkspaceIndex;
        }
        return isOccupied(index);
    }

    function focusWorkspace(index) {
        let wsId = (Compositor.name !== "hyprland" ? 0 : hyprBase) + index + 1;
        if (Compositor.name === "niri") {
            Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", wsId.toString()]);
        } else if (Compositor.name === "sway") {
            SwayState.focusWorkspace(index);
        } else if (Compositor.name === "mango") {
            Quickshell.execDetached(["mmsg", "dispatch", "view," + wsId]);
        } else if (Compositor.name === "hyprland") {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + wsId + " })");
        }
    }

    property int activeIndex: {
        let idx = -1;
        if (Compositor.name === "niri") {
            idx = (niriExistingMap[niriActiveIndex] || Object.keys(niriExistingMap).length === 0) ? niriActiveIndex : -1;
        } else if (Compositor.name === "sway") {
            idx = swayActiveIndex;
        } else if (Compositor.name === "mango") {
            idx = mangoActiveIndex;
        } else {
            if (hyprActiveId < 0 || hyprActiveId > 9) return -1;
            idx = hyprActiveId - 1 - hyprBase;
            if (blockSize > 0 && idx >= blockSize) idx = -1;
            if (idx > 8) idx = -1;
        }
        return idx >= 0 ? idx : -1;
    }

    Component.onCompleted: {
        syncNiriSubscription();
        syncMangoSubscription();
        syncSwaySubscription();
        syncModel();
    }

    Component.onDestruction: {
        if (niriSubscribed) NiriState.unsubscribe();
        if (mangoSubscribed) MangoState.unsubscribe();
        if (swaySubscribed) SwayState.unsubscribe();
    }

    onModuleActiveChanged: {
        syncNiriSubscription();
        syncMangoSubscription();
        syncSwaySubscription();
    }

    Connections {
        target: Compositor
        function onNameChanged() {
            root.syncNiriSubscription();
            root.syncMangoSubscription();
            root.syncSwaySubscription();
        }
    }

    readonly property real maxFaceLength: s(isCompact ? 210 : 240)
    readonly property real rawFaceLength: faceLoader.item ? (isVertical ? faceLoader.item.implicitHeight : faceLoader.item.implicitWidth) : 0
    readonly property real clampedFaceLength: Math.min(rawFaceLength, maxFaceLength)
    property real targetLength: (moduleActive && workspaceCount > 0 && faceLoader.item) ? clampedFaceLength + s(isCompact ? 18 : 22) : 0
    implicitWidth: isVertical ? (parent ? parent.width : 0) : targetLength
    implicitHeight: isVertical ? targetLength : (parent ? parent.height : 0)

    function syncFaceScroll() {
        if (!faceLoader.item || rawFaceLength <= maxFaceLength + 1 || shownCount <= 0) {
            faceFlick.contentX = 0;
            faceFlick.contentY = 0;
            return;
        }
        let pos = shownIndices.indexOf(activeIndex);
        if (pos < 0) pos = Math.max(0, Math.min(shownCount - 1, activeIndex));
        let itemStep = rawFaceLength / shownCount;
        let target = pos * itemStep - (maxFaceLength - itemStep) / 2;
        let maxScroll = Math.max(0, rawFaceLength - maxFaceLength);
        target = Math.max(0, Math.min(maxScroll, target));
        if (isVertical) faceFlick.contentY = target;
        else faceFlick.contentX = target;
    }

    onActiveIndexChanged: syncFaceScroll()
    onShownCountChanged: syncFaceScroll()
    onRawFaceLengthChanged: syncFaceScroll()

    property int lastWheelAction: 0

    MouseArea {
        id: wsScrollArea
        anchors.fill: parent
        z: 10
        acceptedButtons: Qt.NoButton
        cursorShape: Qt.PointingHandCursor
        onWheel: wheel => {
            let delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
            if (delta === 0) return;

            // One workspace per wheel notch, just like scrolling a list in the
            // UI above — no accumulation, no wrap-around, no multi-step jumps.
            let now = Date.now();
            if (now - root.lastWheelAction < 400) return;
            root.lastWheelAction = now;
            let dir = delta > 0 ? 1 : -1;

            if (root.workspaceCount <= 1) return;

            if (Compositor.name === "niri") {
                if (dir < 0 && root.activeIndex >= root.workspaceCount - 1) return;
                if (dir > 0 && root.activeIndex <= 0) return;
                Quickshell.execDetached(["niri", "msg", "action",
                    dir > 0 ? "focus-workspace-up" : "focus-workspace-down"]);
                return;
            }

            // Let the helper read the live compositor state on every notch:
            // wheel-up -> previous, wheel-down -> next, capped at 9, no wrap.
            Quickshell.execDetached([
                "bash", Caching.serpantinumDir + "/scripts/qs_manager.sh",
                "workspace-scroll", (dir > 0 ? "prev" : "next")
            ]);
        }
    }

    Flickable {
        id: faceFlick
        z: 2
        clip: true
        interactive: false
        anchors.left: root.isVertical ? undefined : parent.left
        anchors.leftMargin: root.isVertical ? 0 : s(isCompact ? 18 : 22) / 2
        anchors.verticalCenter: root.isVertical ? undefined : parent.verticalCenter
        anchors.top: root.isVertical ? parent.top : undefined
        anchors.topMargin: root.isVertical ? s(isCompact ? 18 : 22) / 2 : 0
        anchors.horizontalCenter: root.isVertical ? parent.horizontalCenter : undefined
        width: root.isVertical ? (faceLoader.item ? faceLoader.item.implicitWidth : 0) : root.clampedFaceLength
        height: root.isVertical ? root.clampedFaceLength : (faceLoader.item ? faceLoader.item.implicitHeight : 0)
        contentWidth: faceLoader.item ? faceLoader.item.implicitWidth : 0
        contentHeight: faceLoader.item ? faceLoader.item.implicitHeight : 0

        Behavior on contentX { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on contentY { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        Loader {
            id: faceLoader
            source: BarModuleRegistry.variantFaceFile("workspaces", root.workspacesStyle)
            onLoaded: {
                attachModel();
                attachTimer.restart();
                root.syncFaceScroll();
            }
        }
    }

    Timer {
        id: attachTimer
        interval: 0
        onTriggered: root.attachModel()
    }

    Binding {
        target: faceLoader.item
        property: "widget"
        value: root
    }
}
