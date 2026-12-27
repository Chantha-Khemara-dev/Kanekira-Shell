import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

GuideTab {
    id: sddmTabRoot

    function sc(val) {
        return (rootObj && typeof rootObj.s === "function") ? rootObj.s(val) : val;
    }

    // Neo-Brutalism state: re-read Config on every settings change so toggling
    // general.brutalUi / theme.brutalUi repaints this tab live (standard mode
    // expressions below are kept verbatim in every false branch).
    property int brutalCfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { sddmTabRoot.brutalCfgRev++; }
        function onSettingsLoaded() { sddmTabRoot.brutalCfgRev++; }
        function onRawSettingsChanged() { sddmTabRoot.brutalCfgRev++; }
    }

    readonly property bool isBrutal: {
        void sddmTabRoot.brutalCfgRev;
        if (typeof Config === "undefined") return false;
        const gen = Config.getSetting("general", {}) || {};
        const thm = Config.getSetting("theme", {}) || {};
        return Boolean(gen.brutalUi || thm.brutalUi);
    }

    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    readonly property color brutalCream: ThemeBackend.brutalCream
    readonly property color brutalCreamAlt: ThemeBackend.brutalCreamAlt
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorder: Math.max(2, Math.round(sc(2)))

    // High-contrast semantic colors on dark themes
    readonly property color colOk:   "#a6e3a1"
    readonly property color colWarn: "#f9e2af"
    readonly property color colErr:  "#f38ba8"
    readonly property color colVid:  "#89b4fa"

    property bool currentSync: true
    property var infoThemes: []
    property string currentTheme: ""
    property string selectedTheme: ""
    property string desktopWallpaper: ""
    property string desktopStill: ""
    property string userFace: ""
    property string sddmBackground: ""
    property var themeBackgrounds: ({})
    property var themeConfMap: ({})
    property var themeMetaMap: ({})
    property var themeDirsMap: ({})
    property var themeStylesMap: ({})
    property string styleOverride: ""
    property string styleOverrideTheme: ""
    property bool sddmMatches: false
    property string statusText: ""
    property bool statusIsError: false

    // Live preview state
    property string previewSourceMode: "desktop" // "desktop" | "sddm"
    property bool previewFitFull: false          // false = Fill, true = Full Fit
    property bool showGreeterOverlay: true
    property bool demoPlaying: true
    property int demoStep: 0
    property int wpRev: 0
    property date now: new Date()

    // True monitor aspect ratio (height / width, e.g. 1080/1920 = 0.5625)
    readonly property real monitorAspect: {
        if (Screen.width > 0 && Screen.height > 0) {
            return Math.max(0.50, Math.min(0.65, Screen.height / Screen.width));
        }
        return 0.5625;
    }

    readonly property string sessionLabel: {
        let s = Quickshell.env("XDG_CURRENT_DESKTOP") || Quickshell.env("XDG_SESSION_DESKTOP")
            || Quickshell.env("DESKTOP_SESSION") || "Wayland";
        return String(s).split(":")[0];
    }

    readonly property string fallbackDesktopWp: {
        if (desktopWallpaper !== "") return desktopWallpaper;
        if (typeof Wallpaper !== "undefined" && typeof Wallpaper.getWallpaperPath === "function") {
            let p = Wallpaper.getWallpaperPath("");
            if (p) return String(p);
        }
        return Quickshell.env("HOME") + "/.cache/serpantinum/wallpaper/current_eDP-1";
    }

    readonly property string activeThemeName: selectedTheme || currentTheme || "Serpantinum"

    readonly property string activePreviewPath: {
        if (previewSourceMode === "sddm") {
            let sel = selectedTheme || currentTheme;
            let perTheme = sel ? (themeBackgrounds[sel] || "") : "";
            if (perTheme !== "") return perTheme;
            if (!sel || sel === currentTheme) return sddmBackground;
            return "";
        }
        return fallbackDesktopWp;
    }

    readonly property var activeThemeConf: themeConfMap[activeThemeName] || ({})
    readonly property var activeThemeMeta: themeMetaMap[activeThemeName] || ({})
    readonly property string themeDisplayName: (activeThemeMeta.name || activeThemeName)
    readonly property string themeStyleHint: activeThemeConf.appearance || activeThemeConf.irisloginstyle || ""

    readonly property color themeAccent: {
        let h = activeThemeConf.primarycolor || activeThemeConf.irisaccent || activeThemeConf.accentcolor || "";
        return /^#[0-9a-fA-F]{6}$/.test(String(h)) ? String(h) : ThemeBackend.mauve;
    }

    property string previewState: "clock"
    readonly property var activeThemeStyles: themeStylesMap[activeThemeName] || []
    readonly property bool themeHasStyles: activeThemeStyles.length > 0

    readonly property string currentStyle: {
        if (styleOverride !== "" && styleOverrideTheme === activeThemeName) return styleOverride;
        let conf = activeThemeConf;
        if (String(conf.appearance || "").toLowerCase() === "iris") {
            let s = String(conf.irisloginstyle || "lens").toLowerCase();
            return (s === "cover" || s === "frame" || s === "lens") ? s : "lens";
        }
        return "classic";
    }
    readonly property string realStyle: currentStyle
    readonly property bool classicStyle: realStyle === "classic"
    readonly property bool coverLikeStyle: realStyle === "cover" || realStyle === "lens"
    readonly property bool frameLikeStyle: realStyle === "frame"
    readonly property bool greeterBlurActive: showGreeterOverlay
        && previewSourceMode === "sddm"
        && (realStyle === "lens" || (classicStyle && previewState === "login"))
    readonly property string clockFormat: {
        let f = String(activeThemeConf.irisclockformat || "").toLowerCase();
        if (f.indexOf("12") !== -1 || f === "hh:mm") return "hh:mm";
        return classicStyle ? "hh:mm" : "HH:mm";
    }
    readonly property color themeOnSurface: isHexColor(activeThemeConf.onsurfacecolor)
        ? activeThemeConf.onsurfacecolor : "#ffffff"
    readonly property color themeOnSurfaceVariant: isHexColor(activeThemeConf.onsurfacevariantcolor)
        ? activeThemeConf.onsurfacevariantcolor : "#cdd6f4"
    readonly property color themeSurfaceCol: isHexColor(activeThemeConf.surfacecontainercolor)
        ? activeThemeConf.surfacecontainercolor
        : (isHexColor(activeThemeConf.surfacecolor) ? activeThemeConf.surfacecolor : ThemeBackend.surface0)

    function isHexColor(c) {
        return /^#[0-9a-fA-F]{6}$/.test(String(c || ""));
    }

    readonly property string stillPreviewPath: {
        if (!isVideoPreview) return activePreviewPath;
        if (previewSourceMode === "desktop") return desktopStill || "";
        return (sddmBackground === desktopWallpaper) ? (desktopStill || "") : "";
    }

    // Wallpaper thumbnail for the login-style design cards (still frame for video).
    readonly property string styleCardSource: {
        let p = String(stillPreviewPath || activePreviewPath || "");
        if (p === "") return "";
        let u = p.startsWith("file://") ? p : ("file://" + p);
        return u + "?v=" + wpRev;
    }

    readonly property string activePreviewUrl: {
        let p = String(activePreviewPath || "").trim();
        if (p === "") return "";
        return p.startsWith("file://") ? p : ("file://" + p);
    }

    readonly property bool isVideoPreview: /\.(mp4|webm|mkv|mov|avi|m4v)$/i.test(activePreviewPath)
    readonly property bool isGifPreview: /\.gif$/i.test(activePreviewPath)

    readonly property string serpBaseDir: (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : ""
    readonly property string shellRel1: Quickshell.shellPath("../scripts/bin/sync-wallpaper")
    readonly property string shellRel2: Quickshell.shellPath("../../scripts/bin/sync-wallpaper")
    readonly property string shellRel3: Quickshell.shellPath("../../../scripts/bin/sync-wallpaper")
    readonly property string helperRel1: Quickshell.shellPath("../scripts/bin/sddm-apply-theme.sh")
    readonly property string helperRel2: Quickshell.shellPath("../../scripts/bin/sddm-apply-theme.sh")
    readonly property string helperRel3: Quickshell.shellPath("../../../scripts/bin/sddm-apply-theme.sh")

    readonly property string pyResolverScript:
        "import os, sys, json, glob, subprocess\n" +
        "def unq(v):\n" +
        "    v = v.strip()\n" +
        "    if len(v) >= 2 and ((v[0] == '\"' and v[-1] == '\"') or (v[0] == chr(39) and v[-1] == chr(39))):\n" +
        "        return v[1:-1]\n" +
        "    return v\n" +
        "candidates = [p for p in sys.argv[1:] if p]\n" +
        "for p in candidates:\n" +
        "    if os.path.isfile(p):\n" +
        "        cmd = [p, '--sddm-info'] if not p.endswith('.py') else [sys.executable, p, '--sddm-info']\n" +
        "        r = subprocess.run(cmd, capture_output=True, text=True)\n" +
        "        if r.returncode == 0 and r.stdout.strip().startswith('{'):\n" +
        "            data = json.loads(r.stdout.strip())\n" +
        "            th = data.get('themes') or []\n" +
        "            ct = data.get('currentTheme') or ''\n" +
        "            if ct and ct not in th:\n" +
        "                th.insert(0, ct)\n" +
        "            data['themes'] = th\n" +
        "            print(json.dumps(data))\n" +
        "            sys.exit(0)\n" +
        "themes = []\n" +
        "for base in ['/usr/share/sddm/themes', '/usr/local/share/sddm/themes']:\n" +
        "    if os.path.isdir(base):\n" +
        "        for name in sorted(os.listdir(base)):\n" +
        "            full = os.path.join(base, name)\n" +
        "            if os.path.isdir(full) and name not in themes:\n" +
        "                themes.append(name)\n" +
        "cur_theme = ''\n" +
        "confs = ['/etc/sddm.conf'] + sorted(glob.glob('/etc/sddm.conf.d/*.conf'))\n" +
        "for cf in confs:\n" +
        "    if os.path.isfile(cf):\n" +
        "        try:\n" +
        "            in_theme = False\n" +
        "            with open(cf, 'r', errors='ignore') as f:\n" +
        "                for line in f:\n" +
        "                    s = line.strip()\n" +
        "                    if s.startswith('['):\n" +
        "                        in_theme = (s.lower() == '[theme]')\n" +
        "                    elif in_theme and s.lower().startswith('current='):\n" +
        "                        cur_theme = unq(s.split('=', 1)[1])\n" +
        "        except Exception:\n" +
        "            pass\n" +
        "if cur_theme and cur_theme not in themes:\n" +
        "    themes.insert(0, cur_theme)\n" +
        "sddm_bg = ''\n" +
        "if cur_theme:\n" +
        "    tdir = os.path.join('/usr/share/sddm/themes', cur_theme)\n" +
        "    for tc in ['theme.conf.user', 'theme.conf']:\n" +
        "        tf = os.path.join(tdir, tc)\n" +
        "        if os.path.isfile(tf):\n" +
        "            try:\n" +
        "                with open(tf, 'r', errors='ignore') as f:\n" +
        "                    for line in f:\n" +
        "                        s = line.strip()\n" +
        "                        if s.lower().startswith('background='):\n" +
        "                            val = unq(s.split('=', 1)[1])\n" +
        "                            if val:\n" +
        "                                sddm_bg = val if os.path.isabs(val) else os.path.join(tdir, val)\n" +
        "                                break\n" +
        "            except Exception:\n" +
        "                pass\n" +
        "        if sddm_bg:\n" +
        "            break\n" +
        "home = os.path.expanduser('~')\n" +
        "desk_wp = ''\n" +
        "wpdir = os.path.join(home, '.cache/serpantinum/wallpaper')\n" +
        "cands = []\n" +
        "try:\n" +
        "    names = sorted(os.listdir(wpdir))\n" +
        "    names.sort(key=lambda n: (0 if n == 'current_eDP-1' else 1, n))\n" +
        "    cands = [os.path.join(wpdir, n) for n in names if n.startswith('current_') and not n.endswith('_name') and '.' not in n[len('current_'):]]\n" +
        "except Exception:\n" +
        "    cands = []\n" +
        "for cf in cands:\n" +
        "    try:\n" +
        "        v = open(cf, 'r', errors='ignore').read().strip().replace('file://', '')\n" +
        "    except Exception:\n" +
        "        v = ''\n" +
        "    if v and os.path.exists(v):\n" +
        "        desk_wp = os.path.realpath(v)\n" +
        "        break\n" +
        "matches = bool(desk_wp and sddm_bg and os.path.exists(sddm_bg) and os.path.realpath(desk_wp) == os.path.realpath(sddm_bg))\n" +
        "print(json.dumps({'themes': themes, 'currentTheme': cur_theme, 'desktopWallpaper': desk_wp, 'sddmBackground': sddm_bg, 'sddmMatches': matches}))\n"

    function syncSettings() {
        let s = (typeof Config !== "undefined" && typeof Config.getSetting === "function")
            ? Config.getSetting("sddm", { "syncWallpaper": true }) : null;
        sddmTabRoot.currentSync = !(s && s.syncWallpaper === false);
    }

    function updateSddmSetting(key, value) {
        let cur = JSON.parse(JSON.stringify(Config.getSetting("sddm", { "syncWallpaper": true }) || { "syncWallpaper": true }));
        cur[key] = value;
        Config.setSetting("sddm", cur);
    }

    function basenameOf(pathStr) {
        if (!pathStr) return "—";
        let parts = String(pathStr).split("/");
        return parts[parts.length - 1] || pathStr;
    }

    function wpBasename() { return basenameOf(sddmTabRoot.fallbackDesktopWp); }
    function bgBasename() { return basenameOf(sddmTabRoot.sddmBackground); }

    function refreshInfo() {
        if (!infoProc.running) {
            infoProc.running = true;
        }
    }

    function syncThemeDropdown() {
        if (typeof themeDropdown === "undefined" || !themeDropdown) return;
        let want = sddmTabRoot.selectedTheme || sddmTabRoot.currentTheme;
        let idx = sddmTabRoot.infoThemes.indexOf(want);
        if (idx >= 0 && themeDropdown.currentIndex !== idx) {
            themeDropdown.currentIndex = idx;
        }
    }

    function launchTestWindow() {
        let t = sddmTabRoot.activeThemeName;
        if (!t || testWindowProc.running) return;
        let dir = sddmTabRoot.themeDirsMap[t] || ("/usr/share/sddm/themes/" + t);
        testWindowProc.targetTheme = t;
        testWindowProc.command = [
            "sh", "-c",
            "if command -v sddm-greeter-qt6 >/dev/null 2>&1; then "
            + "exec sddm-greeter-qt6 --test-mode --theme \"$1\"; "
            + "elif command -v sddm-greeter >/dev/null 2>&1; then "
            + "exec sddm-greeter --test-mode --theme \"$1\"; "
            + "else exit 127; fi",
            "sh", dir
        ];
        if (sddmTabRoot.rootObj && typeof sddmTabRoot.rootObj.minimize === "function") {
            sddmTabRoot.rootObj.minimize();
        } else if (sddmTabRoot.rootObj && typeof sddmTabRoot.rootObj.closePopup === "function") {
            sddmTabRoot.rootObj.closePopup();
        }
        testWindowProc.running = true;
        sddmTabRoot.statusIsError = false;
        sddmTabRoot.statusText = "Launching SDDM test window (" + t + ")…";
    }

    function setLoginStyle(style) {
        let t = sddmTabRoot.activeThemeName;
        if (!t || !style || styleProc.running) return;
        sddmTabRoot.styleOverride = style;
        sddmTabRoot.styleOverrideTheme = t;
        if (style === "classic") sddmTabRoot.previewState = "clock";
        styleProc.targetTheme = t;
        styleProc.targetStyle = style;
        styleProc.command = [
            "sh", "-c",
            "t=\"$1\"; s=\"$2\"; shift 2; for p in \"$@\"; do [ -x \"$p\" ] && exec \"$p\" --sddm-style \"$t\" \"$s\"; done; exit 1",
            "sh", t, style,
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.shellRel1,
            sddmTabRoot.shellRel2,
            sddmTabRoot.shellRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper",
            Quickshell.env("HOME") + "/.local/bin/sync-wallpaper",
            "/usr/local/bin/sync-wallpaper"
        ];
        styleProc.running = true;
        sddmTabRoot.statusIsError = false;
        sddmTabRoot.statusText = "Applying login style " + style + " to " + t + "…";
    }

    function runApplyWallpaper() {
        if (applySddmProc.running) return;
        applySddmProc.command = [
            "sh", "-c",
            "for p in \"$@\"; do [ -x \"$p\" ] && exec \"$p\" --apply-sddm; done; exit 1",
            "sh",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.shellRel1,
            sddmTabRoot.shellRel2,
            sddmTabRoot.shellRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper",
            Quickshell.env("HOME") + "/.local/bin/sync-wallpaper",
            "/usr/local/bin/sync-wallpaper"
        ];
        applySddmProc.running = true;
    }

    function runApplyTheme(themeName) {
        if (!themeName || applyThemeProc.running) return;
        applyThemeProc.command = [
            "sh", "-c",
            "t=\"$1\"; shift; for p in \"$@\"; do [ -f \"$p\" ] && exec pkexec \"$p\" \"$t\"; done; exit 127",
            "sh",
            themeName,
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sddm-apply-theme.sh") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sddm-apply-theme.sh") : "",
            sddmTabRoot.helperRel1,
            sddmTabRoot.helperRel2,
            sddmTabRoot.helperRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sddm-apply-theme.sh",
            Quickshell.env("HOME") + "/.local/bin/sddm-apply-theme.sh",
            "/usr/local/bin/sddm-apply-theme.sh"
        ];
        applyThemeProc.running = true;
    }

    Timer {
        interval: 1000
        running: sddmTabRoot.visible
        repeat: true
        onTriggered: sddmTabRoot.now = new Date()
    }

    Timer {
        interval: 650
        running: sddmTabRoot.visible && sddmTabRoot.demoPlaying
        repeat: true
        onTriggered: sddmTabRoot.demoStep = (sddmTabRoot.demoStep + 1) % 12
    }

    Timer {
        interval: 2200
        running: sddmTabRoot.visible
        repeat: true
        onTriggered: sddmTabRoot.refreshInfo()
    }

    Process {
        id: infoProc
        command: [
            "python3", "-c", sddmTabRoot.pyResolverScript,
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../../scripts/bin/sync-wallpaper") : "",
            sddmTabRoot.shellRel1,
            sddmTabRoot.shellRel2,
            sddmTabRoot.shellRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper",
            Quickshell.env("HOME") + "/.local/bin/sync-wallpaper",
            "/usr/local/bin/sync-wallpaper"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let d = JSON.parse((this.text || "").trim());
                    if (Array.isArray(d.themes)) sddmTabRoot.infoThemes = d.themes;
                    if (d.currentTheme !== undefined) sddmTabRoot.currentTheme = d.currentTheme;
                    if (!sddmTabRoot.selectedTheme) {
                        if (d.currentTheme && d.themes && d.themes.indexOf(d.currentTheme) !== -1) {
                            sddmTabRoot.selectedTheme = d.currentTheme;
                        } else if (Array.isArray(d.themes) && d.themes.length > 0) {
                            sddmTabRoot.selectedTheme = d.themes[0];
                        }
                    }
                    if (d.desktopWallpaper !== undefined && d.desktopWallpaper !== sddmTabRoot.desktopWallpaper) {
                        sddmTabRoot.desktopWallpaper = d.desktopWallpaper;
                        sddmTabRoot.wpRev++;
                    }
                    if (d.sddmBackground !== undefined && d.sddmBackground !== sddmTabRoot.sddmBackground) {
                        sddmTabRoot.sddmBackground = d.sddmBackground;
                        sddmTabRoot.wpRev++;
                    }
                    if (d.desktopStill !== undefined) sddmTabRoot.desktopStill = d.desktopStill || "";
                    if (d.userFace !== undefined) sddmTabRoot.userFace = d.userFace || "";
                    if (d.themeBackgrounds) sddmTabRoot.themeBackgrounds = d.themeBackgrounds;
                    if (d.themeConf) sddmTabRoot.themeConfMap = d.themeConf;
                    if (d.themeMeta) sddmTabRoot.themeMetaMap = d.themeMeta;
                    if (d.themeDirs) sddmTabRoot.themeDirsMap = d.themeDirs;
                    if (d.themeStyles) sddmTabRoot.themeStylesMap = d.themeStyles;
                    sddmTabRoot.sddmMatches = !!d.sddmMatches;
                    sddmTabRoot.syncThemeDropdown();
                } catch (e) {
                    if (!sddmTabRoot.statusText) {
                        sddmTabRoot.statusIsError = true;
                        sddmTabRoot.statusText = "Could not read SDDM info (sync-wallpaper not found?)";
                    }
                }
            }
        }
    }

    Process {
        id: applySddmProc
        onExited: (code, status) => {
            sddmTabRoot.statusIsError = (code !== 0);
            sddmTabRoot.statusText = code === 0
                ? I18n.t("guide.sddm.applied", "SDDM wallpaper updated")
                : I18n.t("guide.sddm.apply_failed", "Could not update SDDM background (permissions or script path)");
            sddmTabRoot.wpRev++;
            sddmTabRoot.refreshInfo();
        }
    }

    Process {
        id: applyThemeProc
        onExited: (code, status) => {
            sddmTabRoot.statusIsError = (code !== 0);
            if (code === 0) {
                sddmTabRoot.statusText = I18n.t("guide.sddm.theme_applied", "Login theme switched — applies at next login");
            } else if (code === 126 || code === 127) {
                sddmTabRoot.statusText = I18n.t("guide.sddm.theme_cancelled", "Cancelled or pkexec unavailable");
            } else {
                sddmTabRoot.statusText = I18n.t("guide.sddm.theme_failed", "Failed to apply login theme");
            }
            sddmTabRoot.refreshInfo();
        }
    }

    Process {
        id: testWindowProc
        property string targetTheme: ""
        onExited: (code, status) => {
            if (code === 0) {
                sddmTabRoot.statusIsError = false;
                sddmTabRoot.statusText = "SDDM test window closed (theme: " + targetTheme + ")";
            } else {
                sddmTabRoot.statusIsError = true;
                sddmTabRoot.statusText = code === 127
                    ? "sddm-greeter not found on this system"
                    : "SDDM test window failed to start (theme: " + targetTheme + ")";
            }
        }
    }

    Process {
        id: styleProc
        property string targetTheme: ""
        property string targetStyle: ""
        onExited: (code, status) => {
            if (code === 0) {
                sddmTabRoot.statusIsError = false;
                sddmTabRoot.statusText = targetTheme === sddmTabRoot.currentTheme
                    ? "Login style applied: " + targetStyle + " — applies at next login (Test Window shows it now)"
                    : "Login style saved to theme " + targetTheme + " (" + targetStyle + ") — press Apply theme to use it at login";
            } else {
                sddmTabRoot.statusIsError = true;
                sddmTabRoot.statusText = "Could not apply login style (theme does not support it or not writable)";
                if (sddmTabRoot.styleOverrideTheme === targetTheme
                        && sddmTabRoot.styleOverride === targetStyle) {
                    sddmTabRoot.styleOverride = "";
                    sddmTabRoot.styleOverrideTheme = "";
                }
            }
            sddmTabRoot.wpRev++;
            sddmTabRoot.refreshInfo();
        }
    }

    onVisibleChanged: {
        if (visible) {
            syncSettings();
            refreshInfo();
            wpRev++;
        }
    }

    Component.onCompleted: {
        syncSettings();
        refreshInfo();
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsLoaded() {
            sddmTabRoot.syncSettings();
            sddmTabRoot.refreshInfo();
        }
        function onRawSettingsChanged() {
            sddmTabRoot.refreshInfo();
        }
    }

    Connections {
        target: typeof Wallpaper !== "undefined" ? Wallpaper : null
        ignoreUnknownSignals: true
        function onWallpaperChanged(screenName, path, transition) {
            if (path) {
                sddmTabRoot.desktopWallpaper = String(path).replace(/^file:\/\//, "");
            }
            sddmTabRoot.wpRev++;
            sddmTabRoot.refreshInfo();
        }
        function onWallpaperCleared(screenName) {
            sddmTabRoot.wpRev++;
            sddmTabRoot.refreshInfo();
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: sddmTabRoot.sc(10)
        contentWidth: width
        contentHeight: settingsCol.implicitHeight + sddmTabRoot.sc(24)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: sddmTabRoot.sc(12)

            // ══════════════════════════════════════════════
            // 1. TRUE 16:9 LIVE SDDM & VIDEO WALLPAPER SHOWCASE
            // ══════════════════════════════════════════════
            Rectangle {
                id: previewCard
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(
                    sddmTabRoot.sc(260),
                    Math.min(sddmTabRoot.sc(460), Math.round(width * sddmTabRoot.monitorAspect))
                )
                radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(16)
                color: "#0b0d12"
                border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.42)
                clip: true

                // True 16:9 check: when maximized/ultrawide, keep inner monitor exact 16:9 so video never crops top/bottom
                readonly property real targetWOverH: 1.0 / sddmTabRoot.monitorAspect
                readonly property bool isPillarboxed: (width / Math.max(1, height)) > (targetWOverH + 0.06)

                // Ambient blurred backdrop filling side wings in maximized/Full-Fit mode
                Image {
                    anchors.fill: parent
                    visible: (previewCard.isPillarboxed || sddmTabRoot.previewFitFull) && status === Image.Ready
                    source: {
                        let p = sddmTabRoot.isVideoPreview ? sddmTabRoot.stillPreviewPath : sddmTabRoot.activePreviewPath;
                        if (!p) return "";
                        let u = String(p).startsWith("file://") ? String(p) : ("file://" + p);
                        return u + "?v=" + sddmTabRoot.wpRev;
                    }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    opacity: 0.36
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 48; blur: 0.92 }
                }

                // Soft dark tint over ambient wings
                Rectangle {
                    anchors.fill: parent
                    visible: previewCard.isPillarboxed
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(0.04, 0.05, 0.08, 0.65) }
                        GradientStop { position: 0.5; color: Qt.rgba(0.04, 0.05, 0.08, 0.20) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.04, 0.05, 0.08, 0.65) }
                    }
                }

                // ── Exact 16:9 Monitor Viewport (never crops character head in wide windows!) ──
                Rectangle {
                    id: monitorFrame
                    anchors.centerIn: parent
                    height: previewCard.isPillarboxed
                        ? Math.max(sddmTabRoot.sc(180), previewCard.height - sddmTabRoot.sc(22))
                        : previewCard.height
                    width: previewCard.isPillarboxed
                        ? Math.min(previewCard.width - sddmTabRoot.sc(24), Math.round(height * previewCard.targetWOverH))
                        : previewCard.width
                    radius: previewCard.isPillarboxed
                        ? (sddmTabRoot.isBrutal ? sddmTabRoot.sc(6) : sddmTabRoot.sc(12))
                        : previewCard.radius
                    color: "#0b0d12"
                    border.width: previewCard.isPillarboxed ? (sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1) : 0
                    border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.18)
                    clip: true
                    z: 2

                    // Frame style mat background
                    Rectangle {
                        anchors.fill: parent
                        visible: sddmTabRoot.frameLikeStyle && sddmTabRoot.showGreeterOverlay
                        color: sddmTabRoot.themeSurfaceCol
                    }

                    // Media Stage (Image / GIF / Video)
                    Item {
                        id: mediaStage
                        anchors.fill: parent
                        anchors.margins: (sddmTabRoot.frameLikeStyle && sddmTabRoot.showGreeterOverlay) ? sddmTabRoot.sc(12) : 0
                        anchors.bottomMargin: (sddmTabRoot.frameLikeStyle && sddmTabRoot.showGreeterOverlay) ? sddmTabRoot.sc(60) : 0
                        layer.enabled: sddmTabRoot.greeterBlurActive
                        layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 0.8 }

                        // A. Static Image / Video Still Fallback
                        Image {
                            id: staticWpImg
                            anchors.fill: parent
                            visible: status === Image.Ready
                                && !sddmTabRoot.isGifPreview
                                && !(sddmTabRoot.isVideoPreview && videoHost.videoItem !== null && !videoHost.videoFailed)
                            source: {
                                let p = sddmTabRoot.isVideoPreview ? sddmTabRoot.stillPreviewPath : sddmTabRoot.activePreviewPath;
                                if (!p) return "";
                                let u = String(p).startsWith("file://") ? String(p) : ("file://" + p);
                                return u + "?v=" + sddmTabRoot.wpRev;
                            }
                            fillMode: sddmTabRoot.previewFitFull ? Image.PreserveAspectFit : Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }

                        // B. Animated GIF Wallpaper
                        AnimatedImage {
                            anchors.fill: parent
                            visible: sddmTabRoot.isGifPreview
                            source: sddmTabRoot.isGifPreview ? sddmTabRoot.activePreviewUrl : ""
                            fillMode: sddmTabRoot.previewFitFull ? AnimatedImage.PreserveAspectFit : AnimatedImage.PreserveAspectCrop
                            playing: sddmTabRoot.visible && sddmTabRoot.demoPlaying
                            cache: false
                        }

                        // C. Real-Time Video Wallpaper Player
                        Item {
                            id: videoHost
                            anchors.fill: parent
                            visible: sddmTabRoot.isVideoPreview && videoItem !== null && !videoFailed

                            property var playerObj: null
                            property var videoItem: null
                            property bool videoFailed: false

                            Loader {
                                id: videoLoader
                                anchors.fill: parent
                                source: sddmTabRoot.isVideoPreview ? "SddmVideoPreview.qml" : ""

                                onSourceChanged: {
                                    if (!source) {
                                        videoHost.videoItem = null;
                                        videoHost.playerObj = null;
                                    }
                                }
                                onStatusChanged: {
                                    if (status === Loader.Error) {
                                        videoHost.videoFailed = true;
                                        sddmTabRoot.statusIsError = true;
                                        sddmTabRoot.statusText = "Video preview unavailable (QtMultimedia) — showing still frame";
                                    }
                                }
                                onLoaded: {
                                    videoHost.videoItem = item;
                                    videoHost.playerObj = item.player;
                                    videoHost.videoFailed = !!item.failed;
                                    item.autoPlay = sddmTabRoot.demoPlaying;
                                    videoHost.applyFillModeToVideo();
                                    item.sourceUrl = sddmTabRoot.activePreviewUrl;
                                    if (sddmTabRoot.visible && sddmTabRoot.demoPlaying && item.player) {
                                        item.player.play();
                                    }
                                    if (sddmTabRoot.statusText.indexOf("Video preview unavailable") !== -1) {
                                        sddmTabRoot.statusText = "";
                                        sddmTabRoot.statusIsError = false;
                                    }
                                }
                            }

                            function applyFillModeToVideo() {
                                let it = videoLoader.item;
                                if (!it) return;
                                let mode = sddmTabRoot.previewFitFull ? 1 : 2;
                                try {
                                    if ("fillMode" in it) it.fillMode = mode;
                                    if (it.videoOutput && "fillMode" in it.videoOutput) it.videoOutput.fillMode = mode;
                                    let kids = it.children || [];
                                    for (let i = 0; i < kids.length; i++) {
                                        if (kids[i] && "fillMode" in kids[i]) kids[i].fillMode = mode;
                                    }
                                } catch (e) {}
                            }

                            Connections {
                                target: videoHost.videoItem
                                ignoreUnknownSignals: true
                                function onFailedChanged() {
                                    if (videoHost.videoItem && videoHost.videoItem.failed) {
                                        videoHost.videoFailed = true;
                                        sddmTabRoot.refreshInfo();
                                        sddmTabRoot.statusIsError = true;
                                        sddmTabRoot.statusText = "Video preview unavailable — showing still frame";
                                    }
                                }
                            }

                            function rebuildVideo(forceReload) {
                                let it = videoLoader.item;
                                if (!it) return;
                                let u = sddmTabRoot.activePreviewUrl;
                                it.autoPlay = sddmTabRoot.demoPlaying;
                                applyFillModeToVideo();
                                if (forceReload && it.sourceUrl === u && u !== "") {
                                    it.sourceUrl = "";
                                }
                                if (it.sourceUrl !== u) it.sourceUrl = u;
                                videoHost.videoFailed = !!it.failed;
                                if (sddmTabRoot.visible && sddmTabRoot.demoPlaying && it.player) {
                                    it.player.play();
                                }
                            }

                            Connections {
                                target: sddmTabRoot
                                function onActivePreviewUrlChanged() { videoHost.rebuildVideo(false); }
                                function onIsVideoPreviewChanged() { videoHost.rebuildVideo(false); }
                                function onPreviewFitFullChanged() { videoHost.applyFillModeToVideo(); }
                                function onWpRevChanged() {
                                    if (sddmTabRoot.isVideoPreview) videoHost.rebuildVideo(true);
                                }
                                function onVisibleChanged() {
                                    if (videoHost.videoItem) videoHost.videoItem.autoPlay = sddmTabRoot.demoPlaying;
                                    if (!videoHost.playerObj) return;
                                    if (sddmTabRoot.visible && sddmTabRoot.demoPlaying) videoHost.playerObj.play();
                                    else videoHost.playerObj.pause();
                                }
                                function onDemoPlayingChanged() {
                                    if (videoHost.videoItem) videoHost.videoItem.autoPlay = sddmTabRoot.demoPlaying;
                                    if (!videoHost.playerObj) return;
                                    if (sddmTabRoot.demoPlaying && sddmTabRoot.visible) videoHost.playerObj.play();
                                    else videoHost.playerObj.pause();
                                }
                            }

                            Component.onCompleted: rebuildVideo(false)
                        }
                    }

                    // Classic/lens greeter smoke wash when blurred
                    Rectangle {
                        anchors.fill: parent
                        visible: sddmTabRoot.greeterBlurActive
                        color: Qt.rgba(0, 0, 0, 0.36)
                        z: 1
                    }

                    // Subtle scrim inside monitor when HUD overlays it in narrow mode
                    Rectangle {
                        anchors.fill: parent
                        visible: !previewCard.isPillarboxed
                        z: 1
                        gradient: Gradient {
                            GradientStop { position: 0.0;  color: Qt.rgba(0, 0, 0, 0.45) }
                            GradientStop { position: 0.16; color: Qt.rgba(0, 0, 0, 0.0) }
                            GradientStop { position: 0.82; color: Qt.rgba(0, 0, 0, 0.0) }
                            GradientStop { position: 1.0;  color: Qt.rgba(0, 0, 0, 0.56) }
                        }
                    }

                    // ── Greeter Stage inside the exact 16:9 Monitor ──
                    Item {
                        id: greeterStage
                        visible: sddmTabRoot.showGreeterOverlay
                        anchors.fill: parent
                        anchors.leftMargin: sddmTabRoot.sc(16)
                        anchors.rightMargin: sddmTabRoot.sc(16)
                        anchors.topMargin: previewCard.isPillarboxed ? sddmTabRoot.sc(14) : sddmTabRoot.sc(42)
                        anchors.bottomMargin: previewCard.isPillarboxed ? sddmTabRoot.sc(14) : sddmTabRoot.sc(42)
                        z: 3

                        MouseArea {
                            anchors.fill: parent
                            enabled: sddmTabRoot.classicStyle
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.previewState = (sddmTabRoot.previewState === "clock" ? "login" : "clock")
                        }

                        ColumnLayout {
                            x: (sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle)
                                ? 0
                                : Math.round((parent.width - implicitWidth) / 2)
                            y: (sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle)
                                ? Math.max(0, parent.height - implicitHeight)
                                : Math.round((parent.height - implicitHeight) / 2)
                            spacing: sddmTabRoot.sc(7)

                            // Clock Pill
                            Rectangle {
                                Layout.alignment: sddmTabRoot.coverLikeStyle ? Qt.AlignLeft : Qt.AlignHCenter
                                visible: !sddmTabRoot.frameLikeStyle
                                    && (sddmTabRoot.coverLikeStyle || sddmTabRoot.previewState === "clock")
                                implicitWidth: clkCol.implicitWidth + sddmTabRoot.sc(26)
                                implicitHeight: clkCol.implicitHeight + sddmTabRoot.sc(12)
                                radius: sddmTabRoot.sc(14)
                                color: sddmTabRoot.realStyle === "lens"
                                    ? Qt.rgba(0.06, 0.07, 0.11, 0.58)
                                    : Qt.rgba(0.05, 0.06, 0.09, 0.42)
                                border.width: sddmTabRoot.realStyle === "lens" ? 1 : 0
                                border.color: Qt.rgba(1, 1, 1, 0.16)

                                ColumnLayout {
                                    id: clkCol
                                    anchors.centerIn: parent
                                    spacing: sddmTabRoot.sc(1)

                                    Text {
                                        Layout.alignment: sddmTabRoot.coverLikeStyle ? Qt.AlignLeft : Qt.AlignHCenter
                                        text: Qt.formatTime(sddmTabRoot.now, sddmTabRoot.clockFormat)
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.coverLikeStyle ? sddmTabRoot.sc(34)
                                            : (sddmTabRoot.previewState === "clock" ? sddmTabRoot.sc(40) : sddmTabRoot.sc(30))
                                        font.bold: true
                                        color: sddmTabRoot.themeOnSurface
                                    }

                                    Text {
                                        Layout.alignment: sddmTabRoot.coverLikeStyle ? Qt.AlignLeft : Qt.AlignHCenter
                                        text: Qt.formatDate(sddmTabRoot.now, "dddd, d MMMM")
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(9.5)
                                        color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.90)
                                    }

                                    Text {
                                        Layout.alignment: Qt.AlignHCenter
                                        visible: sddmTabRoot.classicStyle && sddmTabRoot.previewState === "clock"
                                        text: "Click preview to toggle login box"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(8.5)
                                        color: Qt.alpha(sddmTabRoot.themeOnSurfaceVariant, 0.95)
                                    }
                                }
                            }

                            // SDDM User & Password Card
                            Rectangle {
                                Layout.alignment: (sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle)
                                    ? Qt.AlignLeft : Qt.AlignHCenter
                                visible: sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle
                                    || sddmTabRoot.previewState === "login"
                                implicitWidth: sddmTabRoot.sc(230)
                                implicitHeight: sddmTabRoot.sc(76)
                                radius: sddmTabRoot.sc(14)
                                color: Qt.alpha(sddmTabRoot.themeSurfaceCol, 0.86)
                                border.width: 1
                                border.color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.22)

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: sddmTabRoot.sc(9)
                                    spacing: sddmTabRoot.sc(7)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: sddmTabRoot.sc(7)

                                        Rectangle {
                                            width: sddmTabRoot.sc(24); height: sddmTabRoot.sc(24); radius: sddmTabRoot.sc(12)
                                            clip: true
                                            color: Qt.alpha(sddmTabRoot.themeAccent, 0.35)
                                            border.width: 1
                                            border.color: sddmTabRoot.themeAccent
                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰀄"
                                                font.family: ThemeBackend.iconFont
                                                font.pixelSize: sddmTabRoot.sc(12)
                                                color: "#ffffff"
                                            }
                                            Image {
                                                anchors.fill: parent
                                                source: sddmTabRoot.userFace !== "" ? ("file://" + sddmTabRoot.userFace) : ""
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                visible: status === Image.Ready
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            text: Quickshell.env("USER") || "user"
                                            font.family: ThemeBackend.fontFamily
                                            font.pixelSize: sddmTabRoot.sc(10.5)
                                            font.bold: true
                                            color: sddmTabRoot.themeOnSurface
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            implicitWidth: sesTxt.implicitWidth + sddmTabRoot.sc(12)
                                            implicitHeight: sddmTabRoot.sc(18)
                                            radius: sddmTabRoot.sc(6)
                                            color: Qt.rgba(1, 1, 1, 0.14)
                                            Text {
                                                id: sesTxt
                                                anchors.centerIn: parent
                                                text: sddmTabRoot.sessionLabel
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: sddmTabRoot.sc(8.5)
                                                font.bold: true
                                                color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.92)
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: sddmTabRoot.sc(26)
                                        radius: sddmTabRoot.sc(8)
                                        color: Qt.rgba(0, 0, 0, 0.28)
                                        border.width: 1
                                        border.color: sddmTabRoot.demoStep >= 9 ? sddmTabRoot.colOk : Qt.rgba(1, 1, 1, 0.16)

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: sddmTabRoot.sc(9)
                                            anchors.rightMargin: sddmTabRoot.sc(4)

                                            Text {
                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 0
                                                readonly property int dotCount: Math.min(8, sddmTabRoot.demoStep)
                                                text: sddmTabRoot.demoStep >= 9
                                                    ? "Unlocking session…"
                                                    : (dotCount === 0 ? "Password…" : "•".repeat(dotCount))
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: sddmTabRoot.sc(9.5)
                                                color: sddmTabRoot.demoStep >= 9
                                                    ? sddmTabRoot.colOk
                                                    : (dotCount === 0
                                                        ? Qt.alpha(sddmTabRoot.themeOnSurface, 0.5)
                                                        : sddmTabRoot.themeOnSurface)
                                                elide: Text.ElideRight
                                            }

                                            Rectangle {
                                                width: sddmTabRoot.sc(18); height: sddmTabRoot.sc(18); radius: sddmTabRoot.sc(5)
                                                color: sddmTabRoot.demoStep >= 9 ? sddmTabRoot.colOk : sddmTabRoot.themeAccent
                                                Text {
                                                    anchors.centerIn: parent
                                                    text: sddmTabRoot.demoStep >= 9 ? "󰄬" : "󰅂"
                                                    font.family: ThemeBackend.iconFont
                                                    font.pixelSize: sddmTabRoot.sc(10)
                                                    color: ThemeBackend.crust
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // ── Top HUD Bar (floats cleanly at outer card corners) ──
                RowLayout {
                    id: topHudBar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: sddmTabRoot.sc(10)
                    spacing: sddmTabRoot.sc(6)
                    z: 5

                    Rectangle {
                        implicitWidth: srcRow.implicitWidth + sddmTabRoot.sc(6)
                        implicitHeight: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(13)
                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : Qt.rgba(0.06, 0.07, 0.10, 0.78)
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.16)

                        Row {
                            id: srcRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(2)

                            Repeater {
                                model: [
                                    { id: "desktop", label: "Desktop Live" },
                                    { id: "sddm",    label: "SDDM Current" }
                                ]
                                Rectangle {
                                    required property var modelData
                                    readonly property bool act: sddmTabRoot.previewSourceMode === modelData.id
                                    height: sddmTabRoot.sc(20)
                                    width: sLbl.implicitWidth + sddmTabRoot.sc(14)
                                    radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(5) : sddmTabRoot.sc(10)
                                    color: act
                                        ? (sddmTabRoot.isBrutal ? sddmTabRoot.brutalPurple : ThemeBackend.mauve)
                                        : (sddmTabRoot.isBrutal && segMa.containsMouse ? sddmTabRoot.brutalYellow : "transparent")
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Text {
                                        id: sLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(9)
                                        font.bold: act
                                        color: act
                                            ? (sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.crust)
                                            : (sddmTabRoot.isBrutal ? sddmTabRoot.brutalInkSub : "#ffffff")
                                    }

                                    MouseArea {
                                        id: segMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: sddmTabRoot.previewSourceMode = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: liveTagRow.implicitWidth + sddmTabRoot.sc(12)
                        implicitHeight: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(13)
                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : Qt.rgba(0.06, 0.07, 0.10, 0.78)
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.14)

                        RowLayout {
                            id: liveTagRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(5)
                            Rectangle {
                                width: sddmTabRoot.sc(6); height: sddmTabRoot.sc(6); radius: sddmTabRoot.sc(3)
                                color: sddmTabRoot.isBrutal
                                    ? (sddmTabRoot.isVideoPreview ? sddmTabRoot.brutalPurple : sddmTabRoot.brutalTeal)
                                    : (sddmTabRoot.isVideoPreview ? sddmTabRoot.colVid : sddmTabRoot.colOk)
                            }
                            Text {
                                text: sddmTabRoot.isVideoPreview ? "VIDEO WP" : (sddmTabRoot.isGifPreview ? "GIF WP" : "LIVE")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(8)
                                font.bold: true
                                font.letterSpacing: 0.6
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : "#ffffff"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: sddmTabRoot.sc(26); height: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(13)
                        color: sddmTabRoot.isBrutal
                            ? (!sddmTabRoot.showGreeterOverlay ? sddmTabRoot.brutalPurple
                                : (eyeMa.containsMouse ? sddmTabRoot.brutalYellow : sddmTabRoot.brutalCream))
                            : (!sddmTabRoot.showGreeterOverlay
                                ? ThemeBackend.mauve
                                : (eyeMa.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0.06, 0.07, 0.10, 0.78)))
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                            : (!sddmTabRoot.showGreeterOverlay ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.18))
                        Text {
                            anchors.centerIn: parent
                            text: sddmTabRoot.showGreeterOverlay ? "󰈈" : "󰈉"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: sddmTabRoot.sc(12)
                            color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                : (!sddmTabRoot.showGreeterOverlay ? ThemeBackend.crust : "#ffffff")
                        }
                        MouseArea {
                            id: eyeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.showGreeterOverlay = !sddmTabRoot.showGreeterOverlay
                        }
                    }

                    Rectangle {
                        implicitWidth: fitRow.implicitWidth + sddmTabRoot.sc(12)
                        implicitHeight: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(13)
                        color: sddmTabRoot.isBrutal
                            ? (sddmTabRoot.previewFitFull ? sddmTabRoot.brutalPurple
                                : (fitMa.containsMouse ? sddmTabRoot.brutalYellow : sddmTabRoot.brutalCream))
                            : (sddmTabRoot.previewFitFull
                                ? ThemeBackend.mauve
                                : (fitMa.containsMouse ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0.06, 0.07, 0.10, 0.78)))
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                            : (sddmTabRoot.previewFitFull ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.18))

                        RowLayout {
                            id: fitRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(4)
                            Text {
                                text: sddmTabRoot.previewFitFull ? "󰁌" : "󰊓"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(11)
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                    : (sddmTabRoot.previewFitFull ? ThemeBackend.crust : "#ffffff")
                            }
                            Text {
                                text: sddmTabRoot.previewFitFull ? "Full Fit" : "Fill"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(8.5)
                                font.bold: true
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                    : (sddmTabRoot.previewFitFull ? ThemeBackend.crust : "#ffffff")
                            }
                        }

                        MouseArea {
                            id: fitMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.previewFitFull = !sddmTabRoot.previewFitFull
                        }
                    }

                    Rectangle {
                        width: sddmTabRoot.sc(26); height: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(13)
                        color: sddmTabRoot.isBrutal
                            ? (playMa.containsMouse ? sddmTabRoot.brutalYellow : sddmTabRoot.brutalCream)
                            : (playMa.containsMouse ? ThemeBackend.mauve : Qt.rgba(0.06, 0.07, 0.10, 0.78))
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: sddmTabRoot.demoPlaying ? "󰏤" : "󰐊"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: sddmTabRoot.sc(12)
                            color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                : (playMa.containsMouse ? ThemeBackend.crust : "#ffffff")
                        }
                        MouseArea {
                            id: playMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.demoPlaying = !sddmTabRoot.demoPlaying
                        }
                    }

                    Rectangle {
                        implicitWidth: testBtnRow.implicitWidth + sddmTabRoot.sc(14)
                        implicitHeight: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(13)
                        color: sddmTabRoot.isBrutal
                            ? (testMa.containsMouse ? sddmTabRoot.brutalYellow : sddmTabRoot.brutalCream)
                            : (testMa.containsMouse ? ThemeBackend.mauve : Qt.rgba(0.06, 0.07, 0.10, 0.78))
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.18)

                        RowLayout {
                            id: testBtnRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(4)
                            Text {
                                text: "󰍹"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(11)
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                    : (testMa.containsMouse ? ThemeBackend.crust : "#ffffff")
                            }
                            Text {
                                text: "Test Window"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(9)
                                font.bold: true
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                    : (testMa.containsMouse ? ThemeBackend.crust : "#ffffff")
                            }
                        }
                        MouseArea {
                            id: testMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.launchTestWindow()
                        }
                    }
                }

                // ── Bottom HUD Bar (compact left filename + right theme & sync pills) ──
                RowLayout {
                    id: bottomHudBar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: sddmTabRoot.sc(10)
                    spacing: sddmTabRoot.sc(6)
                    z: 5

                    Rectangle {
                        readonly property real maxFnW: Math.max(sddmTabRoot.sc(120), previewCard.width * 0.36)
                        Layout.maximumWidth: maxFnW
                        implicitWidth: Math.min(maxFnW, fnIcon.implicitWidth + fnText.implicitWidth + sddmTabRoot.sc(22))
                        implicitHeight: sddmTabRoot.sc(24)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(6) : sddmTabRoot.sc(8)
                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : Qt.rgba(0.06, 0.07, 0.10, 0.80)
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.15)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: sddmTabRoot.sc(8)
                            anchors.rightMargin: sddmTabRoot.sc(8)
                            spacing: sddmTabRoot.sc(5)

                            Text {
                                id: fnIcon
                                text: sddmTabRoot.isVideoPreview ? "󰕧" : "󰸉"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(11)
                                color: sddmTabRoot.isBrutal
                                    ? (sddmTabRoot.isVideoPreview ? sddmTabRoot.brutalPurple : Qt.darker(sddmTabRoot.brutalTeal, 1.5))
                                    : (sddmTabRoot.isVideoPreview ? sddmTabRoot.colVid : ThemeBackend.mauve)
                            }

                            Text {
                                id: fnText
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: sddmTabRoot.basenameOf(sddmTabRoot.activePreviewPath)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(9)
                                font.bold: true
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : "#ffffff"
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: thPill.implicitWidth + sddmTabRoot.sc(16)
                        implicitHeight: sddmTabRoot.sc(24)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(6) : sddmTabRoot.sc(8)
                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : Qt.rgba(0.06, 0.07, 0.10, 0.80)
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.16)
                        Text {
                            id: thPill
                            anchors.centerIn: parent
                            text: "Theme: " + sddmTabRoot.themeDisplayName
                                + (sddmTabRoot.themeStyleHint ? " • " + sddmTabRoot.themeStyleHint : "")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: sddmTabRoot.sc(8.5)
                            font.bold: true
                            color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : "#ffffff"
                        }
                    }

                    Rectangle {
                        readonly property color badgeCol: sddmTabRoot.sddmMatches ? sddmTabRoot.colOk : sddmTabRoot.colWarn
                        implicitWidth: syncPillRow.implicitWidth + sddmTabRoot.sc(14)
                        implicitHeight: sddmTabRoot.sc(24)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(6) : sddmTabRoot.sc(8)
                        color: sddmTabRoot.isBrutal
                            ? (sddmTabRoot.sddmMatches ? sddmTabRoot.brutalTeal : sddmTabRoot.brutalYellow)
                            : (sddmTabRoot.sddmMatches
                                ? Qt.rgba(0.08, 0.22, 0.13, 0.90)
                                : Qt.rgba(0.24, 0.17, 0.06, 0.90))
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.alpha(badgeCol, 0.78)

                        RowLayout {
                            id: syncPillRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(4)
                            Text {
                                text: sddmTabRoot.sddmMatches ? "󰄬" : "󰀦"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(10)
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : parent.parent.badgeCol
                            }
                            Text {
                                text: sddmTabRoot.sddmMatches ? "Synced" : "Differs"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(8.5)
                                font.bold: true
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : parent.parent.badgeCol
                            }
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════
            // 2. WALLPAPER SYNC CONTROLS
            // ══════════════════════════════════════════════
            SettingsBlob {
                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰌾"
                    title: I18n.t("guide.sddm.sync.title", "Sync wallpaper with desktop")
                    description: I18n.t("guide.sddm.sync.desc", "Show the same wallpaper on the login screen, updated in realtime")

                    Toggle {
                        id: syncToggle
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sddmTabRoot.currentSync
                        accentColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalTeal : ThemeBackend.mauve
                        baseColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : ThemeBackend.surface1
                        handleColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.crust
                        handleOffColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.text
                        onToggled: function(val) {
                            sddmTabRoot.currentSync = val;
                            sddmTabRoot.updateSddmSetting("syncWallpaper", val);
                            sddmTabRoot.statusIsError = false;
                            sddmTabRoot.statusText = val
                                ? "Wallpaper sync on — applying current wallpaper to SDDM"
                                : "Wallpaper sync off — login screen keeps its current background";
                            if (val) sddmTabRoot.runApplyWallpaper();
                        }
                    }
                }

                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: sddmTabRoot.isVideoPreview ? "󰕧" : "󰸉"
                    title: I18n.t("guide.sddm.desktop.title", "Desktop wallpaper")
                    description: sddmTabRoot.wpBasename()
                        + (sddmTabRoot.isVideoPreview ? "  •  Video" : (sddmTabRoot.isGifPreview ? "  •  Animated GIF" : ""))

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: sddmTabRoot.sc(32)
                        horizontalPadding: sddmTabRoot.sc(14)
                        buttonText: I18n.t("guide.sddm.apply_now", "Apply to SDDM now")
                        buttonIcon: "󰌾"
                        iconFontSize: sddmTabRoot.sc(15)
                        textFontSize: sddmTabRoot.sc(11)
                        accentColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalPurple : ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: sddmTabRoot.runApplyWallpaper()
                    }
                }
            }

            // ══════════════════════════════════════════════
            // 3. LOGIN THEME SELECTOR & STYLE
            // ══════════════════════════════════════════════
            SettingsBlob {
                z: 10

                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰏘"
                    title: I18n.t("guide.sddm.theme.title", "Login theme (SDDM)")
                    description: (sddmTabRoot.currentTheme ? sddmTabRoot.currentTheme : "No theme detected") + "  •  " + sddmTabRoot.bgBasename()

                    RowLayout {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        spacing: sddmTabRoot.sc(6)

                        Rectangle {
                            width: sddmTabRoot.sc(32)
                            height: sddmTabRoot.sc(32)
                            radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : ThemeBackend.borderRadius
                            color: sddmTabRoot.isBrutal
                                ? (refThMa.containsMouse ? sddmTabRoot.brutalYellow : sddmTabRoot.brutalCream)
                                : (refThMa.containsMouse ? ThemeBackend.surface1 : Qt.alpha(ThemeBackend.surface0, 0.9))
                            border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                            border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.14)

                            Text {
                                anchors.centerIn: parent
                                text: "󰑐"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(13)
                                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                    : (refThMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.text)
                            }

                            MouseArea {
                                id: refThMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    sddmTabRoot.refreshInfo();
                                    sddmTabRoot.statusIsError = false;
                                    sddmTabRoot.statusText = "Refreshing installed SDDM themes…";
                                }
                            }
                        }

                        Dropdown {
                            id: themeDropdown
                            implicitWidth: sddmTabRoot.sc(200)
                            implicitHeight: sddmTabRoot.sc(32)
                            options: sddmTabRoot.infoThemes
                            placeholderText: sddmTabRoot.currentTheme
                                ? sddmTabRoot.currentTheme
                                : I18n.t("common.select", "Select theme")
                            accentColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalPurple : ThemeBackend.mauve
                            baseColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : ThemeBackend.surface0
                            hoverColor: sddmTabRoot.isBrutal ? "#ffffff" : ThemeBackend.surface1
                            dropdownColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCream : ThemeBackend.surface0
                            borderColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.rgba(1, 1, 1, 0.14)
                            textColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.text
                            activeTextColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.crust
                            fontPixelSize: sddmTabRoot.sc(11)
                            onClicked: sddmTabRoot.refreshInfo()
                            onValueChanged: function(index, value) {
                                sddmTabRoot.selectedTheme = value;
                                sddmTabRoot.styleOverride = "";
                                sddmTabRoot.styleOverrideTheme = "";
                                sddmTabRoot.previewState = "clock";
                                sddmTabRoot.wpRev++;
                                sddmTabRoot.statusIsError = false;
                                sddmTabRoot.statusText = value === sddmTabRoot.currentTheme
                                    ? "Previewing current login theme (" + value + ")"
                                    : "Previewing theme " + value + " — press Apply theme (pkexec) to use it";
                            }
                        }
                    }
                }

                // Login look (only themes that offer several, e.g. ii-pixel in
                // niri/iNiR: classic + iris cover/frame/lens). Hidden otherwise.
                // iRiS-style design cards (like iNiR's widget Look tab): a mini
                // preview carved from the real wallpaper per look, name + desc,
                // selected card turns white with a check badge.
                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    hiddenByConfig: !sddmTabRoot.themeHasStyles
                    icon: "󰏗"
                    title: I18n.t("guide.sddm.style.title", "Login style")
                    description: {
                        switch (sddmTabRoot.currentStyle) {
                        case "cover": return "iRiS Cover — picture sharp, clock in a corner";
                        case "frame": return "iRiS Frame — picture hung in a mat";
                        case "lens": return "iRiS Lens — time cut out of the picture";
                        default: return "Classic — clock first, click to login";
                        }
                    }

                    bottomContent: GridLayout {
                        Layout.fillWidth: true
                        columns: Math.max(2, Math.min(4, Math.floor(width / sddmTabRoot.sc(150))))
                        columnSpacing: sddmTabRoot.sc(8)
                        rowSpacing: sddmTabRoot.sc(8)

                        Repeater {
                            model: [
                                { id: "classic", name: "Classic", desc: "Clock, then login" },
                                { id: "cover", name: "Cover", desc: "Sharp picture, corner clock" },
                                { id: "frame", name: "Frame", desc: "Picture in a mat" },
                                { id: "lens", name: "Lens", desc: "Time cut from picture" }
                            ]

                            delegate: Rectangle {
                                id: styleCard
                                required property var modelData
                                readonly property bool selected: sddmTabRoot.currentStyle === modelData.id
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                implicitHeight: sddmTabRoot.sc(108)
                                radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(12)
                                color: sddmTabRoot.isBrutal
                                    ? (selected ? "#ffffff" : sddmTabRoot.brutalCreamAlt)
                                    : (selected ? "#ffffff" : Qt.alpha(ThemeBackend.surface0, 0.55))
                                border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder
                                    : (selected ? sddmTabRoot.sc(2) : 1)
                                border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                    : (selected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.12))
                                clip: true
                                Behavior on color { ColorAnimation { duration: 150 } }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: sddmTabRoot.sc(8)
                                    spacing: sddmTabRoot.sc(5)

                                    // Mini preview of this look, from the real wallpaper
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: sddmTabRoot.sc(46)
                                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(8)
                                        border.width: sddmTabRoot.isBrutal ? Math.max(1.5, Math.round(sddmTabRoot.sc(1.6))) : 0
                                        border.color: sddmTabRoot.brutalInk
                                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCreamAlt : ThemeBackend.surface2
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: styleCard.modelData.id === "frame" ? sddmTabRoot.sc(5) : 0
                                            anchors.bottomMargin: styleCard.modelData.id === "frame" ? sddmTabRoot.sc(11) : 0
                                            source: sddmTabRoot.styleCardSource
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            sourceSize.width: sddmTabRoot.sc(320)
                                            visible: sddmTabRoot.styleCardSource !== ""
                                            layer.enabled: styleCard.modelData.id === "lens"
                                            layer.effect: MultiEffect { blurEnabled: true; blurMax: 24; blur: 0.7 }
                                        }

                                        // Classic: centered clock pill
                                        Rectangle {
                                            visible: styleCard.modelData.id === "classic"
                                            anchors.centerIn: parent
                                            width: sddmTabRoot.sc(36)
                                            height: sddmTabRoot.sc(20)
                                            radius: sddmTabRoot.sc(10)
                                            color: Qt.rgba(0, 0, 0, 0.5)
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: sddmTabRoot.sc(3)
                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: sddmTabRoot.sc(18); height: sddmTabRoot.sc(3)
                                                    radius: sddmTabRoot.sc(1.5)
                                                    color: "#ffffff"
                                                }
                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: sddmTabRoot.sc(11); height: sddmTabRoot.sc(2.5)
                                                    radius: sddmTabRoot.sc(1.2)
                                                    color: Qt.rgba(1, 1, 1, 0.75)
                                                }
                                            }
                                        }

                                        // Cover: clock bars bottom-left, picture sharp
                                        Column {
                                            visible: styleCard.modelData.id === "cover"
                                            anchors.left: parent.left
                                            anchors.bottom: parent.bottom
                                            anchors.margins: sddmTabRoot.sc(6)
                                            spacing: sddmTabRoot.sc(3)
                                            Rectangle {
                                                width: sddmTabRoot.sc(24); height: sddmTabRoot.sc(5)
                                                radius: sddmTabRoot.sc(2.5)
                                                color: "#ffffff"
                                            }
                                            Rectangle {
                                                width: sddmTabRoot.sc(15); height: sddmTabRoot.sc(3.5)
                                                radius: sddmTabRoot.sc(1.7)
                                                color: Qt.rgba(1, 1, 1, 0.8)
                                            }
                                        }

                                        // Frame: small bar centered in the mat below the picture
                                        Rectangle {
                                            visible: styleCard.modelData.id === "frame"
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: sddmTabRoot.sc(4)
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: sddmTabRoot.sc(18); height: sddmTabRoot.sc(3)
                                            radius: sddmTabRoot.sc(1.5)
                                            color: Qt.alpha(ThemeBackend.text, 0.65)
                                        }

                                        // Lens: ring cut into the blurred picture + clock bar
                                        Rectangle {
                                            visible: styleCard.modelData.id === "lens"
                                            anchors.left: parent.left
                                            anchors.leftMargin: sddmTabRoot.sc(9)
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: sddmTabRoot.sc(26); height: sddmTabRoot.sc(26)
                                            radius: sddmTabRoot.sc(13)
                                            color: "transparent"
                                            border.width: sddmTabRoot.sc(2)
                                            border.color: "#ffffff"
                                        }
                                        Rectangle {
                                            visible: styleCard.modelData.id === "lens"
                                            anchors.left: parent.left
                                            anchors.bottom: parent.bottom
                                            anchors.margins: sddmTabRoot.sc(6)
                                            width: sddmTabRoot.sc(18); height: sddmTabRoot.sc(4)
                                            radius: sddmTabRoot.sc(2)
                                            color: "#ffffff"
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: styleCard.modelData.name
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(11.5)
                                        font.bold: true
                                        horizontalAlignment: Text.AlignHCenter
                                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                            : (styleCard.selected ? "#17171f" : ThemeBackend.text)
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: styleCard.modelData.desc
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(9)
                                        horizontalAlignment: Text.AlignHCenter
                                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInkSub
                                            : (styleCard.selected ? Qt.rgba(0.09, 0.09, 0.12, 0.62) : ThemeBackend.subtext0)
                                        elide: Text.ElideRight
                                    }
                                }

                                // Selected check badge (iRiS-style)
                                Rectangle {
                                    visible: styleCard.selected
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: sddmTabRoot.sc(6)
                                    width: sddmTabRoot.sc(16)
                                    height: sddmTabRoot.sc(16)
                                    radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(5) : sddmTabRoot.sc(8)
                                    color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalYellow : ThemeBackend.mauve
                                    border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 0
                                    border.color: sddmTabRoot.brutalInk
                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(10)
                                        font.bold: true
                                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.crust
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: sddmTabRoot.setLoginStyle(styleCard.modelData.id)
                                }
                            }
                        }
                    }
                }

                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰏗"
                    title: I18n.t("guide.sddm.theme_apply.title", "Apply login theme")
                    description: I18n.t("guide.sddm.theme_apply.desc", "Requires admin approval (pkexec); takes effect at next login")

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: sddmTabRoot.sc(32)
                        horizontalPadding: sddmTabRoot.sc(14)
                        buttonText: I18n.t("guide.sddm.theme_apply.btn", "Apply theme")
                        buttonIcon: "󰏘"
                        iconFontSize: sddmTabRoot.sc(15)
                        textFontSize: sddmTabRoot.sc(11)
                        accentColor: sddmTabRoot.isBrutal ? sddmTabRoot.brutalPurple : ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: {
                            let t = sddmTabRoot.selectedTheme || sddmTabRoot.currentTheme;
                            sddmTabRoot.runApplyTheme(t);
                        }
                    }
                }
            }

            // ══════════════════════════════════════════════
            // 4. STATUS & QUICK SYNC BANNER
            // ══════════════════════════════════════════════
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.max(sddmTabRoot.sc(42), statusBannerRow.implicitHeight + sddmTabRoot.sc(16))
                radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(8) : sddmTabRoot.sc(12)
                readonly property color stCol: sddmTabRoot.statusText !== ""
                    ? (sddmTabRoot.statusIsError ? sddmTabRoot.colErr : ThemeBackend.mauve)
                    : (sddmTabRoot.sddmMatches ? sddmTabRoot.colOk : sddmTabRoot.colWarn)
                // Darkened pastels keep the icon legible on cream (standard uses stCol)
                readonly property color stColB: sddmTabRoot.statusText !== ""
                    ? (sddmTabRoot.statusIsError ? Qt.darker(sddmTabRoot.brutalCoral, 1.45) : Qt.darker(sddmTabRoot.brutalTeal, 1.55))
                    : (sddmTabRoot.sddmMatches ? Qt.darker(sddmTabRoot.brutalTeal, 1.55) : Qt.darker(sddmTabRoot.brutalYellow, 1.7))
                color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalCreamAlt : Qt.alpha(stCol, 0.14)
                border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.alpha(stCol, 0.45)

                RowLayout {
                    id: statusBannerRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: sddmTabRoot.sc(12)
                    anchors.rightMargin: sddmTabRoot.sc(10)
                    spacing: sddmTabRoot.sc(9)

                    Text {
                        text: sddmTabRoot.statusText !== ""
                            ? (sddmTabRoot.statusIsError ? "󰅙" : "󰄬")
                            : (sddmTabRoot.sddmMatches ? "󰄬" : "󰀦")
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: sddmTabRoot.sc(15)
                        color: sddmTabRoot.isBrutal ? parent.parent.stColB : parent.parent.stCol
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: sddmTabRoot.statusText !== ""
                            ? sddmTabRoot.statusText
                            : (sddmTabRoot.sddmMatches
                                ? I18n.t("guide.sddm.matches", "Login screen matches the desktop wallpaper")
                                : I18n.t("guide.sddm.nomatch", "Login screen differs from the desktop wallpaper"))
                        color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: sddmTabRoot.sc(11)
                        wrapMode: Text.WordWrap
                    }

                    // Quick action pill right on the banner when login screen differs
                    Rectangle {
                        visible: !sddmTabRoot.sddmMatches && sddmTabRoot.statusText === ""
                        implicitWidth: qSyncTxt.implicitWidth + sddmTabRoot.sc(16)
                        implicitHeight: sddmTabRoot.sc(24)
                        radius: sddmTabRoot.isBrutal ? sddmTabRoot.sc(5) : sddmTabRoot.sc(7)
                        color: sddmTabRoot.isBrutal
                            ? (qSyncMa.containsMouse ? sddmTabRoot.brutalYellow : sddmTabRoot.brutalTeal)
                            : (qSyncMa.containsMouse ? sddmTabRoot.colWarn : Qt.alpha(sddmTabRoot.colWarn, 0.22))
                        border.width: sddmTabRoot.isBrutal ? sddmTabRoot.brutalBorder : 1
                        border.color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk : Qt.alpha(sddmTabRoot.colWarn, 0.65)
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text {
                            id: qSyncTxt
                            anchors.centerIn: parent
                            text: "Sync now"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: sddmTabRoot.sc(9.5)
                            font.bold: true
                            color: sddmTabRoot.isBrutal ? sddmTabRoot.brutalInk
                                : (qSyncMa.containsMouse ? ThemeBackend.crust : sddmTabRoot.colWarn)
                        }

                        MouseArea {
                            id: qSyncMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.runApplyWallpaper()
                        }
                    }
                }
            }
        }
    }
}