import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../"
import "../reusables"
import "../WindowRegistry.js" as WindowRegistry
import "./SearchProviders.js" as SearchProviders

PanelWindow {
    id: launcherWindow

    screen: LauncherController.screen

    WlrLayershell.namespace: "qs-applauncher"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: launcherWindow.isVisible
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region { item: topBarHole; intersection: Intersection.Xor }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) {
        return (typeof Scaler !== "undefined" && Scaler.s) ? Scaler.s(val) : val;
    }

    function closeLauncher() {
        LauncherController.hide();
    }

    property bool isVisible: LauncherController.isVisible
    readonly property bool christmasRunning: Festive.decorations && launcherWindow.visible && container.animProgress > 0.01
    readonly property real panelRadius: container.dynamicCornerRadius
    readonly property real cornerTopLeft: bgCard.topLeftRadius
    readonly property real cornerTopRight: bgCard.topRightRadius
    readonly property real cornerBottomLeft: bgCard.bottomLeftRadius
    readonly property real cornerBottomRight: bgCard.bottomRightRadius
    property int configRevision: 0
    property bool appsLoaded: false
    property real introItems: 0.0
    property int currentTabIndex: 0
    property string emojiCategory: "all"
    readonly property bool isGifMode: launcherWindow.currentTabIndex === 2 && launcherWindow.emojiCategory === "gif"
    readonly property var emojiCategories: [
        { id: "Smileys & Emotion", icon: "😀", label: "Smileys" },
        { id: "People & Body",     icon: "👋", label: "People" },
        { id: "Animals & Nature",  icon: "🐾", label: "Nature" },
        { id: "Food & Drink",      icon: "🍔", label: "Food" },
        { id: "Travel & Places",   icon: "✈️", label: "Travel" },
        { id: "Activities",        icon: "⚽", label: "Activity" },
        { id: "Objects",           icon: "💡", label: "Objects" },
        { id: "Symbols",           icon: "❤️", label: "Symbols" },
        { id: "Flags",             icon: "🚩", label: "Flags" }
    ]
    property bool gifLoading: false
    property string gifError: ""
    property string appViewMode: (typeof Config !== "undefined" && Config.getSetting("launcher", {}).viewMode === "list") ? "list" : "grid"
    readonly property bool isGridApps: launcherWindow.currentTabIndex === 0 && launcherWindow.appViewMode === "grid"
    property bool _suppressHideOnSave: false

    function setEmojiCategory(cat) {
        if (launcherWindow.emojiCategory === cat && !(cat === "gif" && launcherWindow.gifError !== "")) {
            launcherWindow.grabInputFocus();
            return;
        }
        launcherWindow.emojiCategory = cat;
        emojiDebounceTimer.stop();
        gifDebounceTimer.stop();
        if (cat === "gif") {
            executeGifSearch(searchInput.text);
        } else {
            executeEmojiFilter(searchInput.text);
        }
        launcherWindow.grabInputFocus();
    }

    function toggleAppViewMode() {
        let next = launcherWindow.appViewMode === "grid" ? "list" : "grid";
        launcherWindow.appViewMode = next;
        if (typeof Config !== "undefined") {
            launcherWindow._suppressHideOnSave = true;
            let cur = Object.assign({}, Config.getSetting("launcher", {}));
            cur.viewMode = next;
            Config.setSetting("launcher", cur);
        }
        launcherWindow.grabInputFocus();
    }

    property string tabAppsTitle: (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_applications", "Applications") : "Applications"
    property string tabFilesTitle: (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_files", "Files") : "Files"
    property string tabEmojisTitle: (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_emojis", "Emojis") : "Emojis"
    property string tabSongsTitle: (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_songs", "Find Song") : "Find Song"

    function saveLastTab() {
        if (lastTabWatcher.path !== "") {
            lastTabWatcher.setText(currentTabIndex + "\n");
        }
    }

    onCurrentTabIndexChanged: {
        saveLastTab();
        if (tabSwitch.currentIndex !== currentTabIndex) {
            tabSwitch.currentIndex = currentTabIndex;
        }
        if (currentTabIndex !== 3 && typeof songRecognizeLoader !== "undefined" && songRecognizeLoader.item) {
            songRecognizeLoader.item.stopListening();
        }
        if (currentTabIndex === 0) {
            executeFilter(searchInput.text);
        } else if (currentTabIndex === 1) {
            executeFileSearch(searchInput.text);
        } else if (currentTabIndex === 3) {
            // Song ID tab
        } else if (isGifMode) {
            executeGifSearch(searchInput.text);
        } else {
            executeEmojiFilter(searchInput.text);
        }
        launcherWindow.grabInputFocus();
    }

    FileView {
        id: lastTabWatcher
        path: (typeof Caching !== "undefined" && typeof Caching.getCacheDir === "function") ? (Caching.getCacheDir("launcher") + "/last_tab.txt") : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let val = text().trim();
                if (val !== "") {
                    let idx = parseInt(val);
                    if (!isNaN(idx) && (idx >= 0 && idx <= 3)) {
                        launcherWindow.currentTabIndex = idx;
                        tabSwitch.currentIndex = idx;
                    }
                }
            } catch(e) {}
        }
    }

    function getItemProgress(idx) {
        return 1.0;
    }

    function getItemOpacity(idx) {
        return 1.0;
    }

    function restartItemsIntro() {
        introItems = 1.0;
    }

    Component.onCompleted: {
        introItems = 1.0;
        if (smartRanking) {
            rankFetcher.running = true;
        }
        loadApps();
        appsLoaded = true;
        if (currentTabIndex === 0) {
            executeFilter("");
        } else if (currentTabIndex === 1) {
            executeFileSearch("");
        } else if (currentTabIndex === 3) {
            // Song ID tab
        } else if (isGifMode) {
            executeGifSearch("");
        } else {
            executeEmojiFilter("");
        }
        if (isVisible) {
            Qt.callLater(grabInputFocus);
            focusTimer.restart();
        }
    }

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() {
            if (launcherWindow._suppressHideOnSave) {
                launcherWindow._suppressHideOnSave = false;
                return;
            }
            LauncherController.hide();
            launcherWindow.configRevision++;
        }
    }

    Connections {
        target: (typeof I18n !== "undefined") ? I18n : null
        function onLanguageChanged() {
            launcherWindow.tabAppsTitle = (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_applications", "Applications") : "Applications";
            launcherWindow.tabFilesTitle = (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_files", "Files") : "Files";
            launcherWindow.tabEmojisTitle = (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_emojis", "Emojis") : "Emojis";
            launcherWindow.tabSongsTitle = (typeof I18n !== "undefined") ? I18n.t("applauncher.tab_songs", "Find Song") : "Find Song";
            if (launcherWindow.isVisible) {
                launcherWindow.loadApps();
                if (launcherWindow.currentTabIndex === 0) {
                    launcherWindow.executeFilter(searchInput.text);
                } else if (launcherWindow.currentTabIndex === 1) {
                    launcherWindow.executeFileSearch(searchInput.text);
                } else if (launcherWindow.currentTabIndex === 3) {
                    // Song ID tab
                } else if (launcherWindow.isGifMode) {
                    launcherWindow.executeGifSearch(searchInput.text);
                } else {
                    launcherWindow.executeEmojiFilter(searchInput.text);
                }
            } else {
                launcherWindow.appsLoaded = false;
            }
        }
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined") ? DesktopEntries : null
        function onApplicationsChanged() {
            if (launcherWindow.isVisible) {
                launcherWindow.loadApps();
                if (launcherWindow.currentTabIndex === 0) {
                    launcherWindow.executeFilter(searchInput.text);
                }
            } else {
                launcherWindow.appsLoaded = false;
            }
        }
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined" && DesktopEntries.applications) ? DesktopEntries.applications : null
        function onValuesChanged() {
            if (launcherWindow.isVisible) {
                launcherWindow.loadApps();
                if (launcherWindow.currentTabIndex === 0) {
                    launcherWindow.executeFilter(searchInput.text);
                }
            } else {
                launcherWindow.appsLoaded = false;
            }
        }
    }

    property var defaultLauncherSettings: ({
        "position": "top",
        "width": 600,
        "itemCount": 6,
        "terminalCommand": "kitty -e",
        "smartRanking": true,
        "searchProvider": "google"
    })

    property var rawLauncherSettings: {
        let dummy = configRevision;
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.launcher) {
            return Config.rawSettings.launcher;
        }
        if (typeof Config !== "undefined" && typeof Config.getSetting === "function") {
            return Config.getSetting("launcher", defaultLauncherSettings);
        }
        return defaultLauncherSettings;
    }

    property string launcherPosition: (rawLauncherSettings && rawLauncherSettings.position !== undefined) ? rawLauncherSettings.position : "top"
    property real customWidth: (rawLauncherSettings && rawLauncherSettings.width !== undefined && !isNaN(rawLauncherSettings.width) && rawLauncherSettings.width > 0) ? rawLauncherSettings.width : 600
    property int customItemCount: (rawLauncherSettings && rawLauncherSettings.itemCount !== undefined && !isNaN(rawLauncherSettings.itemCount) && rawLauncherSettings.itemCount > 0) ? rawLauncherSettings.itemCount : 6
    property string terminalCommand: (rawLauncherSettings && rawLauncherSettings.terminalCommand !== undefined) ? rawLauncherSettings.terminalCommand : "kitty -e"
    property string searchProvider: (rawLauncherSettings && rawLauncherSettings.searchProvider !== undefined) ? rawLauncherSettings.searchProvider : SearchProviders.DEFAULT_ID
    property bool smartRanking: (rawLauncherSettings && rawLauncherSettings.smartRanking !== undefined) ? rawLauncherSettings.smartRanking : true

    onSmartRankingChanged: {
        if (launcherWindow.isVisible) {
            loadApps();
            if (launcherWindow.currentTabIndex === 0) {
                executeFilter(searchInput.text);
            }
        } else {
            launcherWindow.appsLoaded = false;
        }
    }

    property var rawBarSettings: {
        let dummy = configRevision;
        return (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : ({});
    }

    property string barStyle: {
        let dummy = configRevision;
        if (typeof Config === "undefined" || !Config.rawSettings || !Config.rawSettings.bar) return "modular";
        let s = Config.rawSettings.bar.style;
        if (typeof s === "string") return s;
        if (s && typeof s === "object") {
            if (s.fill || s.mode === "fill") return "fill";
            if (s.solid || s.mode === "solid") return "solid";
        }
        return "modular";
    }

    property string barPosition: {
        let dummy = configRevision;
        if (typeof Config === "undefined" || !Config.rawSettings || !Config.rawSettings.bar) return "top";
        return Config.rawSettings.bar.position || "top";
    }

    property bool barAutohide: (rawBarSettings && rawBarSettings.autohide !== undefined) ? Boolean(rawBarSettings.autohide) : false

    readonly property bool isOsdFullscreen: (typeof OsdController !== "undefined") ? Boolean(OsdController.isFullscreen) : false

    readonly property bool isToplevelFullscreen: {
        try {
            if (typeof ToplevelManager !== "undefined" && ToplevelManager.activeToplevel && ToplevelManager.activeToplevel.fullscreen) {
                let atl = ToplevelManager.activeToplevel;
                if (atl.screens && atl.screens.length > 0) {
                    return atl.screens.indexOf(launcherWindow.screen) !== -1;
                }
                return true;
            }
        } catch (e) {}
        return false;
    }

    readonly property bool isHyprlandFullscreen: {
        try {
            if (typeof Hyprland !== "undefined" && Hyprland.focusedWorkspace) {
                return Boolean(Hyprland.focusedWorkspace.hasFullscreen || (Hyprland.activeToplevel && Hyprland.activeToplevel.fullscreen));
            }
        } catch (e) {}
        return false;
    }

    readonly property bool isFullscreenActive: isOsdFullscreen || isToplevelFullscreen || isHyprlandFullscreen

    readonly property bool isBarEffectivelyHidden: barAutohide || isFullscreenActive

    property real barHeight: {
        let dummy = configRevision;
        let v = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.height !== undefined) ? Number(Config.rawSettings.bar.height) : 40;
        if (isNaN(v)) v = 40;
        return Math.round(s(Math.max(28, Math.min(48, v))));
    }

    property real barInset: barHeight + (barStyle === "solid" && !barAutohide ? Math.round(s(4)) : 0)

    property bool isBarAttachable: barStyle === "solid" || barStyle === "fill"
    property bool barMatchesLauncher: isBarAttachable && (attachEdge === barPosition) && !isBarEffectivelyHidden

    property string attachEdge: launcherPosition
    property bool isSideAttached: attachEdge === "left" || attachEdge === "right"
    property bool isCentered: attachEdge === "center"

    onAttachEdgeChanged: {
        LauncherController.hide();
    }

    onBarStyleChanged: {
        LauncherController.hide();
    }

    onBarPositionChanged: {
        LauncherController.hide();
    }

    property real cornerRadius: ThemeBackend.borderRadius <= 16 ? ThemeBackend.borderRadius * 2 : Math.min(32, 32 - 16 * Math.exp(-(ThemeBackend.borderRadius - 16) / 12))
    property real outerCornerRadius: cornerRadius

    property real baseLauncherWidth: s(customWidth)
    property real collapsedCenterHeight: s(124)

    property real targetLauncherHeight: {
        // outer margins (16*2) + searchInput (40) + gap (8) + tabSwitch (32) + divider gap (10)
        let headerH = s(32) + s(40) + s(8) + s(32);
        if (currentTabIndex === 3) {
            return headerH + s(12) + Math.max(s(340), Math.min(customItemCount, 7) * s(54));
        }
        if (currentTabIndex === 2) {
            let subBarH = s(36);
            if (launcherWindow.isGifMode) {
                let gifRows = Math.max(3, Math.floor((customItemCount * 60) / 110));
                if (gifLoading || gifModel.count === 0) {
                    return headerH + subBarH + s(12) + (Math.min(3, gifRows) * s(110));
                }
                let totalGifRows = Math.ceil(gifModel.count / 3);
                return headerH + subBarH + s(12) + (Math.min(totalGifRows, gifRows) * s(110));
            }
            let totalRows = Math.ceil(emojiModel.count / 5);
            if (totalRows <= 0) {
                return headerH + subBarH + s(80);
            }
            return headerH + subBarH + s(12) + (Math.min(totalRows, customItemCount) * s(60));
        }
        if (launcherWindow.isGridApps) {
            if (appModel.count <= 0) return headerH + s(80);
            let gridCols = (typeof appGrid !== "undefined" && appGrid.cols > 0) ? appGrid.cols : 6;
            let totalRows = Math.ceil(appModel.count / gridCols);
            let maxRows = Math.max(1, Math.min(totalRows, Math.max(4, Math.floor((customItemCount * 54) / 78))));
            return headerH + s(20) + (maxRows * s(78));
        }
        let count = Math.min(appModel.count, customItemCount);
        if (count <= 0) {
            return headerH + s(80);
        }
        return headerH + s(12) + (count * s(54)) - s(6);
    }

    property real animatedLauncherHeight: targetLauncherHeight
    Behavior on animatedLauncherHeight {
        NumberAnimation {
            duration: 200
            easing.type: Easing.OutCubic
        }
    }

    visible: launcherReveal.active

    property var allApps: []
    property var usageRanks: ({ "focus": {}, "launch": {}, "context": {} })
    property bool isKeyboardNav: false
    property string pendingQuery: ""

    function grabInputFocus() {
        searchInput.forceActiveFocus();
        if (typeof searchInput.forceInputFocus === "function") {
            searchInput.forceInputFocus();
        }
    }

    Process {
        id: rankFetcher
        running: false
        command: ["serpantinum-core", "launcher", "rank"]

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0) {
                        launcherWindow.usageRanks = JSON.parse(this.text);
                        if (!launcherWindow.isVisible || appModel.count === 0) {
                            launcherWindow.loadApps();
                            launcherWindow.appsLoaded = true;
                            if (launcherWindow.currentTabIndex === 0) {
                                launcherWindow.executeFilter(searchInput.text);
                            }
                        }
                    }
                } catch(e) {}
            }
        }
    }


    Process {
        id: fileSearchProcess
        running: false
        command: []

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    if (this.text && this.text.trim().length > 0) {
                        let parsed = JSON.parse(this.text);
                        let items = [];
                        for (let i = 0; i < parsed.length; i++) {
                            let p = parsed[i];
                            items.push({
                                name: p.name,
                                description: p.path,
                                desktop_id: "",
                                icon: "",
                                fontIcon: launcherWindow.getFileFontIcon(p.name, p.isDir),
                                score: 0,
                                isCommand: false,
                                command: "",
                                isCalc: false,
                                isSearch: false,
                                searchUrl: "",
                                calcResult: "",
                                isWidget: false,
                                widgetTarget: "",
                                isFile: true,
                                filePath: p.path,
                                isDir: p.isDir
                            });
                        }
                        if (launcherWindow.currentTabIndex === 1) {
                            launcherWindow.applyModelItems(items);
                        }
                    } else if (launcherWindow.currentTabIndex === 1) {
                        launcherWindow.applyModelItems([]);
                    }
                } catch(e) {}
            }
        }
    }

    function getFileFontIcon(name, isDir) {
        if (isDir) return "󰉋";
        let ext = name.split(".").pop().toLowerCase();
        if (["png", "jpg", "jpeg", "webp", "gif", "svg"].indexOf(ext) !== -1) return "󰋩";
        if (["mp4", "mkv", "webm", "avi", "mov"].indexOf(ext) !== -1) return "󰕧";
        if (["mp3", "wav", "flac", "ogg", "m4a"].indexOf(ext) !== -1) return "󰎆";
        if (["zip", "tar", "gz", "xz", "7z", "rar", "bz2"].indexOf(ext) !== -1) return "󰛫";
        if (["pdf"].indexOf(ext) !== -1) return "󰈦";
        if (["js", "ts", "qml", "py", "sh", "rs", "c", "cpp", "h", "json", "html", "css", "nix"].indexOf(ext) !== -1) return "󰅩";
        if (["txt", "md", "doc", "docx", "odt"].indexOf(ext) !== -1) return "󰈙";
        return "󰈔";
    }

    Timer {
        id: focusTimer
        interval: 40
        repeat: false
        onTriggered: {
            if (launcherWindow.isVisible) {
                launcherWindow.grabInputFocus();
            }
        }
    }

    Timer {
        id: keyboardNavTimer
        interval: 500
        repeat: false
        onTriggered: {
            launcherWindow.isKeyboardNav = false;
        }
    }

    Timer {
        id: filterDebounceTimer
        interval: 60
        repeat: false
        onTriggered: {
            executeFilter(launcherWindow.pendingQuery);
        }
    }

    Timer {
        id: fileDebounceTimer
        interval: 80
        repeat: false
        onTriggered: {
            executeFileSearch(launcherWindow.pendingQuery);
        }
    }

    Timer {
        id: emojiDebounceTimer
        interval: 50
        repeat: false
        onTriggered: {
            executeEmojiFilter(launcherWindow.pendingQuery);
        }
    }

    Timer {
        id: gifDebounceTimer
        interval: 280
        repeat: false
        onTriggered: {
            executeGifSearch(launcherWindow.pendingQuery);
        }
    }

    onIsVisibleChanged: {
        if (isVisible) {
            tabSwitch.currentIndex = launcherWindow.currentTabIndex;
            introItems = 1.0;
            if (!launcherWindow.appsLoaded) {
                launcherWindow.loadApps();
                launcherWindow.appsLoaded = true;
            }
            let hadText = searchInput.text !== "";
            if (hadText) {
                searchInput.clear();
            }
            filterDebounceTimer.stop();
            fileDebounceTimer.stop();
            emojiDebounceTimer.stop();
            gifDebounceTimer.stop();
            if (launcherWindow.currentTabIndex === 0) {
                if (hadText || appModel.count === 0) {
                    executeFilter("");
                } else {
                    appList.resetScroll();
                    appList.currentIndex = 0;
                }
            } else if (launcherWindow.currentTabIndex === 1) {
                executeFileSearch("");
            } else if (launcherWindow.currentTabIndex === 3) {
                // Song ID tab
            } else if (launcherWindow.isGifMode) {
                if (hadText || gifModel.count === 0) {
                    executeGifSearch("");
                } else {
                    gifGrid.resetScroll();
                    gifGrid.currentIndex = 0;
                }
            } else {
                if (hadText || emojiModel.count === 0) {
                    executeEmojiFilter("");
                } else {
                    emojiGrid.resetScroll();
                    emojiGrid.currentIndex = 0;
                }
            }
            if (launcherWindow.smartRanking && !rankFetcher.running) {
                rankFetcher.running = true;
            }
            Qt.callLater(launcherWindow.grabInputFocus);
            focusTimer.restart();
        } else {
            filterDebounceTimer.stop();
            fileDebounceTimer.stop();
            emojiDebounceTimer.stop();
            gifDebounceTimer.stop();
            if (gifSearch) {
                gifSearch.abort();
                launcherWindow.gifLoading = false;
            }
            if (typeof songRecognizeLoader !== "undefined" && songRecognizeLoader.item) {
                songRecognizeLoader.item.stopListening();
            }
            focusTimer.stop();
            keyboardNavTimer.stop();
            if (fileSearchProcess.running) {
                fileSearchProcess.running = false;
            }
        }
    }

    function normalizeDecimalCommas(expr) {
        let out = "";
        let parens = [];
        for (let i = 0; i < expr.length; i++) {
            let ch = expr[i];
            if (ch === "(") {
                parens.push({ isPow: /pow\s*$/i.test(expr.substring(0, i)), commas: 0 });
            } else if (ch === ")") {
                parens.pop();
            } else if (ch === ",") {
                let top = parens.length > 0 ? parens[parens.length - 1] : null;
                if (top && top.isPow) {
                    if (++top.commas > 1) return null;
                    out += ch;
                    continue;
                }
                if (/\d/.test(expr[i - 1] || "") && /\d/.test(expr[i + 1] || "")) {
                    out += ".";
                    continue;
                }
                return null;
            }
            out += ch;
        }
        return out;
    }

    function evaluateMath(expr) {
        if (!expr) return null;
        let trimmed = expr.trim();
        if (trimmed.length === 0 || trimmed.startsWith(">")) return null;

        let normalized = normalizeDecimalCommas(trimmed);
        if (normalized === null) return null;

        let parsed = normalized
            .replace(/×/g, "*")
            .replace(/÷/g, "/")
            .replace(/\bpi\b/gi, "Math.PI")
            .replace(/\be\b/gi, "Math.E")
            .replace(/\bsqrt\b/gi, "Math.sqrt")
            .replace(/\bsin\b/gi, "Math.sin")
            .replace(/\bcos\b/gi, "Math.cos")
            .replace(/\btan\b/gi, "Math.tan")
            .replace(/\babs\b/gi, "Math.abs")
            .replace(/\blog\b/gi, "Math.log")
            .replace(/\bpow\b/gi, "Math.pow")
            .replace(/\^/g, "**");

        let testStr = parsed.replace(/Math\.(PI|E|sqrt|sin|cos|tan|abs|log|pow)/g, "");
        if (!/^[\d\s\+\-\*\/\%\(\)\.\,]+$/.test(testStr)) {
            return null;
        }

        if (!/[\+\-\*\/\%\^]/.test(trimmed) && !/\b(sqrt|sin|cos|tan|abs|log|pow|pi|e)\b/i.test(trimmed)) {
            return null;
        }

        try {
            let res = Function('"use strict"; return (' + parsed + ')')();
            if (typeof res === "number" && !isNaN(res) && isFinite(res)) {
                return Number(Math.round(res * 1e12) / 1e12).toString();
            }
        } catch (e) {
            return null;
        }
        return null;
    }

    function loadApps() {
        let arr = [];

        if (typeof DesktopEntries !== "undefined" && DesktopEntries.applications && DesktopEntries.applications.values) {
            let entries = DesktopEntries.applications.values;
            for (let i = 0; i < entries.length; i++) {
                let e = entries[i];
                if (e.noDisplay) continue;

                let score = 0;
                if (launcherWindow.smartRanking) {
                    let wmclassLower = (e.startupClass || "").toLowerCase();
                    let idLower = e.id.toLowerCase();
                    let baseName = idLower.endsWith(".desktop") ? idLower.slice(0, -8) : idLower;
                    let appNameLower = (e.name || "").toLowerCase();

                    let f_score = usageRanks.focus[wmclassLower] || 0;
                    if (f_score === 0) f_score = usageRanks.focus[baseName] || 0;
                    if (f_score === 0) f_score = usageRanks.focus[appNameLower] || 0;

                    let l_score = usageRanks.launch[e.name] || 0;

                    let c_score = (usageRanks.context && usageRanks.context[wmclassLower]) || 0;
                    if (c_score === 0) c_score = (usageRanks.context && usageRanks.context[baseName]) || 0;
                    if (c_score === 0) c_score = (usageRanks.context && usageRanks.context[appNameLower]) || 0;

                    score = f_score + l_score + (0.5 * c_score);
                }

                arr.push({
                    name: e.name,
                    description: e.comment || "",
                    searchTerms: [e.genericName || ""].concat(e.keywords || []).join(" ").toLowerCase(),
                    desktop_id: e.id,
                    icon: e.icon || "",
                    fontIcon: "",
                    score: score,
                    isCommand: false,
                    command: "",
                    isCalc: false,
                    isSearch: false,
                    searchUrl: "",
                    calcResult: "",
                    isWidget: false,
                    widgetTarget: "",
                    isFile: false,
                    filePath: "",
                    isDir: false
                });
            }
        }

        let widgetList = (typeof WindowRegistry !== "undefined" && WindowRegistry.getWidgetLauncherEntries)
            ? WindowRegistry.getWidgetLauncherEntries(typeof I18n !== "undefined" ? I18n : null)
            : [];

        for (let j = 0; j < widgetList.length; j++) {
            let w = widgetList[j];
            let wScore = 0;
            if (launcherWindow.smartRanking) {
                wScore = (usageRanks.launch && (usageRanks.launch[w.id] || usageRanks.launch[w.name] || usageRanks.launch["qs-widget-" + w.id])) || 0;
            }
            arr.push({
                name: w.name,
                description: w.description || "",
                desktop_id: "qs-widget-" + w.id,
                icon: w.icon || "",
                fontIcon: w.fontIcon || "",
                score: wScore,
                isCommand: false,
                command: "",
                isCalc: false,
                isSearch: false,
                searchUrl: "",
                calcResult: "",
                isWidget: true,
                widgetTarget: w.id,
                isFile: false,
                filePath: "",
                isDir: false
            });
        }

        arr.sort(function(a, b) {
            if (launcherWindow.smartRanking && a.score !== b.score) {
                return b.score - a.score;
            }
            return a.name.localeCompare(b.name);
        });

        let unique = {};
        let finalArr = [];
        for (let i = 0; i < arr.length; i++) {
            if (!unique[arr[i].name]) {
                unique[arr[i].name] = true;
                finalArr.push(arr[i]);
            }
        }

        launcherWindow.allApps = finalArr;
    }

    ListModel {
        id: appModel
    }

    ListModel {
        id: emojiModel
    }

    ListModel {
        id: gifModel
    }

    function filterApps(query) {
        launcherWindow.pendingQuery = query;
        filterDebounceTimer.restart();
    }

    function filterFiles(query) {
        launcherWindow.pendingQuery = query;
        fileDebounceTimer.restart();
    }

    function filterEmojis(query) {
        launcherWindow.pendingQuery = query;
        emojiDebounceTimer.restart();
    }

    function filterGifs(query) {
        launcherWindow.pendingQuery = query;
        gifDebounceTimer.restart();
    }

    property var emojiSearch: null
    property var gifSearch: null

    function ensureEmojiSearch() {
        if (!emojiSearch) {
            let component = Qt.createComponent(Qt.resolvedUrl("EmojiSearch.qml"));
            if (component.status === Component.Ready) {
                emojiSearch = component.createObject(launcherWindow);
            } else {
                console.warn("Failed to load emoji search:", component.errorString());
            }
        }
        return emojiSearch;
    }

    function ensureGifSearch() {
        if (!gifSearch) {
            let component = Qt.createComponent(Qt.resolvedUrl("GifSearch.qml"));
            if (component.status === Component.Ready) {
                gifSearch = component.createObject(launcherWindow);
            } else {
                console.warn("Failed to load gif search:", component.errorString());
            }
        }
        return gifSearch;
    }

    function executeEmojiFilter(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let search = ensureEmojiSearch();
        let q = query ? query.trim() : "";
        let lim = q === "" ? 0 : 150;
        let results = search ? search.search(q, lim, launcherWindow.emojiCategory) : [];
        applyEmojiModelItems(results);
    }

    function executeGifSearch(query, forceRefresh) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let gs = ensureGifSearch();
        if (!gs) {
            launcherWindow.gifLoading = false;
            launcherWindow.gifError = "Failed to initialize GIF search";
            return;
        }
        let q = query ? query.trim() : "";
        if (forceRefresh) {
            gs.clearCacheKey(q);
        }
        launcherWindow.gifError = "";
        launcherWindow.gifLoading = true;
        gs.search(q, 30, function(results, err) {
            launcherWindow.gifLoading = false;
            launcherWindow.gifError = err || "";
            applyGifModelItems(results || []);
        });
    }

    function applyGifModelItems(items) {
        gifModel.clear();
        for (let i = 0; i < items.length; i++) {
            let it = items[i];
            gifModel.append({
                gifId: it.gifId || "",
                title: it.title || "GIF",
                previewUrl: it.previewUrl || "",
                originalUrl: it.originalUrl || "",
                pageUrl: it.pageUrl || ""
            });
        }
        if (typeof gifGrid !== "undefined") {
            gifGrid.resetScroll();
            gifGrid.currentIndex = gifModel.count > 0 ? 0 : -1;
        }
    }

    function applyEmojiModelItems(filtered) {
        let minCount = Math.min(emojiModel.count, filtered.length);
        for (let i = 0; i < minCount; i++) {
            let cur = emojiModel.get(i);
            let target = filtered[i];
            if (cur.emoji !== target.emoji || cur.name !== target.name || cur.category !== target.category) {
                emojiModel.set(i, {
                    emoji: target.emoji,
                    name: target.name,
                    category: target.category,
                    keywordsText: target.keywords ? target.keywords.join(", ") : ""
                });
            }
        }

        if (emojiModel.count > filtered.length) {
            emojiModel.remove(filtered.length, emojiModel.count - filtered.length);
        } else if (emojiModel.count < filtered.length) {
            for (let i = emojiModel.count; i < filtered.length; i++) {
                let target = filtered[i];
                emojiModel.append({
                    emoji: target.emoji,
                    name: target.name,
                    category: target.category,
                    keywordsText: target.keywords ? target.keywords.join(", ") : ""
                });
            }
        }

        emojiGrid.resetScroll();
        if (emojiModel.count > 0) {
            emojiGrid.currentIndex = 0;
        } else {
            emojiGrid.currentIndex = -1;
        }
    }

    function executeFileSearch(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();
        if (fileSearchProcess.running) {
            fileSearchProcess.running = false;
        }
        fileSearchProcess.command = ["serpantinum-core", "launcher", "files", query ? query.trim() : ""];
        fileSearchProcess.running = true;
    }

    function isSubsequence(sub, str) {
        let i = 0;
        let j = 0;
        while (i < sub.length && j < str.length) {
            if (sub[i] === str[j]) {
                i++;
            }
            j++;
        }
        return i === sub.length;
    }

    function applyModelItems(filtered) {
        let minCount = Math.min(appModel.count, filtered.length);
        for (let i = 0; i < minCount; i++) {
            let cur = appModel.get(i);
            let target = filtered[i];
            if (cur.name !== target.name
                || cur.desktop_id !== target.desktop_id
                || cur.description !== target.description
                || cur.icon !== target.icon
                || cur.fontIcon !== target.fontIcon
                || cur.score !== target.score
                || cur.command !== target.command
                || cur.calcResult !== target.calcResult
                || cur.isCommand !== target.isCommand
                || cur.isCalc !== target.isCalc
                || cur.isSearch !== target.isSearch
                || cur.searchUrl !== target.searchUrl
                || cur.isWidget !== target.isWidget
                || cur.widgetTarget !== target.widgetTarget
                || cur.isFile !== target.isFile
                || cur.filePath !== target.filePath
                || cur.isDir !== target.isDir) {
                appModel.set(i, target);
            }
        }

        if (appModel.count > filtered.length) {
            for (let i = appModel.count - 1; i >= filtered.length; i--) {
                appModel.remove(i);
            }
        } else if (appModel.count < filtered.length) {
            for (let i = appModel.count; i < filtered.length; i++) {
                appModel.append(filtered[i]);
            }
        }

        appList.resetScroll();

        if (appModel.count > 0) {
            appList.currentIndex = 0;
        } else {
            appList.currentIndex = -1;
        }
    }

    function executeFilter(query) {
        launcherWindow.isKeyboardNav = false;
        if (keyboardNavTimer.running) keyboardNavTimer.stop();

        let rawTrimmed = query.trim();
        let q = query.toLowerCase().trim();
        let filtered = [];

        if (rawTrimmed.startsWith(">")) {
            let cmd = rawTrimmed.substring(1).trim();
            if (cmd.length > 0) {
                filtered.push({
                    name: "> " + cmd,
                    description: typeof I18n !== "undefined" ? I18n.t("applauncher.command_run", { cmd: cmd }) : ("Execute command: " + cmd),
                    desktop_id: "",
                    icon: "",
                    fontIcon: "󰆍",
                    score: 10000000,
                    isCommand: true,
                    command: cmd,
                    isCalc: false,
                    isSearch: false,
                    searchUrl: "",
                    calcResult: "",
                    isWidget: false,
                    widgetTarget: "",
                    isFile: false,
                    filePath: "",
                    isDir: false
                });
            } else {
                filtered.push({
                    name: "> ...",
                    description: typeof I18n !== "undefined" ? I18n.t("applauncher.command_hint") : "Type a command to execute",
                    desktop_id: "",
                    icon: "",
                    fontIcon: "󰆍",
                    score: 10000000,
                    isCommand: false,
                    command: "",
                    isCalc: false,
                    isSearch: false,
                    searchUrl: "",
                    calcResult: "",
                    isWidget: false,
                    widgetTarget: "",
                    isFile: false,
                    filePath: "",
                    isDir: false
                });
            }
        }

        if (rawTrimmed.startsWith("?")) {
            let term = rawTrimmed.substring(1).trim();
            let provider = SearchProviders.find(launcherWindow.searchProvider);
            filtered.push({
                name: term.length > 0 ? "? " + term : "? ...",
                description: term.length > 0
                    ? (typeof I18n !== "undefined" ? I18n.t("applauncher.search_run", { provider: provider.name }) : ("Search " + provider.name))
                    : (typeof I18n !== "undefined" ? I18n.t("applauncher.search_hint", { provider: provider.name }) : "Type to search the web"),
                desktop_id: "",
                icon: "",
                fontIcon: "󰖟",
                score: 10000000,
                isCommand: false,
                command: "",
                isCalc: false,
                isSearch: term.length > 0,
                searchUrl: term.length > 0 ? SearchProviders.urlFor(launcherWindow.searchProvider, term) : "",
                calcResult: "",
                isWidget: false,
                widgetTarget: "",
                isFile: false,
                filePath: "",
                isDir: false
            });
            applyModelItems(filtered);
            return;
        }

        let mathResult = evaluateMath(rawTrimmed);
        if (mathResult !== null) {
            filtered.push({
                name: rawTrimmed + " = " + mathResult,
                description: typeof I18n !== "undefined" ? I18n.t("applauncher.calc_result") : "Calculation result (Enter to copy)",
                desktop_id: "",
                icon: "",
                fontIcon: "󰃬",
                score: 9000000,
                isCommand: false,
                command: "",
                isCalc: true,
                isSearch: false,
                searchUrl: "",
                calcResult: mathResult,
                isWidget: false,
                widgetTarget: "",
                isFile: false,
                filePath: "",
                isDir: false
            });
        }

        for (let i = 0; i < allApps.length; i++) {
            let app = allApps[i];
            let nameLower = app.name ? app.name.toLowerCase() : "";
            let descLower = app.description ? app.description.toLowerCase() : "";
            let termsLower = app.searchTerms || "";

            let matchQuality = 0;
            let matches = false;

            if (q.length === 0) {
                matches = true;
            } else if (!rawTrimmed.startsWith(">")) {
                if (nameLower === q) {
                    matchQuality = 100000;
                    matches = true;
                } else if (nameLower.startsWith(q)) {
                    matchQuality = 50000;
                    matches = true;
                } else if (nameLower.includes(q)) {
                    matchQuality = 10000;
                    matches = true;
                } else if (descLower.includes(q)) {
                    matchQuality = 5000;
                    matches = true;
                } else if (termsLower.includes(q)) {
                    matchQuality = 3000;
                    matches = true;
                } else if (isSubsequence(q, nameLower)) {
                    matchQuality = 1000;
                    matches = true;
                }
            }

            if (matches) {
                filtered.push({
                    name: app.name,
                    description: app.description,
                    desktop_id: app.desktop_id,
                    icon: app.icon,
                    fontIcon: app.fontIcon || "",
                    score: app.score + matchQuality,
                    isCommand: false,
                    command: "",
                    isCalc: false,
                    isSearch: false,
                    searchUrl: "",
                    calcResult: "",
                    isWidget: app.isWidget || false,
                    widgetTarget: app.widgetTarget || "",
                    isFile: false,
                    filePath: "",
                    isDir: false
                });
            }
        }

        if (q.length > 0) {
            filtered.sort(function(a, b) {
                if (a.score !== b.score) {
                    return b.score - a.score;
                }
                return a.name.localeCompare(b.name);
            });
        }

        applyModelItems(filtered);
    }

    function activateIndex(index) {
        if (index < 0 || index >= appModel.count) return;
        let item = appModel.get(index);
        if (!item) return;

        if (item.isFile) {
            let script = "p=\"$1\"\n"
                + "if [ -d \"$p\" ]; then\n"
                + "  xdg-open \"$p\"\n"
                + "  exit 0\n"
                + "fi\n"
                + "mime=$(xdg-mime query filetype \"$p\" 2>/dev/null)\n"
                + "handler=\"\"\n"
                + "if [ -n \"$mime\" ]; then\n"
                + "  handler=$(xdg-mime query default \"$mime\" 2>/dev/null)\n"
                + "fi\n"
                + "if [ -n \"$handler\" ]; then\n"
                + "  xdg-open \"$p\" 2>/dev/null && exit 0\n"
                + "fi\n"
                + "if command -v ski >/dev/null 2>&1; then\n"
                + "  ski \"$p\" >/dev/null 2>&1 &\n"
                + "else\n"
                + "  xdg-open \"$(dirname \"$p\")\" >/dev/null 2>&1 &\n"
                + "fi";
            Quickshell.execDetached(["bash", "-c", script, "_", item.filePath]);
            closeLauncher();
            return;
        }

        if (item.isSearch) {
            if (item.searchUrl) Quickshell.execDetached(["xdg-open", item.searchUrl]);
            closeLauncher();
            return;
        }

        if (item.isCommand) {
            if (item.command && item.command.trim().length > 0) {
                let term = launcherWindow.terminalCommand ? launcherWindow.terminalCommand.trim() : "";
                let fullCmd = term !== "" ? (term + " " + item.command) : item.command;
                Quickshell.execDetached(["bash", "-c", fullCmd]);
            }
            closeLauncher();
            return;
        }

        if (item.isCalc) {
            Quickshell.execDetached(["wl-copy", "--", item.calcResult]);
            closeLauncher();
            return;
        }

        if (item.isWidget) {
            launchWidget(item.name, item.widgetTarget);
            return;
        }

        launchApp(item.name, item.desktop_id);
    }

    function activateEmoji(index) {
        if (index < 0 || index >= emojiModel.count) return;
        let item = emojiModel.get(index);
        if (!item) return;
        Quickshell.execDetached(["wl-copy", "--", item.emoji]);
        closeLauncher();
    }

    function activateGif(index, copyUrlOnly) {
        if (index < 0 || index >= gifModel.count) return;
        let item = gifModel.get(index);
        if (!item) return;
        let url = item.originalUrl || item.previewUrl;
        if (!url) return;
        if (copyUrlOnly) {
            Quickshell.execDetached(["wl-copy", "--", url]);
        } else {
            let cacheDir = (typeof Caching !== "undefined" && typeof Caching.getCacheDir === "function")
                ? (Caching.getCacheDir("launcher") + "/gifs")
                : "/tmp/serpantinum-gifs";
            let safeId = String(item.gifId || "gif").replace(/[^A-Za-z0-9_-]/g, "_");
            Quickshell.execDetached([
                "bash",
                "-c",
                "mkdir -p \"$2\" && f=\"$2/$3.gif\" && ([ -s \"$f\" ] || curl -fsSL --max-time 10 \"$1\" -o \"$f\") && wl-copy --type image/gif < \"$f\" || wl-copy -- \"$1\"",
                "_",
                url,
                cacheDir,
                safeId
            ]);
        }
        closeLauncher();
    }

    function launchWidget(widgetName, widgetTarget) {
        if (Caching.qsDir) {
            Quickshell.execDetached(["bash", Caching.qsDir + "/../scripts/qs_manager.sh", "open", widgetTarget]);
        } else {
            Quickshell.execDetached(["qs_manager", "open", widgetTarget]);
        }
        closeLauncher();
    }

    function launchApp(appName, desktopId) {
        let entry = DesktopEntries.byId(desktopId);
        let idLow = String(desktopId || "").toLowerCase();
        if (idLow === "rstudio" || idLow === "rstudio.desktop" || String(appName || "").toLowerCase() === "rstudio") {
            Quickshell.execDetached(["/usr/lib/rstudio/rstudio", "--no-sandbox", "--ozone-platform-hint=auto"]);
        } else if (entry) {
            if (entry.runInTerminal && entry.command && entry.command.length > 0) {
                Quickshell.execDetached(["kitty", "-e"].concat(entry.command));
            } else {
                entry.execute();
            }
        }
        if (Caching.qsDir) {
            Quickshell.execDetached(["serpantinum-core", "launcher", "log", appName]);
        }
        closeLauncher();
    }

    Item {
        id: topBarHole

        property int barThickness: launcherWindow.barInset
        property string bp: launcherWindow.barPosition
        property bool activeBar: !launcherWindow.isBarEffectivelyHidden

        x: {
            if (!activeBar) return 0;
            if (bp === "left") return 0;
            if (bp === "right") return launcherWindow.width - barThickness;
            return 0;
        }

        y: {
            if (!activeBar) return 0;
            if (bp === "top") return 0;
            if (bp === "bottom") return launcherWindow.height - barThickness;
            return 0;
        }

        width: {
            if (!activeBar) return 0;
            if (bp === "left" || bp === "right") return barThickness;
            return launcherWindow.width;
        }

        height: {
            if (!activeBar) return 0;
            if (bp === "top" || bp === "bottom") return barThickness;
            return launcherWindow.height;
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: launcherWindow.isVisible
        onClicked: closeLauncher()
    }

    AttachedSurface {
        kind: "launcher"
        visible: container.animProgress > 0.001 && container.width > 0 && container.height > 0
        opacity: container.opacity
        rects: [{ x: container.x, y: container.y, w: container.width, h: container.height, r: [bgCard.topLeftRadius, bgCard.topRightRadius, bgCard.bottomRightRadius, bgCard.bottomLeftRadius] }]
        filletRadius: launcherWindow.isCentered ? 0 : container.dynamicCornerRadius
        attachTo: launcherWindow.barMatchesLauncher ? ["bar"] : []
        publishShape: launcherWindow.barMatchesLauncher
        edges: (launcherWindow.isCentered || launcherWindow.barMatchesLauncher) ? [] : [launcherWindow.attachEdge]
    }

    Item {
        id: container

        MouseArea {
            anchors.fill: parent
        }

        SpringProgress {
            id: launcherReveal
            open: launcherWindow.isVisible
            openDuration: 280
            closeDuration: launcherWindow.isCentered ? 170 : 140
        }

        readonly property real animProgress: launcherReveal.value

        property real dynamicCornerRadius: Math.round(Math.max(0, Math.min(launcherWindow.outerCornerRadius, (launcherWindow.isSideAttached ? width : height) * 0.5)))

        x: {
            if (launcherWindow.attachEdge === "left") {
                return launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
            }
            if (launcherWindow.attachEdge === "right") {
                let offset = launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
                return (launcherWindow.width - offset) - width;
            }
            return Math.floor((launcherWindow.width - width) / 2);
        }

        y: {
            if (launcherWindow.attachEdge === "top") {
                return launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
            }
            if (launcherWindow.attachEdge === "bottom") {
                let offset = launcherWindow.barMatchesLauncher ? launcherWindow.barInset : 0;
                return (launcherWindow.height - offset) - height;
            }
            return Math.floor((launcherWindow.height - height) / 2);
        }

        width: launcherWindow.isSideAttached
               ? Math.round(launcherWindow.baseLauncherWidth * animProgress)
               : Math.round(launcherWindow.baseLauncherWidth)

        height: {
            if (launcherWindow.isCentered) {
                let baseH = launcherWindow.collapsedCenterHeight;
                let targetH = Math.max(baseH, launcherWindow.animatedLauncherHeight);
                return baseH + (targetH - baseH) * animProgress;
            }
            if (!launcherWindow.isSideAttached) {
                return launcherWindow.animatedLauncherHeight * animProgress;
            }
            return launcherWindow.animatedLauncherHeight;
        }

        opacity: launcherWindow.isCentered
                 ? Math.max(0.0, Math.min(1.0, animProgress * 1.5))
                 : ((launcherWindow.isVisible || animProgress > 0.001) ? 1.0 : 0.0)

        transformOrigin: Item.Center

        Rectangle {
            id: bgCard
            anchors.fill: parent
            radius: container.dynamicCornerRadius
            readonly property bool flatCorners: !launcherWindow.isCentered
            topLeftRadius: (flatCorners && (launcherWindow.attachEdge === "top" || launcherWindow.attachEdge === "left")) ? 0 : container.dynamicCornerRadius
            topRightRadius: (flatCorners && (launcherWindow.attachEdge === "top" || launcherWindow.attachEdge === "right")) ? 0 : container.dynamicCornerRadius
            bottomLeftRadius: (flatCorners && (launcherWindow.attachEdge === "bottom" || launcherWindow.attachEdge === "left")) ? 0 : container.dynamicCornerRadius
            bottomRightRadius: (flatCorners && (launcherWindow.attachEdge === "bottom" || launcherWindow.attachEdge === "right")) ? 0 : container.dynamicCornerRadius
            // Keep the launcher readable while letting the compositor's
            // backdrop blur show through in every non-festive mode.
            color: Qt.alpha(ThemeBackend.base, ThemeBackend.glassActive ? 0.30 : 0.62)
            border.width: launcherWindow.isCentered ? 1 : 0
            border.color: Qt.alpha(ThemeBackend.text, 0.16)
            clip: true

            readonly property var activeTabSegment: {
                let opts = tabSwitch.options;
                let count = opts ? opts.length : 0;
                let idx = tabSwitch.currentIndex;
                let totalW = tabSwitch.width;
                if (count <= 0 || idx < 0 || idx >= count || totalW <= 0) {
                    return { x: 0, w: 0 };
                }
                let alloc = tabSwitch.allocatedWidths;
                let hasAlloc = alloc && alloc.length === count;
                let segW = hasAlloc ? alloc[idx] : (totalW / count);
                let before = 0;
                for (let i = 0; i < idx; i++) {
                    before += hasAlloc ? alloc[i] : (totalW / count);
                }
                let segX = I18n.rtl ? Math.max(0, totalW - before - segW) : before;
                return { x: segX, w: segW };
            }

            Loader {
                id: christmasUnderLoader
                anchors.fill: parent
                z: 0
                active: Festive.decorations
                sourceComponent: Component {
                    LauncherChristmasUnder {
                        host: launcherWindow
                    }
                }
            }

            Loader {
                id: searchGlowLoader
                z: 1
                active: Festive.decorations
                visible: contentContainer.visible && searchInput.visible && contentContainer.height >= searchInput.height
                readonly property real cu: Math.max(0.5, searchInput.height / 36)
                width: searchInput.width + 48 * cu
                height: searchInput.height + 32 * cu
                x: contentContainer.x + searchInput.x + (searchInput.width - width) / 2
                y: contentContainer.y + searchInput.y + (searchInput.height - height) / 2
                sourceComponent: Component {
                    LauncherControlGlow {
                        anchors.fill: parent
                        targetWidth: searchInput.width
                        targetHeight: searchInput.height
                        padX: 48 * searchGlowLoader.cu
                        padY: 32 * searchGlowLoader.cu
                        tintColor: searchInput.hasFocus
                            ? Qt.tint(Festive.gold, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.22))
                            : Festive.green
                        active: searchInput.hasFocus
                        running: launcherWindow.christmasRunning
                        peakAlpha: 0.38
                        midAlpha: 0.17
                    }
                }
            }

            Loader {
                id: switchGlowLoader
                z: 1
                active: Festive.decorations
                visible: contentContainer.visible && tabSwitch.visible && contentContainer.height >= (searchInput.height + tabSwitch.height + launcherWindow.s(8))
                readonly property real cu: Math.max(0.5, tabSwitch.height / 28)
                property real glideX: bgCard.activeTabSegment.x
                property real glideW: bgCard.activeTabSegment.w
                Behavior on glideX { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                Behavior on glideW { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
                width: glideW + 44 * cu
                height: tabSwitch.height + 28 * cu
                x: contentContainer.x + tabSwitch.x + glideX - 22 * cu
                y: contentContainer.y + tabSwitch.y - 14 * cu
                sourceComponent: Component {
                    LauncherControlGlow {
                        anchors.fill: parent
                        targetWidth: switchGlowLoader.glideW
                        targetHeight: tabSwitch.height
                        padX: 44 * switchGlowLoader.cu
                        padY: 28 * switchGlowLoader.cu
                        tintColor: Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.28))
                        active: true
                        running: launcherWindow.christmasRunning
                        peakAlpha: 0.4
                        midAlpha: 0.18
                    }
                }
            }

            Item {
                id: contentContainer
                z: 2
                anchors.fill: parent
                anchors.margins: launcherWindow.s(16)
                visible: width > 0 && height > 0
                opacity: Math.max(0.0, Math.min(1.0, (container.animProgress - 0.15) / 0.85))
                clip: true

                readonly property bool isSearchAtBottom: launcherWindow.attachEdge === "bottom"
                readonly property real emojiSubBarHeight: launcherWindow.currentTabIndex === 2 ? launcherWindow.s(36) : 0

                Input {
                    id: searchInput
                    z: 10
                    focus: true
                    unfocusOnOutsideClick: false
                    Keys.priority: Keys.BeforeItem
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom ? Math.max(0, parent.height - height) : 0
                    height: launcherWindow.s(40)

                    leadingIcon: "󰍉"
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.glassActive ? 0.32 : 0.85
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.45)
                    cornerRadius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(10))
                    horizontalPadding: launcherWindow.s(12)
                    fontPixelSize: launcherWindow.s(13)
                    charSpacing: 1

                    placeholderText: {
                        if (launcherWindow.currentTabIndex === 1) {
                            return typeof I18n !== "undefined" ? I18n.t("applauncher.placeholder_files", "Search files or enter path...") : "Search files or enter path...";
                        } else if (launcherWindow.currentTabIndex === 3) {
                            return typeof I18n !== "undefined" ? I18n.t("applauncher.placeholder_songs", "Press Enter to listen, or filter history...") : "Press Enter to listen, or filter history...";
                        } else if (launcherWindow.isGifMode) {
                            return typeof I18n !== "undefined" ? I18n.t("applauncher.placeholder_gifs", "Search GIFs...") : "Search GIFs...";
                        } else if (launcherWindow.currentTabIndex === 2) {
                            return typeof I18n !== "undefined" ? I18n.t("applauncher.placeholder_emojis", "Search emojis by name or keyword...") : "Search emojis by name or keyword...";
                        }
                        return typeof I18n !== "undefined" ? I18n.t("applauncher.placeholder", "Start with > for a command...") : "Start with > for a command...";
                    }
                    showClearButton: true

                    onHasFocusChanged: {
                        if (!searchInput.hasFocus && launcherWindow.isVisible) {
                            if (launcherWindow.isGifMode) {
                                gifGrid.forceActiveFocus();
                            } else if (launcherWindow.currentTabIndex === 2) {
                                emojiGrid.forceActiveFocus();
                            } else if (launcherWindow.currentTabIndex === 3) {
                                if (songRecognizeLoader.item) songRecognizeLoader.item.forceActiveFocus();
                            } else {
                                appList.forceActiveFocus();
                            }
                        }
                    }

                    onTextEdited: function(newText) {
                        if (launcherWindow.currentTabIndex === 0) {
                            filterApps(newText);
                        } else if (launcherWindow.currentTabIndex === 1) {
                            filterFiles(newText);
                        } else if (launcherWindow.currentTabIndex === 3) {
                            // Bound to songRecognizeView.filterText
                        } else if (launcherWindow.isGifMode) {
                            filterGifs(newText);
                        } else {
                            filterEmojis(newText);
                        }
                    }
                    onCleared: {
                        if (launcherWindow.currentTabIndex === 0) {
                            filterApps("");
                        } else if (launcherWindow.currentTabIndex === 1) {
                            filterFiles("");
                        } else if (launcherWindow.currentTabIndex === 3) {
                            // Bound to songRecognizeView.filterText
                        } else if (launcherWindow.isGifMode) {
                            filterGifs("");
                        } else {
                            filterEmojis("");
                        }
                    }

                    Keys.onTabPressed: function(event) {
                        launcherWindow.currentTabIndex = (launcherWindow.currentTabIndex + 1) % 4;
                        tabSwitch.currentIndex = launcherWindow.currentTabIndex;
                        event.accepted = true;
                    }
                    Keys.onBacktabPressed: function(event) {
                        launcherWindow.currentTabIndex = (launcherWindow.currentTabIndex + 3) % 4;
                        tabSwitch.currentIndex = launcherWindow.currentTabIndex;
                        event.accepted = true;
                    }
                    Keys.onDownPressed: function(event) {
                        launcherWindow.isKeyboardNav = true;
                        keyboardNavTimer.restart();
                        if (launcherWindow.isGifMode) {
                            if (gifModel.count > 0) {
                                if (gifGrid.currentIndex + 3 < gifModel.count) {
                                    gifGrid.currentIndex += 3;
                                } else if (gifGrid.currentIndex < gifModel.count - 1) {
                                    gifGrid.currentIndex = gifModel.count - 1;
                                }
                            }
                        } else if (launcherWindow.currentTabIndex === 2) {
                            if (emojiGrid.currentIndex + 5 < emojiModel.count) {
                                emojiGrid.currentIndex += 5;
                            } else if (emojiGrid.currentIndex < emojiModel.count - 1) {
                                emojiGrid.currentIndex = emojiModel.count - 1;
                            }
                        } else {
                            if (appList.currentIndex < appModel.count - 1) {
                                appList.currentIndex++;
                            }
                        }
                        event.accepted = true;
                    }
                    Keys.onUpPressed: function(event) {
                        launcherWindow.isKeyboardNav = true;
                        keyboardNavTimer.restart();
                        if (launcherWindow.isGifMode) {
                            if (gifGrid.currentIndex >= 3) {
                                gifGrid.currentIndex -= 3;
                            }
                        } else if (launcherWindow.currentTabIndex === 2) {
                            if (emojiGrid.currentIndex >= 5) {
                                emojiGrid.currentIndex -= 5;
                            }
                        } else {
                            if (appList.currentIndex > 0) {
                                appList.currentIndex--;
                            }
                        }
                        event.accepted = true;
                    }
                    Keys.onLeftPressed: function(event) {
                        if (launcherWindow.isGifMode) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (gifGrid.currentIndex > 0) {
                                gifGrid.currentIndex--;
                            }
                            event.accepted = true;
                        } else if (launcherWindow.currentTabIndex === 2) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (emojiGrid.currentIndex > 0) {
                                emojiGrid.currentIndex--;
                            }
                            event.accepted = true;
                        }
                    }
                    Keys.onRightPressed: function(event) {
                        if (launcherWindow.isGifMode) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (gifGrid.currentIndex < gifModel.count - 1) {
                                gifGrid.currentIndex++;
                            }
                            event.accepted = true;
                        } else if (launcherWindow.currentTabIndex === 2) {
                            launcherWindow.isKeyboardNav = true;
                            keyboardNavTimer.restart();
                            if (emojiGrid.currentIndex < emojiModel.count - 1) {
                                emojiGrid.currentIndex++;
                            }
                            event.accepted = true;
                        }
                    }
                    Keys.onReturnPressed: function(event) {
                        if (launcherWindow.currentTabIndex === 3) {
                            if (songRecognizeLoader.item) songRecognizeLoader.item.toggleListening();
                        } else if (launcherWindow.isGifMode) {
                            activateGif(gifGrid.currentIndex, false);
                        } else if (launcherWindow.currentTabIndex === 2) {
                            activateEmoji(emojiGrid.currentIndex);
                        } else {
                            activateIndex(appList.currentIndex);
                        }
                        event.accepted = true;
                    }
                    Keys.onEscapePressed: function(event) {
                        closeLauncher();
                        event.accepted = true;
                    }
                }

                Switch {
                    id: tabSwitch
                    z: 10
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.rightMargin: launcherWindow.currentTabIndex === 0 ? launcherWindow.s(40) : 0
                    y: contentContainer.isSearchAtBottom
                       ? (searchInput.y - height - launcherWindow.s(8))
                       : (searchInput.y + searchInput.height + launcherWindow.s(8))
                    height: launcherWindow.s(32)
                    cornerRadius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(10))
                    fontPixelSize: launcherWindow.s(11)
                    baseColor: ThemeBackend.surface0
                    bgOpacity: ThemeBackend.glassActive ? 0.28 : 0.85
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    options: [launcherWindow.tabAppsTitle, launcherWindow.tabFilesTitle, launcherWindow.tabEmojisTitle, launcherWindow.tabSongsTitle]
                    currentIndex: launcherWindow.currentTabIndex
                    onValueChanged: function(index, value) {
                        launcherWindow.currentTabIndex = index;
                    }
                    onToggled: function(index) {
                        launcherWindow.currentTabIndex = index;
                    }
                }

                Rectangle {
                    id: viewModeBtn
                    z: 10
                    visible: launcherWindow.currentTabIndex === 0
                    anchors.right: parent.right
                    y: tabSwitch.y
                    width: launcherWindow.s(34)
                    height: tabSwitch.height
                    radius: tabSwitch.cornerRadius
                    color: viewModeMa.containsMouse
                        ? Qt.alpha(ThemeBackend.mauve, 0.24)
                        : Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.28 : 0.85)
                    border.width: 1
                    border.color: viewModeMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.6) : Qt.alpha(ThemeBackend.text, 0.08)

                    Behavior on color { ColorAnimation { duration: 130 } }

                    Text {
                        anchors.centerIn: parent
                        text: launcherWindow.appViewMode === "grid" ? "󰕲" : "󰕰"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: launcherWindow.s(16)
                        color: viewModeMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.text
                    }

                    MouseArea {
                        id: viewModeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: launcherWindow.toggleAppViewMode()
                    }
                }

                Item {
                    id: emojiCategoryBar
                    z: 9
                    visible: launcherWindow.currentTabIndex === 2
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: launcherWindow.s(30)
                    y: contentContainer.isSearchAtBottom
                       ? (tabSwitch.y - height - launcherWindow.s(6))
                       : (tabSwitch.y + tabSwitch.height + launcherWindow.s(6))

                    Rectangle {
                        id: allPill
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height
                        width: allLabel.implicitWidth + launcherWindow.s(20)
                        radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(8))
                        readonly property bool isActive: launcherWindow.emojiCategory === "all"
                        color: isActive
                            ? ThemeBackend.mauve
                            : (allPillMa.containsMouse
                                ? Qt.alpha(ThemeBackend.surface1, 0.75)
                                : Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.30 : 0.72))
                        border.width: 1
                        border.color: isActive ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.08)

                        Behavior on color { ColorAnimation { duration: 130 } }

                        Text {
                            id: allLabel
                            anchors.centerIn: parent
                            text: typeof I18n !== "undefined" ? I18n.t("applauncher.category_all", "All") : "All"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: launcherWindow.s(11)
                            font.bold: allPill.isActive
                            color: allPill.isActive ? ThemeBackend.crust : ThemeBackend.text
                        }

                        MouseArea {
                            id: allPillMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: launcherWindow.setEmojiCategory("all")
                        }
                    }

                    ListView {
                        id: categoryListView
                        anchors.left: allPill.right
                        anchors.right: gifPill.left
                        anchors.leftMargin: launcherWindow.s(6)
                        anchors.rightMargin: launcherWindow.s(6)
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        orientation: ListView.Horizontal
                        spacing: launcherWindow.s(5)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: launcherWindow.emojiCategories

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: event => {
                                let delta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                                    ? event.angleDelta.x
                                    : event.angleDelta.y;
                                let maxX = Math.max(0, categoryListView.contentWidth - categoryListView.width);
                                categoryListView.contentX = Math.max(0, Math.min(maxX, categoryListView.contentX - delta * 0.5));
                                event.accepted = true;
                            }
                        }

                        delegate: Rectangle {
                            id: catPill
                            height: categoryListView.height
                            width: catRow.implicitWidth + launcherWindow.s(14)
                            radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(8))
                            readonly property bool isActive: launcherWindow.emojiCategory === modelData.id
                            color: isActive
                                ? ThemeBackend.mauve
                                : (catPillMa.containsMouse
                                    ? Qt.alpha(ThemeBackend.surface1, 0.75)
                                    : Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.30 : 0.72))
                            border.width: 1
                            border.color: isActive ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.08)

                            Behavior on color { ColorAnimation { duration: 130 } }

                            RowLayout {
                                id: catRow
                                anchors.centerIn: parent
                                spacing: launcherWindow.s(4)

                                Text {
                                    text: modelData.icon
                                    font.pixelSize: launcherWindow.s(12)
                                }

                                Text {
                                    text: modelData.label
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: launcherWindow.s(11)
                                    font.bold: catPill.isActive
                                    color: catPill.isActive ? ThemeBackend.crust : ThemeBackend.text
                                }
                            }

                            MouseArea {
                                id: catPillMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    launcherWindow.setEmojiCategory(modelData.id);
                                    categoryListView.positionViewAtIndex(index, ListView.Contain);
                                }
                            }
                        }
                    }

                    Rectangle {
                        id: gifPill
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: parent.height
                        width: gifRow.implicitWidth + launcherWindow.s(18)
                        radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(8))
                        readonly property bool isActive: launcherWindow.emojiCategory === "gif"
                        color: isActive
                            ? ThemeBackend.mauve
                            : (gifPillMa.containsMouse
                                ? Qt.alpha(ThemeBackend.surface1, 0.75)
                                : Qt.alpha(ThemeBackend.surface0, ThemeBackend.glassActive ? 0.30 : 0.72))
                        border.width: 1
                        border.color: isActive ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.08)

                        Behavior on color { ColorAnimation { duration: 130 } }

                        RowLayout {
                            id: gifRow
                            anchors.centerIn: parent
                            spacing: launcherWindow.s(4)

                            Text {
                                text: "󰵸"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: launcherWindow.s(13)
                                color: gifPill.isActive ? ThemeBackend.crust : ThemeBackend.mauve
                            }

                            Text {
                                text: typeof I18n !== "undefined" ? I18n.t("applauncher.category_gif", "GIF") : "GIF"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: launcherWindow.s(11)
                                font.bold: true
                                color: gifPill.isActive ? ThemeBackend.crust : ThemeBackend.text
                            }
                        }

                        MouseArea {
                            id: gifPillMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: launcherWindow.setEmojiCategory("gif")
                        }
                    }
                }

                Rectangle {
                    id: sectionDivider
                    z: 5
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: launcherWindow.s(4)
                    anchors.rightMargin: launcherWindow.s(4)
                    height: 1
                    y: contentContainer.isSearchAtBottom
                       ? (tabSwitch.y - contentContainer.emojiSubBarHeight - launcherWindow.s(6))
                       : (tabSwitch.y + tabSwitch.height + contentContainer.emojiSubBarHeight + launcherWindow.s(6))
                    color: Qt.alpha(ThemeBackend.text, 0.08)
                }

                Item {
                    id: listContainer
                    z: 1
                    anchors.left: parent.left
                    anchors.right: parent.right
                    y: contentContainer.isSearchAtBottom ? 0 : (tabSwitch.y + tabSwitch.height + contentContainer.emojiSubBarHeight + launcherWindow.s(12))
                    height: contentContainer.isSearchAtBottom
                            ? Math.max(0, tabSwitch.y - contentContainer.emojiSubBarHeight - launcherWindow.s(12))
                            : Math.max(0, parent.height - y)
                    clip: true

                    NumberAnimation {
                        id: scrollAnim
                        target: appList
                        property: "contentY"
                        duration: 180
                        easing.type: Easing.OutCubic
                    }

                    Item {
                        id: highlightGlassLayer
                        visible: ThemeBackend.liquidGlass && appList.visible && morphHighlight.visible
                        width: appList.width
                        height: morphHighlight.height
                        x: morphHighlight.x
                        y: morphHighlight.y - appList.contentY
                        opacity: morphHighlight.opacity

                        readonly property bool isMoving: Math.abs(morphHighlight.y - morphHighlight.targetY) > 0.5
                        property real lift: (highlightLayerGlass.active && isMoving) ? 1.0 : 0.0
                        Behavior on lift { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        transform: Scale {
                            origin.x: highlightGlassLayer.width / 2
                            origin.y: highlightGlassLayer.height / 2
                            xScale: 1.0 + 0.012 * highlightGlassLayer.lift
                            yScale: 1.0 + 0.06 * highlightGlassLayer.lift
                        }

                        GlassFill {
                            id: highlightLayerGlass
                            anchors.fill: parent
                            radius: morphHighlight.radius
                            forceOpaque: true
                            tintColor: ThemeBackend.text
                            tintAmount: 0
                            tintStrength: 1.0
                            press: 0.6 + 0.4 * highlightGlassLayer.lift
                        }
                    }

                    HoverHandler {
                        id: listHover
                        enabled: appList.visible
                    }

                    ListView {
                        id: appList
                        anchors.fill: parent
                        visible: launcherWindow.currentTabIndex < 2 && !launcherWindow.isGridApps
                        clip: true
                        model: appModel
                        spacing: launcherWindow.s(6)
                        currentIndex: 0
                        pressDelay: 0
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: launcherWindow.s(600)
                        highlightFollowsCurrentItem: false

                        Keys.forwardTo: [searchInput]

                        Keys.onPressed: function(event) {
                            if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                                launcherWindow.grabInputFocus();
                                searchInput.text += event.text;
                                event.accepted = true;
                            }
                        }

                        function getItemY(idx) {
                            return idx * (launcherWindow.s(48) + spacing);
                        }

                        function resetScroll() {
                            scrollAnim.stop();
                            contentY = 0;
                        }

                        property bool scrolling: false

                        Timer {
                            id: scrollSettleTimer
                            interval: 150
                            onTriggered: appList.scrolling = false
                        }

                        function refreshHover() {
                            if (!listHover.hovered || !visible) {
                                hoverItem = null;
                                return;
                            }
                            const px = contentX + listHover.point.position.x;
                            const py = contentY + listHover.point.position.y;
                            const item = itemAt(px, py) || itemAt(px, py - spacing);
                            hoverItem = (item && !item.isSelected) ? item : null;
                        }

                        onCountChanged: refreshHover()

                        readonly property point cursorPos: listHover.point.position
                        onCursorPosChanged: refreshHover()

                        Connections {
                            target: listHover
                            function onHoveredChanged() { appList.refreshHover(); }
                        }

                        onContentYChanged: {
                            scrolling = true;
                            scrollSettleTimer.restart();
                            refreshHover();
                            if (contentY < 0 && !moving && !flicking) {
                                contentY = 0;
                            }
                        }

                        function ensureVisible(idx, animated) {
                            if (idx < 0 || appModel.count === 0) return;
                            let itemH = launcherWindow.s(48);
                            let step = itemH + spacing;
                            let itemTop = idx * step;
                            let itemBottom = itemTop + itemH;

                            let curContentY = scrollAnim.running ? scrollAnim.to : contentY;
                            let totalH = Math.max(0, appModel.count * step - spacing);
                            let maxScroll = Math.max(0, totalH - height);
                            let newContentY = curContentY;

                            if (itemTop < curContentY) {
                                newContentY = itemTop;
                            } else if (itemBottom > curContentY + height) {
                                newContentY = itemBottom - height;
                            }

                            newContentY = Math.max(0, Math.min(maxScroll, newContentY));

                            if (Math.abs(newContentY - contentY) > 0.5) {
                                if (animated) {
                                    scrollAnim.stop();
                                    scrollAnim.from = contentY;
                                    scrollAnim.to = newContentY;
                                    scrollAnim.start();
                                } else {
                                    scrollAnim.stop();
                                    contentY = newContentY;
                                }
                            }
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0) {
                                ensureVisible(currentIndex, launcherWindow.isKeyboardNav);
                            }
                            refreshHover();
                        }

                        property Item hoverItem: null

                        GlassLens {
                            id: rowHoverLens
                            parent: appList.contentItem
                            z: -1
                            instant: appList.scrolling
                            targetX: appList.hoverItem ? appList.hoverItem.x : 0
                            targetY: appList.hoverItem ? appList.hoverItem.y : 0
                            targetWidth: appList.hoverItem ? appList.hoverItem.width : 0
                            targetHeight: appList.hoverItem ? appList.hoverItem.height : 0
                            radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(10))
                            tintColor: ThemeBackend.surface0
                            tintAmount: 0.3
                            shadow: 0
                            restPress: 0.2
                            magnify: launcherWindow.s(4)
                            press: appList.hoverItem && appList.hoverItem.pressed ? 0.8 : 0
                        }

                        Rectangle {
                            id: morphHighlight
                            parent: appList.contentItem
                            z: 0
                            visible: opacity > 0.001
                            opacity: (appList.count > 0 && appList.currentIndex >= 0) ? 1.0 : 0.0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 140
                                    easing.type: Easing.OutCubic
                                }
                            }
                            x: 0
                            width: appList.width
                            height: launcherWindow.s(48)
                            radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(10))
                            color: ThemeBackend.liquidGlass ? "transparent" : (Festive.decorations ? Festive.green : ThemeBackend.mauve)

                            Loader {
                                anchors.fill: parent
                                active: Festive.decorations
                                sourceComponent: Component {
                                    LauncherHighlightDecor {
                                        u: launcherWindow.s(1)
                                        radius: morphHighlight.radius
                                        running: launcherWindow.christmasRunning
                                    }
                                }
                            }

                            property real targetY: (appList.currentIndex >= 0 && appModel.count > 0)
                                                   ? appList.getItemY(appList.currentIndex)
                                                   : 0
                            y: targetY

                            Behavior on y {
                                NumberAnimation {
                                    duration: 170
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        delegate: Item {
                            id: delegateRoot
                            width: ListView.view ? ListView.view.width : 0
                            height: launcherWindow.s(48)
                            clip: false
                            z: 1

                            property bool isSelected: index === appList.currentIndex
                            readonly property bool pressed: ma.pressed
                            Component.onDestruction: {
                                if (appList.hoverItem === delegateRoot) appList.hoverItem = null;
                            }

                            Item {
                                id: delegateContent
                                anchors.fill: parent

                                scale: ma.pressed ? 0.985 : 1.0
                                Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(10))
                                    color: (ThemeBackend.liquidGlass || rowHoverGlass.active) ? "transparent" : ThemeBackend.surface0
                                    opacity: ma.containsMouse && !delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? 1.0 : 0.55) : 0

                                    GlassFill {
                                        id: rowHoverGlass
                                        anchors.fill: parent
                                        radius: parent.radius
                                        allowed: ma.containsMouse && !delegateRoot.isSelected && !rowHoverLens.glassActive
                                        tintColor: ThemeBackend.surface0
                                        tintAmount: 0.3
                                        press: ma.pressed ? 0.8 : 0.2
                                    }
                                    Behavior on opacity { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                                }

                                RowLayout {
                                    layoutDirection: I18n.layoutDirection
                                    anchors.fill: parent
                                    anchors.topMargin: launcherWindow.s(6)
                                    anchors.bottomMargin: launcherWindow.s(6)
                                    anchors.leftMargin: launcherWindow.s(10)
                                    anchors.rightMargin: launcherWindow.s(10)
                                    spacing: launcherWindow.s(12)

                                    transform: Translate {
                                        x: delegateRoot.isSelected ? (I18n.rtl ? -launcherWindow.s(3) : launcherWindow.s(3)) : 0
                                        Behavior on x {
                                            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Item {
                                        id: delegateIconArea
                                        Layout.preferredWidth: launcherWindow.s(34)
                                        Layout.preferredHeight: launcherWindow.s(34)
                                        Layout.alignment: Qt.AlignVCenter

                                        readonly property real boxRadius: launcherWindow.s(9)
                                        readonly property real boxPadding: launcherWindow.s(5)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: parent.boxRadius
                                            color: iconBoxGlass.active
                                                   ? "transparent"
                                                   : (delegateRoot.isSelected
                                                      ? Qt.alpha(ThemeBackend.crust, 0.22)
                                                      : Qt.alpha(ThemeBackend.surface1, 0.65))
                                            border.width: 1
                                            border.color: delegateRoot.isSelected
                                                          ? Qt.alpha(ThemeBackend.crust, 0.14)
                                                          : Qt.alpha(ThemeBackend.text, 0.06)

                                            GlassFill {
                                                id: iconBoxGlass
                                                anchors.fill: parent
                                                radius: parent.radius
                                                forceClear: delegateRoot.isSelected
                                                tintColor: delegateRoot.isSelected ? ThemeBackend.text : ThemeBackend.surface2
                                                tintAmount: delegateRoot.isSelected ? 0.1 : 0.3
                                            }

                                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                        }

                                        Rectangle {
                                            id: iconContainer
                                            anchors.fill: parent
                                            anchors.margins: parent.boxPadding
                                            radius: Math.max(0, parent.boxRadius - parent.boxPadding)
                                            color: "transparent"
                                            clip: true

                                            Image {
                                                id: delegateIcon
                                                anchors.fill: parent
                                                property bool failedLoad: false
                                                cache: true

                                                visible: (!model.fontIcon || model.fontIcon === "") && source !== "" && status === Image.Ready && !failedLoad

                                                source: {
                                                    if (model.fontIcon && model.fontIcon !== "") return "";
                                                    let ic = model.icon || "";
                                                    if (!ic) return "";
                                                    if (ic.startsWith("file://") || ic.startsWith("image://") || ic.startsWith("http://") || ic.startsWith("https://")) return ic;
                                                    if (ic.startsWith("/")) return "file://" + ic;

                                                    let baseName = ic.replace(/\.(png|svg|xpm|ico)$/i, "");
                                                    if (typeof Quickshell !== "undefined" && typeof Quickshell.iconPath === "function") {
                                                        let resolved = Quickshell.iconPath(ic) || Quickshell.iconPath(baseName);
                                                        if (resolved && resolved.length > 0) {
                                                            return resolved.startsWith("/") ? ("file://" + resolved) : resolved;
                                                        }
                                                    }

                                                    return "image://icon/" + baseName;
                                                }

                                                sourceSize: Qt.size(64, 64)
                                                fillMode: Image.PreserveAspectFit
                                                asynchronous: true
                                                smooth: true
                                                mipmap: true

                                                onStatusChanged: {
                                                    if (status === Image.Error) {
                                                        failedLoad = true;
                                                    }
                                                }
                                            }

                                            Text {
                                                id: delegateFontIcon
                                                anchors.centerIn: parent
                                                visible: !delegateIcon.visible
                                                text: {
                                                    if (model.fontIcon && model.fontIcon !== "") return model.fontIcon;
                                                    if (model.isCalc) return "󰃬";
                                                    if (model.isCommand) return "󰆍";
                                                    return "󰵆";
                                                }
                                                font.family: ThemeBackend.iconFont
                                                font.pixelSize: launcherWindow.s(16)
                                                color: delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust) : ThemeBackend.subtext0
                                                verticalAlignment: Text.AlignVCenter
                                                horizontalAlignment: Text.AlignHCenter

                                                Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: launcherWindow.s(2)

                                        Text {
                                            id: delegateText
                                            Layout.fillWidth: true
                                            text: model.name
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: launcherWindow.s(13)
                                            font.weight: delegateRoot.isSelected ? Font.Bold : Font.Medium
                                            color: delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust) : ThemeBackend.text
                                            horizontalAlignment: I18n.textAlignment
                                            elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter

                                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                        }

                                        Text {
                                            id: delegateDesc
                                            Layout.fillWidth: true
                                            visible: model.description !== undefined && model.description !== null && model.description !== ""
                                            text: model.description || ""
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: launcherWindow.s(10)
                                            font.weight: Font.Normal
                                            color: delegateRoot.isSelected ? (ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust) : ThemeBackend.subtext0
                                            horizontalAlignment: I18n.textAlignment
                                            opacity: delegateRoot.isSelected ? 0.85 : 0.72
                                            elide: Text.ElideRight
                                            verticalAlignment: Text.AlignVCenter

                                            Behavior on color { ColorAnimation { duration: 140; easing.type: Easing.OutCubic } }
                                        }
                                    }

                                    Rectangle {
                                        id: enterHintBadge
                                        Layout.alignment: Qt.AlignVCenter
                                        Layout.rightMargin: launcherWindow.s(2)
                                        implicitWidth: launcherWindow.s(24)
                                        implicitHeight: launcherWindow.s(22)
                                        radius: launcherWindow.s(6)
                                        color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.text, 0.16) : Qt.alpha(ThemeBackend.crust, 0.18)
                                        opacity: delegateRoot.isSelected ? 1.0 : 0.0
                                        visible: opacity > 0.01

                                        Behavior on opacity { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

                                        Text {
                                            anchors.centerIn: parent
                                            text: "↵"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: launcherWindow.s(11)
                                            font.weight: Font.Bold
                                            color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust
                                        }
                                    }
                                }

                                MouseArea {
                                    id: ma
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        launcherWindow.isKeyboardNav = false;
                                        appList.currentIndex = index;
                                        activateIndex(index);
                                    }
                                }
                            }
                        }
                    }

                    GridView {
                        id: appGrid
                        anchors.fill: parent
                        anchors.margins: launcherWindow.s(4)
                        visible: launcherWindow.isGridApps
                        clip: true
                        model: appModel
                        readonly property int cols: Math.max(6, Math.floor(width / launcherWindow.s(82)))
                        cellWidth: Math.max(launcherWindow.s(74), Math.floor(width / cols))
                        cellHeight: launcherWindow.s(78)
                        currentIndex: appList.currentIndex
                        pressDelay: 0
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: launcherWindow.s(400)
                        highlightFollowsCurrentItem: false

                        Keys.forwardTo: [searchInput]

                        Connections {
                            target: appList
                            function onCurrentIndexChanged() {
                                if (launcherWindow.isGridApps && appList.currentIndex >= 0 && launcherWindow.isKeyboardNav) {
                                    appGrid.positionViewAtIndex(appList.currentIndex, GridView.Contain);
                                }
                            }
                        }

                        delegate: Item {
                            id: gridItem
                            width: appGrid.cellWidth
                            height: appGrid.cellHeight
                            readonly property bool isSelected: appList.currentIndex === index
                            readonly property bool showLabel: gridMa.containsMouse || isSelected

                            Column {
                                anchors.centerIn: parent
                                spacing: launcherWindow.s(4)
                                width: parent.width - launcherWindow.s(6)

                                Rectangle {
                                    id: gridIconBox
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: launcherWindow.s(44)
                                    height: launcherWindow.s(44)
                                    radius: launcherWindow.s(12)
                                    color: gridItem.isSelected
                                        ? Qt.alpha(ThemeBackend.mauve, 0.24)
                                        : (gridMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.85) : Qt.alpha(ThemeBackend.surface0, 0.55))
                                    border.width: gridItem.isSelected ? 1.5 : 1
                                    border.color: gridItem.isSelected
                                        ? ThemeBackend.mauve
                                        : (gridMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.5) : Qt.alpha(ThemeBackend.text, 0.08))

                                    scale: gridMa.pressed ? 0.92 : (gridItem.showLabel ? 1.07 : 1.0)
                                    Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                    Behavior on border.color { ColorAnimation { duration: 140 } }

                                    Image {
                                        id: gridImg
                                        anchors.centerIn: parent
                                        width: launcherWindow.s(26)
                                        height: launcherWindow.s(26)
                                        property bool failedLoad: false
                                        cache: true
                                        visible: (!model.fontIcon || model.fontIcon === "") && source !== "" && status === Image.Ready && !failedLoad
                                        source: {
                                            if (model.fontIcon && model.fontIcon !== "") return "";
                                            let ic = model.icon || "";
                                            if (!ic) return "";
                                            if (ic.startsWith("file://") || ic.startsWith("image://") || ic.startsWith("http://") || ic.startsWith("https://")) return ic;
                                            if (ic.startsWith("/")) return "file://" + ic;
                                            let baseName = ic.replace(/\.(png|svg|xpm|ico)$/i, "");
                                            if (typeof Quickshell !== "undefined" && typeof Quickshell.iconPath === "function") {
                                                let resolved = Quickshell.iconPath(ic) || Quickshell.iconPath(baseName);
                                                if (resolved && resolved.length > 0) {
                                                    return resolved.startsWith("/") ? ("file://" + resolved) : resolved;
                                                }
                                            }
                                            return "image://icon/" + baseName;
                                        }
                                        sourceSize: Qt.size(64, 64)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        smooth: true
                                        mipmap: true
                                        onStatusChanged: if (status === Image.Error) failedLoad = true
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !gridImg.visible
                                        text: {
                                            if (model.fontIcon && model.fontIcon !== "") return model.fontIcon;
                                            if (model.isCalc) return "󰃬";
                                            if (model.isCommand) return "󰆍";
                                            return "󰵆";
                                        }
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: launcherWindow.s(20)
                                        color: gridItem.isSelected ? ThemeBackend.mauve : ThemeBackend.text
                                        verticalAlignment: Text.AlignVCenter
                                        horizontalAlignment: Text.AlignHCenter
                                    }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: model.name || ""
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: launcherWindow.s(10)
                                    font.bold: gridItem.isSelected
                                    color: gridItem.isSelected ? ThemeBackend.mauve : (gridMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext1)
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    opacity: gridItem.showLabel ? 1.0 : 0.85
                                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                }
                            }

                            MouseArea {
                                id: gridMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    launcherWindow.isKeyboardNav = false;
                                    appList.currentIndex = index;
                                }
                                onClicked: {
                                    launcherWindow.isKeyboardNav = false;
                                    appList.currentIndex = index;
                                    activateIndex(index);
                                }
                            }
                        }
                    }

                    Item {
                        anchors.centerIn: parent
                        visible: launcherWindow.currentTabIndex < 2 && appModel.count === 0
                        width: parent.width
                        height: launcherWindow.s(64)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: launcherWindow.s(4)
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "󰍉"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: launcherWindow.s(22)
                                color: ThemeBackend.subtext0
                                opacity: 0.65
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: launcherWindow.currentTabIndex === 1
                                      ? (typeof I18n !== "undefined" ? I18n.t("applauncher.no_files_found", "No matching files") : "No matching files")
                                      : (typeof I18n !== "undefined" ? I18n.t("applauncher.no_results", "No results found") : "No results found")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: launcherWindow.s(12)
                                color: ThemeBackend.subtext0
                                opacity: 0.8
                            }
                        }
                    }

                    GridView {
                        id: emojiGrid
                        anchors.fill: parent
                        visible: launcherWindow.currentTabIndex === 2 && !launcherWindow.isGifMode
                        clip: true
                        model: emojiModel
                        cellWidth: width / 5
                        cellHeight: launcherWindow.s(60)
                        currentIndex: 0
                        pressDelay: 0
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: launcherWindow.s(400)
                        highlightFollowsCurrentItem: false

                        Keys.forwardTo: [searchInput]

                        Keys.onPressed: function(event) {
                            if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                                launcherWindow.grabInputFocus();
                                searchInput.text += event.text;
                                event.accepted = true;
                            }
                        }

                        function resetScroll() {
                            emojiScrollAnim.stop();
                            contentY = 0;
                        }

                        onContentYChanged: {
                            if (contentY < 0 && !moving && !flicking) {
                                contentY = 0;
                            }
                        }

                        function ensureVisible(idx, animated) {
                            if (idx < 0 || emojiModel.count === 0) return;
                            let row = Math.floor(idx / 5);
                            let rowH = cellHeight;
                            let itemTop = row * rowH;
                            let itemBottom = itemTop + rowH;

                            let curContentY = emojiScrollAnim.running ? emojiScrollAnim.to : contentY;
                            let totalRows = Math.ceil(emojiModel.count / 5);
                            let totalH = Math.max(0, totalRows * rowH);
                            let maxScroll = Math.max(0, totalH - height);
                            let newContentY = curContentY;

                            if (itemTop < curContentY) {
                                newContentY = itemTop;
                            } else if (itemBottom > curContentY + height) {
                                newContentY = itemBottom - height;
                            }

                            newContentY = Math.max(0, Math.min(maxScroll, newContentY));

                            if (Math.abs(newContentY - contentY) > 0.5) {
                                if (animated) {
                                    emojiScrollAnim.stop();
                                    emojiScrollAnim.from = contentY;
                                    emojiScrollAnim.to = newContentY;
                                    emojiScrollAnim.start();
                                } else {
                                    emojiScrollAnim.stop();
                                    contentY = newContentY;
                                }
                            }
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0) {
                                ensureVisible(currentIndex, launcherWindow.isKeyboardNav);
                            }
                        }

                        GlassLens {
                            id: emojiLens
                            z: -1
                            readonly property bool valid: emojiGrid.currentIndex >= 0 && emojiGrid.currentIndex < emojiGrid.count
                            targetX: valid ? (emojiGrid.currentIndex % 5) * emojiGrid.cellWidth + launcherWindow.s(3) : 0
                            targetY: valid ? Math.floor(emojiGrid.currentIndex / 5) * emojiGrid.cellHeight + launcherWindow.s(3) : 0
                            targetWidth: valid ? Math.max(0, emojiGrid.cellWidth - launcherWindow.s(6)) : 0
                            targetHeight: valid ? Math.max(0, emojiGrid.cellHeight - launcherWindow.s(6)) : 0
                            radius: ThemeBackend.borderRadius
                            forceOpaque: true
                            tintColor: ThemeBackend.text
                            tintAmount: 0
                            tintStrength: 1.0
                            shadow: 0
                            restPress: 0.6
                            followBackdropHover: false
                            fastDuration: 260
                            slowDuration: 260
                        }

                        NumberAnimation {
                            id: emojiScrollAnim
                            target: emojiGrid
                            property: "contentY"
                            duration: 250
                            easing.type: Easing.OutCubic
                        }

                        delegate: Item {
                            id: emojiDelegateRoot
                            width: emojiGrid.cellWidth
                            height: emojiGrid.cellHeight
                            clip: false

                            readonly property bool isSelected: index === emojiGrid.currentIndex
                            readonly property bool lensHandled: isSelected && emojiLens.glassActive

                            Item {
                                id: emojiDelegateContent
                                anchors.fill: parent
                                anchors.margins: launcherWindow.s(3)

                                scale: emojiMa.pressed ? 0.92 : (emojiDelegateRoot.isSelected ? 1.04 : (emojiMa.containsMouse ? 1.02 : 1.0))
                                Behavior on scale {
                                    NumberAnimation { duration: 160; easing.type: Easing.OutBack; easing.overshoot: 1.25 }
                                }

                                Rectangle {
                                    id: emojiBg
                                    anchors.fill: parent
                                    radius: ThemeBackend.borderRadius
                                    color: (emojiGlass.active || emojiDelegateRoot.lensHandled) ? "transparent" : (emojiDelegateRoot.isSelected
                                           ? ThemeBackend.mauve
                                           : (emojiMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.7) : Qt.alpha(ThemeBackend.surface0, 0.45)))

                                    GlassFill {
                                        id: emojiGlass
                                        anchors.fill: parent
                                        radius: parent.radius
                                        allowed: !emojiDelegateRoot.lensHandled
                                        forceOpaque: emojiDelegateRoot.isSelected
                                        tintColor: emojiDelegateRoot.isSelected ? ThemeBackend.text : ThemeBackend.surface0
                                        tintStrength: emojiDelegateRoot.isSelected ? 1.0 : 0.5
                                        tintAmount: emojiDelegateRoot.isSelected ? 0 : 0.25
                                        press: emojiMa.pressed ? 0.8 : (emojiDelegateRoot.isSelected ? 0.6 : (emojiMa.containsMouse ? 0.25 : 0))
                                    }

                                    Behavior on color {
                                        ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                    }
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: launcherWindow.s(4)
                                    spacing: launcherWindow.s(1)

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                                        text: model.emoji
                                        font.pixelSize: launcherWindow.s(22)
                                        horizontalAlignment: Text.AlignHCenter
                                        verticalAlignment: Text.AlignVCenter
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignHCenter | Qt.AlignBottom
                                        text: model.name
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: launcherWindow.s(9)
                                        font.weight: emojiDelegateRoot.isSelected ? Font.Bold : Font.Normal
                                        color: emojiDelegateRoot.isSelected ? ((emojiGlass.active || emojiDelegateRoot.lensHandled) ? ThemeBackend.text : ThemeBackend.crust) : ThemeBackend.subtext0
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignHCenter
                                        maximumLineCount: 1

                                        Behavior on color {
                                            ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: emojiMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        launcherWindow.isKeyboardNav = false;
                                        emojiGrid.currentIndex = index;
                                        activateEmoji(index);
                                    }
                                    onEntered: {
                                        if (!launcherWindow.isKeyboardNav) {
                                            emojiGrid.currentIndex = index;
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        anchors.centerIn: parent
                        visible: launcherWindow.currentTabIndex === 2 && !launcherWindow.isGifMode && emojiModel.count === 0
                        width: parent.width
                        height: launcherWindow.s(60)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: launcherWindow.s(6)
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "🔍"
                                font.pixelSize: launcherWindow.s(24)
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: typeof I18n !== "undefined" ? I18n.t("applauncher.no_emojis_found", "No emojis found") : "No emojis found"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: launcherWindow.s(12)
                                color: ThemeBackend.subtext0
                            }
                        }
                    }

                    GridView {
                        id: gifGrid
                        anchors.fill: parent
                        visible: launcherWindow.isGifMode
                        clip: true
                        model: gifModel
                        cellWidth: width / 3
                        cellHeight: launcherWindow.s(110)
                        currentIndex: -1
                        pressDelay: 0
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds
                        cacheBuffer: launcherWindow.s(440)
                        highlightFollowsCurrentItem: false

                        Keys.forwardTo: [searchInput]

                        Keys.onPressed: function(event) {
                            if (event.text && event.text.length > 0 && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Escape && event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab) {
                                launcherWindow.grabInputFocus();
                                searchInput.text += event.text;
                                event.accepted = true;
                            }
                        }

                        function resetScroll() {
                            gifScrollAnim.stop();
                            contentY = 0;
                        }

                        onContentYChanged: {
                            if (contentY < 0 && !moving && !flicking) {
                                contentY = 0;
                            }
                        }

                        function ensureVisible(idx, animated) {
                            if (idx < 0 || gifModel.count === 0) return;
                            let row = Math.floor(idx / 3);
                            let rowH = cellHeight;
                            let itemTop = row * rowH;
                            let itemBottom = itemTop + rowH;

                            let curContentY = gifScrollAnim.running ? gifScrollAnim.to : contentY;
                            let totalRows = Math.ceil(gifModel.count / 3);
                            let totalH = Math.max(0, totalRows * rowH);
                            let maxScroll = Math.max(0, totalH - height);
                            let newContentY = curContentY;

                            if (itemTop < curContentY) {
                                newContentY = itemTop;
                            } else if (itemBottom > curContentY + height) {
                                newContentY = itemBottom - height;
                            }

                            newContentY = Math.max(0, Math.min(maxScroll, newContentY));

                            if (Math.abs(newContentY - contentY) > 0.5) {
                                if (animated) {
                                    gifScrollAnim.stop();
                                    gifScrollAnim.from = contentY;
                                    gifScrollAnim.to = newContentY;
                                    gifScrollAnim.start();
                                } else {
                                    gifScrollAnim.stop();
                                    contentY = newContentY;
                                }
                            }
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0) {
                                ensureVisible(currentIndex, launcherWindow.isKeyboardNav);
                            }
                        }

                        NumberAnimation {
                            id: gifScrollAnim
                            target: gifGrid
                            property: "contentY"
                            duration: 240
                            easing.type: Easing.OutCubic
                        }

                        delegate: Item {
                            id: gifDelegateRoot
                            width: gifGrid.cellWidth
                            height: gifGrid.cellHeight
                            clip: false

                            readonly property bool isSelected: index === gifGrid.currentIndex

                            Rectangle {
                                id: gifCard
                                anchors.fill: parent
                                anchors.margins: launcherWindow.s(4)
                                radius: Math.max(ThemeBackend.borderRadius, launcherWindow.s(8))
                                color: Qt.alpha(ThemeBackend.surface0, 0.72)
                                border.width: gifDelegateRoot.isSelected ? 2 : 1
                                border.color: gifDelegateRoot.isSelected
                                    ? ThemeBackend.mauve
                                    : (gifMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.55) : Qt.alpha(ThemeBackend.text, 0.08))
                                clip: true

                                scale: gifMa.pressed ? 0.96 : (gifDelegateRoot.isSelected ? 1.02 : (gifMa.containsMouse ? 1.01 : 1.0))
                                Behavior on scale {
                                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                                }
                                Behavior on border.color {
                                    ColorAnimation { duration: 130 }
                                }

                                Item {
                                    anchors.fill: parent
                                    anchors.margins: gifDelegateRoot.isSelected ? 2 : 1

                                    Rectangle {
                                        id: gifMask
                                        anchors.fill: parent
                                        radius: Math.max(2, gifCard.radius - (gifDelegateRoot.isSelected ? 2 : 1))
                                        color: "black"
                                        visible: false
                                        layer.enabled: true
                                    }

                                    AnimatedImage {
                                        id: gifImg
                                        anchors.fill: parent
                                        source: model.previewUrl || ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: false
                                        playing: launcherWindow.isVisible && launcherWindow.isGifMode
                                        visible: false
                                    }

                                    MultiEffect {
                                        anchors.fill: parent
                                        source: gifImg
                                        maskEnabled: true
                                        maskSource: gifMask
                                        visible: gifImg.status === AnimatedImage.Ready
                                    }

                                    Item {
                                        anchors.fill: parent
                                        visible: gifImg.status !== AnimatedImage.Ready

                                        Text {
                                            anchors.centerIn: parent
                                            text: gifImg.status === AnimatedImage.Error ? "󰋩" : "󰵸"
                                            font.family: ThemeBackend.iconFont
                                            font.pixelSize: launcherWindow.s(20)
                                            color: ThemeBackend.subtext0
                                            opacity: 0.6
                                        }
                                    }
                                }

                                MouseArea {
                                    id: gifMa
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onEntered: {
                                        if (!launcherWindow.isKeyboardNav) {
                                            gifGrid.currentIndex = index;
                                        }
                                    }
                                    onClicked: function(mouse) {
                                        launcherWindow.isKeyboardNav = false;
                                        gifGrid.currentIndex = index;
                                        activateGif(index, mouse.button === Qt.RightButton);
                                    }
                                }

                                Rectangle {
                                    id: copyUrlBtn
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: launcherWindow.s(6)
                                    width: launcherWindow.s(24)
                                    height: launcherWindow.s(24)
                                    radius: launcherWindow.s(6)
                                    visible: gifMa.containsMouse || copyUrlMa.containsMouse || gifDelegateRoot.isSelected
                                    color: copyUrlMa.containsMouse
                                        ? ThemeBackend.mauve
                                        : Qt.alpha(ThemeBackend.crust, 0.78)
                                    border.width: 1
                                    border.color: Qt.alpha(ThemeBackend.text, 0.16)

                                    Text {
                                        anchors.centerIn: parent
                                        text: "󰌷"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: launcherWindow.s(12)
                                        color: copyUrlMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                    }

                                    MouseArea {
                                        id: copyUrlMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: function(mouse) {
                                            mouse.accepted = true;
                                            launcherWindow.isKeyboardNav = false;
                                            gifGrid.currentIndex = index;
                                            activateGif(index, true);
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: launcherWindow.s(22)
                                    radius: 0
                                    visible: gifMa.containsMouse || gifDelegateRoot.isSelected
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.alpha(ThemeBackend.crust, 0.84) }
                                    }

                                    Text {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.leftMargin: launcherWindow.s(6)
                                        anchors.rightMargin: launcherWindow.s(6)
                                        anchors.bottomMargin: launcherWindow.s(3)
                                        text: model.title || "GIF"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: launcherWindow.s(9)
                                        color: ThemeBackend.text
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        anchors.centerIn: parent
                        visible: launcherWindow.isGifMode && launcherWindow.gifLoading && gifModel.count === 0
                        width: parent.width
                        height: launcherWindow.s(84)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: launcherWindow.s(8)

                            LoaderIcon {
                                Layout.alignment: Qt.AlignHCenter
                                width: launcherWindow.s(34)
                                height: launcherWindow.s(34)
                                accentColor: ThemeBackend.mauve
                                running: launcherWindow.isVisible && launcherWindow.isGifMode && launcherWindow.gifLoading && gifModel.count === 0
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: typeof I18n !== "undefined" ? I18n.t("applauncher.gif_loading", "Loading GIFs...") : "Loading GIFs..."
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: launcherWindow.s(12)
                                color: ThemeBackend.subtext0
                            }
                        }
                    }

                    Item {
                        anchors.centerIn: parent
                        visible: launcherWindow.isGifMode && !launcherWindow.gifLoading && gifModel.count === 0
                        width: parent.width
                        height: launcherWindow.s(90)

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: launcherWindow.s(8)

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: launcherWindow.gifError !== "" ? "󰀦" : "󰵸"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: launcherWindow.s(24)
                                color: ThemeBackend.subtext0
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: launcherWindow.gifError !== ""
                                      ? launcherWindow.gifError
                                      : (typeof I18n !== "undefined" ? I18n.t("applauncher.no_gifs_found", "No GIFs found") : "No GIFs found")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: launcherWindow.s(12)
                                color: ThemeBackend.subtext0
                            }

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                visible: launcherWindow.gifError !== ""
                                width: retryText.implicitWidth + launcherWindow.s(20)
                                height: launcherWindow.s(26)
                                radius: launcherWindow.s(8)
                                color: retryMa.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.surface1, 0.8)
                                border.width: 1
                                border.color: Qt.alpha(ThemeBackend.text, 0.12)

                                Text {
                                    id: retryText
                                    anchors.centerIn: parent
                                    text: "Retry"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: launcherWindow.s(11)
                                    font.bold: true
                                    color: retryMa.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                }

                                MouseArea {
                                    id: retryMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        launcherWindow.executeGifSearch(searchInput.text, true);
                                        launcherWindow.grabInputFocus();
                                    }
                                }
                            }
                        }
                    }

                    Loader {
                        id: songRecognizeLoader
                        anchors.fill: parent
                        active: launcherWindow.currentTabIndex === 3
                        visible: active
                        source: Qt.resolvedUrl("./SongRecognizeView.qml")
                        onLoaded: {
                            if (item) {
                                item.host = launcherWindow;
                                item.filterText = Qt.binding(function() {
                                    return launcherWindow.currentTabIndex === 3 ? searchInput.text : "";
                                });
                            }
                        }
                    }
                }
            }

            Loader {
                id: searchOverLoader
                z: 15
                active: Festive.decorations
                visible: contentContainer.visible && searchInput.visible && contentContainer.height >= searchInput.height
                x: contentContainer.x + searchInput.x
                y: contentContainer.y + searchInput.y
                width: searchInput.width
                height: searchInput.height
                sourceComponent: Component {
                    LauncherInputChristmasDecor {
                        anchors.fill: parent
                        focused: searchInput.hasFocus
                        hasText: searchInput.text.length > 0
                        running: launcherWindow.christmasRunning
                        cornerRadius: searchInput.cornerRadius
                    }
                }
            }

            Loader {
                id: switchOverLoader
                z: 15
                active: Festive.decorations
                visible: contentContainer.visible && tabSwitch.visible && contentContainer.height >= (searchInput.height + tabSwitch.height + launcherWindow.s(8))
                x: contentContainer.x + tabSwitch.x
                y: contentContainer.y + tabSwitch.y
                width: tabSwitch.width
                height: tabSwitch.height
                sourceComponent: Component {
                    LauncherSwitchChristmasDecor {
                        anchors.fill: parent
                        segX: bgCard.activeTabSegment.x
                        segW: bgCard.activeTabSegment.w
                        running: launcherWindow.christmasRunning
                        cornerRadius: tabSwitch.cornerRadius
                    }
                }
            }

            Loader {
                id: christmasOverLoader
                anchors.fill: parent
                z: 20
                active: Festive.decorations
                sourceComponent: Component {
                    LauncherChristmasOver {
                        host: launcherWindow
                    }
                }
            }
        }
    }
}
