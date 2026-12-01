pragma Singleton
import QtQuick
import Quickshell
import qs as Win11Root
import qs.modules.common as Win11Common
import qs.services as Win11Services

Item {
    id: root

    property bool pickerOpen: Win11Root.GlobalStates.wallpaperSelectorOpen
    readonly property bool glyphsMode: Win11Services.Wallpapers.glyphs
    readonly property var glyphSettings: Win11Common.Config.options?.background?.effects?.glyphs ?? ({})

    readonly property var screenWallpaperPaths: {
        let map = {};
        let screens = Quickshell.screens || [];
        for (let i = 0; i < screens.length; i++) {
            let name = screens[i] ? screens[i].name : "";
            if (name) map[name] = Win11Services.Wallpapers.desktopWallpaperPath(name);
        }
        return map;
    }

    signal glyphSettingsWritten()
    signal glyphPanelToggleRequested()

    function toggleGlyphsMode() {
        Win11Common.Config.setNestedValue("background.effects.glyphs.enable", !root.glyphsMode);
        root.glyphSettingsWritten();
    }

    function setGlyphOption(key, value) {
        Win11Common.Config.setNestedValue("background.effects.glyphs." + key, value);
        root.glyphSettingsWritten();
    }

    function setGlyphBulk(writes) {
        if (!writes || typeof writes !== "object") return;
        let payload = {};
        for (let k in writes) {
            payload["background.effects.glyphs." + k] = writes[k];
        }
        Win11Common.Config.setNestedValues(payload);
        root.glyphSettingsWritten();
    }

    function getWallpaper(screenName) {
        let p = String(Win11Services.Wallpapers.desktopWallpaperPath(screenName || "") || "");
        if (!p) return "";
        let clean = p.replace(/^file:\/\//, "");
        let slash = clean.lastIndexOf("/");
        return slash >= 0 ? clean.substring(slash + 1) : clean;
    }

    function setWallpaper(screenName, path, transition) {
        if (!path) return;
        let cleanPath = String(path).replace(/^file:\/\//, "").trim();
        let targetMon = (!screenName || screenName === "all") ? "" : screenName;
        Win11Common.Config.setNestedValues({
            "background.wallpaperPath": cleanPath,
            "waffles.background.useMainWallpaper": true,
            "waffles.background.wallpaperPath": cleanPath
        });
        Win11Services.Wallpapers.select(cleanPath, Win11Common.Appearance.m3colors.darkmode, targetMon);

        // Sync Serpantinum wallpaper state + history so both modes always share the exact same wallpaper
        let slash = cleanPath.lastIndexOf("/");
        let origName = slash >= 0 ? cleanPath.substring(slash + 1) : cleanPath;
        let wpCache = Caching.getCacheDir("wallpaper");
        let histFile = wpCache + "/history.txt";
        let mons = [];
        if (targetMon) {
            mons.push(targetMon);
        } else {
            let screens = Quickshell.screens || [];
            for (let i = 0; i < screens.length; i++) {
                if (screens[i] && screens[i].name) mons.push(screens[i].name);
            }
        }
        let monArgs = mons.length > 0 ? mons.join("\n") : "eDP-1";
        Quickshell.execDetached(["bash", "-c",
            "CACHE=\"$1\"; PATH_WP=\"$2\"; NAME=\"$3\"; HIST=\"$4\"; MONS=\"$5\"; mkdir -p \"$CACHE\"; " +
            "while IFS= read -r m; do [ -n \"$m\" ] || continue; printf '%s' \"$PATH_WP\" > \"$CACHE/current_${m}\"; printf '%s' \"$NAME\" > \"$CACHE/current_${m}_name\"; done <<< \"$MONS\"; " +
            "if [ -f \"$HIST\" ]; then grep -v -F -x -- \"$NAME\" \"$HIST\" > \"$HIST.tmp\" 2>/dev/null || true; printf '%s\\n' \"$NAME\" | cat - \"$HIST.tmp\" > \"$HIST\"; rm -f \"$HIST.tmp\"; else printf '%s\\n' \"$NAME\" > \"$HIST\"; fi",
            "_", wpCache, cleanPath, origName, histFile, monArgs
        ]);
    }
}
