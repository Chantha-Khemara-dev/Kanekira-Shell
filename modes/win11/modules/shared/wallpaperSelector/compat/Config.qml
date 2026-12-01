pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common as Win11Common

Item {
    id: root

    property var rawSettings: ({})
    signal settingsLoaded()

    FileView {
        id: serpSettingsFile
        path: Quickshell.env("HOME") + "/.config/serpantinum/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let raw = (typeof text === "function" ? text() : text) || "";
                if (raw.trim() !== "") {
                    let parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object") {
                        root.rawSettings = parsed;
                        root.settingsLoaded();
                    }
                }
            } catch (e) {}
        }
    }

    function getSetting(key, defaultValue) {
        if (!key) return defaultValue;
        let parts = String(key).split(".");
        let cur = root.rawSettings;
        for (let i = 0; i < parts.length; i++) {
            if (cur && typeof cur === "object" && cur[parts[i]] !== undefined) {
                cur = cur[parts[i]];
            } else {
                cur = undefined;
                break;
            }
        }
        if (cur !== undefined && cur !== "") return cur;
        if (key === "wallpaperDir" || key === "wallpaper_dir") {
            let d = String(Win11Common.Directories?.wallpapers ?? "").replace(/^file:\/\//, "");
            if (d !== "") return d;
        }
        return defaultValue;
    }
}
