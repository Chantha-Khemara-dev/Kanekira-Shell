import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../wallpaper"
import "../../bar"

GuideTab {
    id: themeTabRoot

    property var defaultThemeSettings: {
        "fontFamily": ThemeBackend.fontFamily,
        "khmerFontFamily": ThemeBackend.khmerFontFamily,
        "borderRadius": ThemeBackend.borderRadius,
        "elementOpacity": 100,
        "blurBackground": false,
        "blurStyle": "blur",
        "liquidGlassStyle": "soft",
        "liquidGlassMerge": true,
        "liquidGlassBarDockMerge": true,
        "macosBlurStyle": "sonoma",
        "activePreset": "Matugen",
        "matugen": true,
        "mode": "dark",
        "colors": {},
        "brutalUi": false
    }

    property alias borderRadiusDebounceTimer: borderRadiusDebounceTimer
    property alias elementOpacityDebounceTimer: elementOpacityDebounceTimer

    property var christmasBarRestore: ({})

    property int brutalCfgRev: 0
    readonly property bool brutalUi: {
        void brutalCfgRev;
        let ts = themeSettings || {};
        if (ts.brutalUi !== undefined) return Boolean(ts.brutalUi);
        let gen = (typeof Config !== "undefined") ? (Config.getSetting("general", {}) || {}) : {};
        return Boolean(gen.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property int brutalBorder: Math.max(2, Math.round(s(2)))

    function setBrutalUi(enabled) {
        let nextVal = Boolean(enabled);
        let ts = Object.assign({}, Config.getSetting("theme", themeTabRoot.defaultThemeSettings) || {});
        ts.brutalUi = nextVal;
        themeTabRoot.themeSettings = ts;
        Config.setSetting("theme", ts);

        if (typeof Config !== "undefined") {
            let gen = Object.assign({}, Config.getSetting("general", {}) || {});
            gen.brutalUi = nextVal;
            Config.setSetting("general", gen);
        }
        themeTabRoot.brutalCfgRev++;
    }

    function toggleBrutalUi() {
        setBrutalUi(!brutalUi);
    }

    property var themeSettings: Config.getSetting("theme", defaultThemeSettings)
    property int desktopMenuStyleRevision: 0
    readonly property string desktopMenuStyle: {
        let _revision = desktopMenuStyleRevision;
        let cfg = Config.getSetting("desktopMenu", {}) || {};
        return cfg.style === "soft" || cfg.style === "solid" ? cfg.style : "glass";
    }
    property string currentFontFamily: themeSettings.fontFamily !== undefined ? themeSettings.fontFamily : ThemeBackend.fontFamily
    property string currentKhmerFontFamily: themeSettings.khmerFontFamily !== undefined ? themeSettings.khmerFontFamily : ThemeBackend.khmerFontFamily
    property bool khmerFontNeedsRestart: false
    property int currentBorderRadius: themeSettings.borderRadius !== undefined ? themeSettings.borderRadius : ThemeBackend.borderRadius
    property int currentElementOpacity: themeSettings.elementOpacity !== undefined ? Number(themeSettings.elementOpacity) : 100
    property string currentBlurStyle: (themeSettings.blurStyle === "liquid" || themeSettings.blurStyle === "macos" || themeSettings.blurStyle === "liquid-native") ? themeSettings.blurStyle : "blur"
    property bool currentBlurBackground: themeSettings.blurBackground !== undefined ? Boolean(themeSettings.blurBackground) : false
    property string currentLiquidGlassStyle: (themeSettings.liquidGlassStyle === "crystal" || themeSettings.liquidGlassStyle === "prism") ? themeSettings.liquidGlassStyle : "soft"
    property bool currentLiquidGlassMerge: themeSettings.liquidGlassMerge !== undefined ? Boolean(themeSettings.liquidGlassMerge) : true
    property bool currentLiquidGlassBarDockMerge: themeSettings.liquidGlassBarDockMerge !== undefined ? Boolean(themeSettings.liquidGlassBarDockMerge) : true
    property string currentMacosBlurStyle: (themeSettings.macosBlurStyle === "tahoe" || themeSettings.macosBlurStyle === "smoke" || themeSettings.macosBlurStyle === "mist") ? themeSettings.macosBlurStyle : "sonoma"
    property bool currentChristmasDecorations: themeSettings.christmasDecorations === true
    property string currentPreset: themeSettings.activePreset !== undefined ? themeSettings.activePreset : "Matugen"
    property bool useMatugen: themeSettings.matugen !== undefined ? themeSettings.matugen : true
    property string currentMode: themeSettings.mode === "light" ? "light" : "dark"
    readonly property string effectiveMode: useMatugen ? currentMode : Matugen.modeOfColors(themeSettings.colors)

    property var curatedFonts: ThemeBackend.bundledNames
    property var blockedFontPatterns: [".notdef", "cursor", "emoji", "symbol", "pcf"]
    property var availableFonts: []
    property var availableKhmerFonts: []

    Process {
        id: khmerFontScanner
        command: ["bash", "-c", "fc-list :lang=km -f '%{family[0]}\\n' 2>/dev/null | sort -u"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = this.text.trim().split('\n');
                let list = [];
                let seen = new Set();
                for (let i = 0; i < lines.length; i++) {
                    let name = lines[i].trim();
                    if (name === "") continue;
                    let key = name.toLowerCase();
                    if (!seen.has(key)) {
                        seen.add(key);
                        list.push(name);
                    }
                }
                if (themeTabRoot.currentKhmerFontFamily && !seen.has(themeTabRoot.currentKhmerFontFamily.toLowerCase())) {
                    list.push(themeTabRoot.currentKhmerFontFamily);
                }
                list.sort(function(a, b) { return a.localeCompare(b); });
                themeTabRoot.availableKhmerFonts = list;
            }
        }
    }

    function loadAvailableKhmerFonts() {
        khmerFontScanner.running = false;
        khmerFontScanner.running = true;
    }

    function loadAvailableFonts() {
        if (availableFonts.length > 0) return;
        let curated = themeTabRoot.curatedFonts;
        let dedupedCurated = [];
        let seen = new Set();

        for (let i = 0; i < curated.length; i++) {
            let key = curated[i].toLowerCase().trim();
            if (!seen.has(key)) {
                seen.add(key);
                dedupedCurated.push(curated[i]);
            }
        }

        let rest = [];
        let raw = Qt.fontFamilies();
        for (let i = 0; i < raw.length; i++) {
            let name = raw[i];
            let key = name.toLowerCase().trim();

            if (seen.has(key)) continue;

            let blocked = false;
            for (let j = 0; j < themeTabRoot.blockedFontPatterns.length; j++) {
                if (key.indexOf(themeTabRoot.blockedFontPatterns[j]) !== -1) {
                    blocked = true;
                    break;
                }
            }
            if (blocked) continue;

            seen.add(key);
            rest.push(name);
        }
        rest.sort(function(a, b) { return a.localeCompare(b); });
        let combined = dedupedCurated.concat(rest);
        if (themeTabRoot.currentFontFamily && combined.indexOf(themeTabRoot.currentFontFamily) === -1) {
            combined.push(themeTabRoot.currentFontFamily);
        }
        themeTabRoot.availableFonts = combined;
    }

    property var systemPresets: []
    property var userPresets: []
    property string themeSearchText: ""
    property string _lastPresetsStr: ""
    property bool _needsReload: true

    property var filteredUserPresets: {
        let txt = themeSearchText.trim().toLowerCase();
        if (txt === "") return themeTabRoot.userPresets;
        let res = [];
        for (let i = 0; i < themeTabRoot.userPresets.length; i++) {
            let p = themeTabRoot.userPresets[i];
            if (p && p.name && p.name.toLowerCase().indexOf(txt) !== -1) {
                res.push(p);
            }
        }
        return res;
    }

    property var filteredSystemPresets: {
        let txt = themeSearchText.trim().toLowerCase();
        let result = [];
        let pendingDivider = false;
        for (let i = 0; i < themeTabRoot.systemPresets.length; i++) {
            let p = themeTabRoot.systemPresets[i];
            if (p.isDivider) {
                pendingDivider = true;
            } else {
                if (txt === "" || (p.name && p.name.toLowerCase().indexOf(txt) !== -1)) {
                    if (pendingDivider) {
                        result.push({ isDivider: true });
                        pendingDivider = false;
                    }
                    result.push(p);
                }
            }
        }
        return result;
    }

    readonly property int presetTotal: Math.max(filteredUserPresets.length, filteredSystemPresets.length)
    property int revealedCount: 0

    function restartReveal() {
        themeTabRoot.revealedCount = Math.min(themeTabRoot.presetTotal, 12);
        if (themeTabRoot.revealedCount < themeTabRoot.presetTotal) revealTimer.restart();
        else revealTimer.stop();
    }

    onFilteredUserPresetsChanged: restartReveal()
    onFilteredSystemPresetsChanged: restartReveal()

    FrameAnimation {
        id: revealTimer
        onTriggered: {
            themeTabRoot.revealedCount = Math.min(themeTabRoot.presetTotal, themeTabRoot.revealedCount + 8);
            if (themeTabRoot.revealedCount >= themeTabRoot.presetTotal) revealTimer.stop();
        }
    }

    property var matugenColors: ({})
    property color prevMatugenBase: ThemeBackend.base
    property color prevMatugenText: ThemeBackend.text
    property color prevMatugenBlue: ThemeBackend.blue
    property color prevMatugenMauve: ThemeBackend.mauve
    property color prevMatugenPeach: ThemeBackend.peach
    property color prevMatugenGreen: ThemeBackend.green
    property color prevMatugenRed: ThemeBackend.red

    property alias currentWallpaperPath: currentWallpaper.path
    property alias wallpaperRevision: currentWallpaper.revision
    property alias isWallpaperVideo: currentWallpaper.isVideo

    CurrentWallpaper { id: currentWallpaper }

    Timer {
        id: borderRadiusDebounceTimer
        interval: 250
        repeat: false
        onTriggered: {
            themeTabRoot.updateBorderRadiusSetting();
        }
    }

    Timer {
        id: elementOpacityDebounceTimer
        interval: 100
        repeat: false
        onTriggered: {
            themeTabRoot.updateElementOpacitySetting();
        }
    }

    function getSnappedRadius(rawVal) {
        let snapPoints = [0, 2, 4, 8, 10, 16, 24, 32, 48, 52, 58, 64];
        let rounded = Math.round(rawVal);
        let closest = snapPoints[0];
        let minDiff = Math.abs(rounded - snapPoints[0]);
        for (let i = 1; i < snapPoints.length; i++) {
            let diff = Math.abs(rounded - snapPoints[i]);
            if (diff < minDiff) {
                minDiff = diff;
                closest = snapPoints[i];
            }
        }
        if (minDiff <= 2) {
            return closest;
        }
        return rounded;
    }

    Timer {
        id: activateDebounceTimer
        interval: 220
        repeat: false
        onTriggered: {
            currentWallpaper.refresh();
            if (themeTabRoot._needsReload) {
                themeTabRoot._needsReload = false;
                themeTabRoot.reloadThemes();
            }
        }
    }

    function activateTab() {
        themeTabRoot.loadAvailableFonts();
        activateDebounceTimer.restart();
    }

    onVisibleChanged: {
        if (visible) {
            activateTab();
        } else {
            activateDebounceTimer.stop();
        }
    }

    onMatugenColorsChanged: {
        prevMatugenBase = matugenColors.base || ThemeBackend.base;
        prevMatugenText = matugenColors.text || ThemeBackend.text;
        prevMatugenBlue = matugenColors.blue || ThemeBackend.blue;
        prevMatugenMauve = matugenColors.mauve || ThemeBackend.mauve;
        prevMatugenPeach = matugenColors.peach || ThemeBackend.peach;
        prevMatugenGreen = matugenColors.green || ThemeBackend.green;
        prevMatugenRed = matugenColors.red || ThemeBackend.red;
    }

    function getCardBase(m) {
        if (brutalUi) return brutalCream;
        return m.isMatugen ? themeTabRoot.prevMatugenBase : (m.colors && m.colors.base ? m.colors.base : ThemeBackend.base);
    }
    function getCardText(m) {
        if (brutalUi) return brutalInk;
        return m.isMatugen ? themeTabRoot.prevMatugenText : (m.colors && m.colors.text ? m.colors.text : ThemeBackend.text);
    }
    function getCardDots(m) {
        if (m.isMatugen) return [themeTabRoot.prevMatugenBase, themeTabRoot.prevMatugenBlue, themeTabRoot.prevMatugenMauve, themeTabRoot.prevMatugenPeach, themeTabRoot.prevMatugenGreen, themeTabRoot.prevMatugenRed];
        if (m.colors) return [m.colors.text || ThemeBackend.text, m.colors.blue || ThemeBackend.blue, m.colors.mauve || ThemeBackend.mauve, m.colors.peach || ThemeBackend.peach, m.colors.green || ThemeBackend.green, m.colors.red || ThemeBackend.red];
        return [];
    }

    FileView {
        id: matugenColorsWatcher
        path: (typeof Caching !== "undefined" && Caching.stateDir ? Caching.stateDir : ((Quickshell.env("HOME") ?? "") + "/.local/state/serpantinum")) + "/qs_matugen_colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let data = JSON.parse(text().trim());
                themeTabRoot.matugenColors = data.colors || data;
            } catch(e) {}
        }
    }

    function reloadThemes() {
        themesLoader.running = false;
        themesLoader.running = true;
    }

    Process {
        id: themesLoader
        running: false
        command: {
            let assetsPath = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/themes") : "";
            let userPath = Caching.stateDir ? (Caching.stateDir + "/themes") : (Caching.home + "/.local/state/serpantinum/themes");
            let cachePath = Caching.getCacheDir("themes") + "/theme_sort_cache.json";
            let scriptPath = Caching.qsDir ? (Caching.qsDir + "/guide/theme/theme_sorter.py") : "theme_sorter.py";
            return ["python3", scriptPath, assetsPath, userPath, cachePath];
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let txt = this.text.trim();
                    if (txt === "" || txt === themeTabRoot._lastPresetsStr) return;
                    themeTabRoot._lastPresetsStr = txt;
                    let data = JSON.parse(txt);
                    if (Array.isArray(data) && data.length > 0) {
                        let sys = [];
                        let usr = [];
                        let len = data.length;
                        for (let i = 0; i < len; i++) {
                            let item = data[i];
                            if (item.isCustom === true || item.category === "user") {
                                usr.push(item);
                            } else {
                                sys.push(item);
                            }
                        }
                        if (themeTabRoot.systemPresets.length === 0) {
                            themeTabRoot.systemPresets = sys;
                        }
                        themeTabRoot.userPresets = usr;
                    }
                } catch(e) {}
            }
        }
    }

    Timer {
        id: reloadThemesTimer
        interval: 150
        repeat: false
        onTriggered: themeTabRoot.reloadThemes()
    }

    Component.onCompleted: {
        themeTabRoot.loadAvailableFonts();
        // Re-sync preset state from Config in case this instance was created
        // before Config finished its initial load (initializer would have
        // captured the defaults, e.g. "Matugen", and a settingsLoaded that
        // fired before this instance existed would otherwise be missed).
        if (typeof Config !== "undefined") {
            let ts0 = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
            if (ts0) {
                themeTabRoot.themeSettings = ts0;
                if (ts0.activePreset !== undefined) themeTabRoot.currentPreset = ts0.activePreset;
                if (ts0.matugen !== undefined) themeTabRoot.useMatugen = ts0.matugen;
            }
        }
        if (visible) {
            activateTab();
        }
    }

    FileView {
        id: presetWriter
        printErrors: false
        preload: false
    }

    function saveCustomTheme(themeObj) {
        let userPath = Caching.stateDir ? (Caching.stateDir + "/themes") : (Caching.home + "/.local/state/serpantinum/themes");
        let sanitizeName = themeObj.name.replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
        if (sanitizeName === "") sanitizeName = "CustomTheme";
        themeObj.name = sanitizeName;
        themeObj.isCustom = true;
        themeObj.category = "user";
        presetWriter.path = userPath + "/" + sanitizeName + ".json";
        presetWriter.setText(JSON.stringify(themeObj, null, 2) + "\n");

        let arr = themeTabRoot.userPresets.filter(t => t.name !== themeObj.name);
        arr.push(themeObj);
        themeTabRoot.userPresets = arr;
    }

    function deleteCustomTheme(themeName) {
        let userPath = Caching.stateDir ? (Caching.stateDir + "/themes") : (Caching.home + "/.local/state/serpantinum/themes");
        let sanitizeName = themeName.replace(/[^a-zA-Z0-9_\- ]/g, "").trim();
        let filePath = userPath + "/" + sanitizeName + ".json";
        let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };
        let cmd = "rm -f \"" + escapeBash(filePath) + "\"";
        Quickshell.execDetached(["bash", "-c", cmd]);

        themeTabRoot.userPresets = themeTabRoot.userPresets.filter(t => t.name !== themeName);
    }

    Connections {
        target: Config
        ignoreUnknownSignals: true
        function onSettingsChanged() {
            themeTabRoot.brutalCfgRev++;
            let ts = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
            if (ts) themeTabRoot.themeSettings = ts;
        }
        function onRawSettingsChanged() {
            themeTabRoot.desktopMenuStyleRevision++;
            themeTabRoot.brutalCfgRev++;
        }
        function onSettingsLoaded() {
            themeTabRoot.desktopMenuStyleRevision++;
            themeTabRoot.brutalCfgRev++;
            let ts = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
            themeTabRoot.currentFontFamily = ts.fontFamily !== undefined ? ts.fontFamily : ThemeBackend.fontFamily;
            themeTabRoot.currentKhmerFontFamily = ts.khmerFontFamily !== undefined ? ts.khmerFontFamily : ThemeBackend.khmerFontFamily;
            themeTabRoot.currentBorderRadius = ts.borderRadius !== undefined ? ts.borderRadius : ThemeBackend.borderRadius;
            themeTabRoot.currentElementOpacity = ts.elementOpacity !== undefined ? Number(ts.elementOpacity) : 100;
            themeTabRoot.currentBlurBackground = ts.blurBackground !== undefined ? Boolean(ts.blurBackground) : false;
            themeTabRoot.currentBlurStyle = (ts.blurStyle === "liquid" || ts.blurStyle === "macos" || ts.blurStyle === "liquid-native") ? ts.blurStyle : "blur";
            themeTabRoot.currentLiquidGlassStyle = (ts.liquidGlassStyle === "crystal" || ts.liquidGlassStyle === "prism") ? ts.liquidGlassStyle : "soft";
            themeTabRoot.currentLiquidGlassMerge = ts.liquidGlassMerge !== undefined ? Boolean(ts.liquidGlassMerge) : true;
            themeTabRoot.currentLiquidGlassBarDockMerge = ts.liquidGlassBarDockMerge !== undefined ? Boolean(ts.liquidGlassBarDockMerge) : true;
            themeTabRoot.currentMacosBlurStyle = (ts.macosBlurStyle === "tahoe" || ts.macosBlurStyle === "smoke" || ts.macosBlurStyle === "mist") ? ts.macosBlurStyle : "sonoma";
            themeTabRoot.currentPreset = ts.activePreset !== undefined ? ts.activePreset : "Matugen";
            themeTabRoot.useMatugen = ts.matugen !== undefined ? ts.matugen : true;
            themeTabRoot.currentMode = ts.mode === "light" ? "light" : "dark";
            themeTabRoot.themeSettings = ts;
        }
    }

    function setDesktopMenuStyle(style) {
        let config = Object.assign({}, Config.getSetting("desktopMenu", {}) || {});
        config.style = style;
        Config.setSetting("desktopMenu", config);
    }

    function updateFontSetting() {
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.fontFamily = themeTabRoot.currentFontFamily;
        Config.setSetting("theme", current);
    }

    function updateKhmerFontSetting() {
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.khmerFontFamily = themeTabRoot.currentKhmerFontFamily;
        Config.setSetting("theme", current);
        themeTabRoot.khmerFontNeedsRestart = true;
    }

    function restartShellForKhmerFont() {
        themeTabRoot.khmerFontNeedsRestart = false;
        Quickshell.execDetached(["bash", "-c", "serpantinumd restart || serpantinum restart"]);
    }

    function updateBorderRadiusSetting() {
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.borderRadius = themeTabRoot.currentBorderRadius;
        Config.setSetting("theme", current);
        if (typeof ThemeBackend !== "undefined") {
            ThemeBackend.reloadColors();
        }
    }

    function updateElementOpacitySetting() {
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.elementOpacity = themeTabRoot.currentElementOpacity;
        Config.setSetting("theme", current);
    }

    function updateBlurBackgroundSetting(val) {
        themeTabRoot.currentBlurBackground = val;
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.blurBackground = val;
        if (val && (current.elementOpacity === undefined || Number(current.elementOpacity) >= 100)) {
            current.elementOpacity = 90;
            themeTabRoot.currentElementOpacity = 90;
        }
        Config.setSetting("theme", current);
    }

    function updateBlurStyleSetting(val) {
        themeTabRoot.currentBlurStyle = val;
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.blurStyle = val;
        if (val === "macos" || val === "liquid-native") {
            if (!current.macosBlurStyle) current.macosBlurStyle = themeTabRoot.currentMacosBlurStyle || "sonoma";
        }
        Config.setSetting("theme", current);
    }

    function updateMacosBlurStyleSetting(val) {
        let nextStyle = (val === "tahoe" || val === "smoke" || val === "mist") ? val : "sonoma";
        themeTabRoot.currentMacosBlurStyle = nextStyle;
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.macosBlurStyle = nextStyle;
        if (current.blurStyle !== "macos" && current.blurStyle !== "liquid-native") {
            current.blurStyle = "macos";
            themeTabRoot.currentBlurStyle = "macos";
        }
        if (!current.blurBackground) {
            current.blurBackground = true;
            themeTabRoot.currentBlurBackground = true;
        }
        Config.setSetting("theme", current);
    }

    function updateLiquidGlassStyleSetting(val) {
        let nextStyle = (val === "crystal" || val === "prism") ? val : "soft";
        themeTabRoot.currentLiquidGlassStyle = nextStyle;
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.liquidGlassStyle = nextStyle;
        Config.setSetting("theme", current);
    }

    function updateLiquidGlassMergeSetting(val) {
        themeTabRoot.currentLiquidGlassMerge = Boolean(val);
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.liquidGlassMerge = Boolean(val);
        Config.setSetting("theme", current);
    }

    function updateLiquidGlassBarDockMergeSetting(val) {
        themeTabRoot.currentLiquidGlassBarDockMerge = Boolean(val);
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.liquidGlassBarDockMerge = Boolean(val);
        Config.setSetting("theme", current);
    }

    function updateChristmasDecorationsSetting(val) {
        themeTabRoot.currentChristmasDecorations = val;
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.christmasDecorations = val;
        if (val) {
            let restore = applyChristmasBarFaces(false);
            current.christmasBarRestore = restore;
            Config.setSetting("theme", current);
        } else {
            Config.setSetting("theme", current);
            restoreChristmasBarFaces();
        }
    }

    function applyChristmasBarFaces(persistRestore) {
        let restore = {};
        let bar = JSON.parse(JSON.stringify(Config.getSetting("bar", {}) || {}));
        let ids = BarModuleRegistry.moduleIds();
        for (let i = 0; i < ids.length; i++) {
            let t = BarModuleRegistry.types[ids[i]];
            let target = ids[i] === "workspaces" ? "christmas-2" : "christmas";
            if (!t.styleKey || !t.variants || !t.variants[target]) continue;
            let current = BarModuleRegistry.getModuleVariant(ids[i]);
            if (String(current).indexOf("christmas") === 0) continue;
            restore[t.styleKey] = { before: current, applied: target };
            bar[t.styleKey] = target;
        }
        themeTabRoot.christmasBarRestore = restore;
        if (persistRestore !== false) {
            let currentTheme = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
            currentTheme.christmasBarRestore = restore;
            Config.setSetting("theme", currentTheme);
        }
        Config.setSetting("bar", bar);
        return restore;
    }

    function restoreChristmasBarFaces() {
        let currentTheme = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        let restore = (currentTheme && currentTheme.christmasBarRestore) || themeTabRoot.christmasBarRestore || {};
        let bar = JSON.parse(JSON.stringify(Config.getSetting("bar", {}) || {}));
        let ids = BarModuleRegistry.moduleIds();
        for (let i = 0; i < ids.length; i++) {
            let t = BarModuleRegistry.types[ids[i]];
            if (!t || !t.styleKey) continue;
            let cur = String(bar[t.styleKey] || "");
            if (cur.indexOf("christmas") === 0) {
                let entry = restore[t.styleKey];
                let fallback = (entry && entry.before && String(entry.before).indexOf("christmas") !== 0)
                    ? entry.before
                    : (t.defaultVariant || "button");
                bar[t.styleKey] = fallback;
            }
        }
        themeTabRoot.christmasBarRestore = {};
        if (currentTheme && currentTheme.christmasBarRestore !== undefined) {
            delete currentTheme.christmasBarRestore;
            Config.setSetting("theme", currentTheme);
        }
        Config.setSetting("bar", bar);
    }

    function updateModeSetting(mode) {
        themeTabRoot.currentMode = mode;
        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.mode = mode;
        Config.setSetting("theme", current);
        AppTheming.requestColorSchemeSync();

        let wallpaper = themeTabRoot.currentWallpaperPath || Matugen.lastWallpaper;
        if (wallpaper && wallpaper !== "") {
            Matugen.generate(wallpaper, mode, current.schemeType);
        }
    }

    function applyPreset(modelData) {
        if (!modelData) return;

        let isMatugen = modelData.isMatugen === true;
        themeTabRoot.currentPreset = modelData.name;
        themeTabRoot.useMatugen = isMatugen;

        let current = Config.getSetting("theme", themeTabRoot.defaultThemeSettings);
        current.activePreset = modelData.name;
        current.matugen = isMatugen;
        if (!isMatugen) {
            current.colors = modelData.colors;
        }

        if (modelData.name === "Aurora Glass") {
            current.borderRadius = 14;
            current.elementOpacity = 88;
            current.blurBackground = true;
            current.blurStyle = "blur";
        }

        Config.setSetting("theme", current);
        AppTheming.requestColorSchemeSync();

        if (isMatugen) {
            if (typeof ThemeBackend !== "undefined") {
                let applied = (typeof ThemeBackend.applyMatugenColors === "function") && ThemeBackend.applyMatugenColors();
                if (!applied && themeTabRoot.matugenColors && Object.keys(themeTabRoot.matugenColors).length > 0) {
                    ThemeBackend.applyColorObject(themeTabRoot.matugenColors.colors || themeTabRoot.matugenColors);
                }
            }

            if (themeTabRoot.currentWallpaperPath && themeTabRoot.currentWallpaperPath !== "") {
                if (typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                    Matugen.generate(themeTabRoot.currentWallpaperPath, current.mode, current.schemeType);
                }
            } else if (typeof ThemeBackend !== "undefined") {
                ThemeBackend.reloadColors();
            }
        } else {
            if (typeof ThemeBackend !== "undefined" && typeof ThemeBackend.applyColorObject === "function") {
                ThemeBackend.applyColorObject(modelData.colors);
            }
            if (typeof Matugen !== "undefined" && typeof Matugen.generateFromStatic === "function") {
                Matugen.generateFromStatic(modelData.colors, current.mode);
            }
        }
    }

    property var currentPreviewLoader: null

    Component {
        id: dynamicFontLoaderComp
        FontLoader {}
    }

    Timer {
        id: fontLoadDelay
        interval: 100
        property string targetPath: ""
        onTriggered: {
            if (themeTabRoot.currentPreviewLoader) {
                themeTabRoot.currentPreviewLoader.destroy();
                themeTabRoot.currentPreviewLoader = null;
            }

            if (targetPath !== "") {
                themeTabRoot.currentPreviewLoader = dynamicFontLoaderComp.createObject(themeTabRoot, { source: "file://" + targetPath });
            }

            if (fontPickerLoader.item) fontPickerLoader.item.close();
        }
    }

    Process {
        id: fontInstallProcess
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text.trim();
                if (out !== "") {
                    let idx = out.indexOf('|');
                    if (idx !== -1) {
                        let fName = out.substring(0, idx).trim();
                        let fPath = out.substring(idx + 1).trim();

                        ThemeBackend.scanFonts();

                        themeTabRoot.currentFontFamily = fName;
                        themeTabRoot.updateFontSetting();

                        if (themeTabRoot.availableFonts.indexOf(fName) === -1) {
                            let arr = themeTabRoot.availableFonts.slice();
                            arr.push(fName);
                            themeTabRoot.availableFonts = arr;
                        }

                        fontLoadDelay.targetPath = fPath;
                        fontLoadDelay.start();
                    }
                }
            }
        }
    }

    function installFont(filePath, fileName) {
        if (!filePath || filePath.trim() === "" || !fileName || fileName.trim() === "") {
            return;
        }

        let userFontsPath = Caching.stateDir ? (Caching.stateDir + "/fonts") : (Caching.home + "/.local/state/serpantinum/fonts");
        let escapeBash = function(str) { return String(str).replace(/(["\\$`])/g, '\\$1'); };

        let script =
            "D=\"" + escapeBash(userFontsPath) + "\"; " +
            "B=\"" + escapeBash(fileName) + "\"; " +
            "S=\"" + escapeBash(filePath) + "\"; " +
            "mkdir -p \"$D\"; " +
            "if [ ! -f \"$D/$B\" ]; then cp \"$S\" \"$D/$B\"; fi; " +
            "F=\"$D/$B\"; " +
            "FAM=$(fc-query -f \"%{family}\" \"$F\" 2>/dev/null | cut -d, -f1); " +
            "if [ -z \"$FAM\" ]; then FAM=$(basename \"$F\" | sed 's/\\.[^.]*$//'); fi; " +
            "STL=$(fc-query -f \"%{style}\" \"$F\" 2>/dev/null | cut -d, -f1); " +
            "if [ -n \"$STL\" ] && [ \"$STL\" != \"Regular\" ]; then " +
                "echo \"$FAM $STL|$F\"; " +
            "else " +
                "echo \"$FAM|$F\"; " +
            "fi;";

        fontInstallProcess.command = ["bash", "-c", script];
        fontInstallProcess.running = true;
    }

    function openFontPicker() {
        fontPickerLoader.active = true;
        fontPickerLoader.item.openPicker();
    }

    Loader {
        id: fontPickerLoader
        active: false
        sourceComponent: FontPicker {
            rootObj: themeTabRoot.rootObj
            onFontSelected: function(filePath, fileName) {
                if (filePath && filePath.trim() !== "" && fileName && fileName.trim() !== "") {
                    themeTabRoot.installFont(filePath, fileName);
                }
            }
        }
    }
}