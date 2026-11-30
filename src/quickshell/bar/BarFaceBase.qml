import QtQuick
import "../"

Item {
    id: root

    property var module: null
    property var widget: module

    property string orientation: (activeTarget && activeTarget.orientation !== undefined) ? activeTarget.orientation : "horizontal"
    readonly property bool isVertical: orientation === "vertical"

    readonly property var activeTarget: widget || module
    readonly property bool isCompact: activeTarget ? activeTarget.isCompact : false
    readonly property var barWindow: activeTarget ? activeTarget.barWindow : null
    readonly property bool isPreview: activeTarget ? Boolean(activeTarget.isPreview) : false

    function s(val) {
        if (barWindow && typeof barWindow.s === "function") return barWindow.cs(val);
        if (activeTarget && typeof activeTarget.s === "function") return activeTarget.s(val);
        if (typeof Scaler !== "undefined" && typeof Scaler.s === "function") return Math.round(Scaler.s(val));
        return val;
    }

    function readSetting(key, nestedKey, fallback) {
        if (widget && widget !== root) {
            if (widget[key] !== undefined) return widget[key];
            if (nestedKey && typeof nestedKey === "string") {
                let parts = nestedKey.split(".");
                let leaf = parts[parts.length - 1];
                if (leaf && widget[leaf] !== undefined) return widget[leaf];
            }
        }
        if (module) {
            if (module[key] !== undefined) return module[key];
            if (nestedKey && typeof nestedKey === "string") {
                let parts = nestedKey.split(".");
                let leaf = parts[parts.length - 1];
                if (leaf && module[leaf] !== undefined) return module[leaf];
            }
        }
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) {
            let bs = Config.rawSettings.bar;
            if (bs[key] !== undefined) return bs[key];
            if (nestedKey && typeof nestedKey === "string") {
                let parts = nestedKey.split(".");
                let cur = bs;
                for (let i = 0; i < parts.length; i++) {
                    if (cur && typeof cur === "object" && cur[parts[i]] !== undefined) {
                        cur = cur[parts[i]];
                    } else {
                        cur = undefined;
                        break;
                    }
                }
                if (cur !== undefined) return cur;
            }
        }
        return fallback;
    }

    function themeAccent(moduleId) {
        let fallback = BarModuleRegistry.defaultAccent(moduleId) || "mauve";
        let name = String(readSetting(moduleId + "Accent", "", fallback));
        return ThemeBackend[ThemeBackend.accentNames.indexOf(name) !== -1 ? name : fallback];
    }

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() { root.configRevision++; }
        function onRawSettingsChanged() { root.configRevision++; }
    }
}
