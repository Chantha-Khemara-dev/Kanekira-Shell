import QtQuick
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
    // Instant preview of a style picked in the UI, before the backend confirms.
    property string styleOverride: ""
    property string styleOverrideTheme: ""
    property bool sddmMatches: false
    property string statusText: ""
    property bool statusIsError: false

    // Live preview state
    property string previewSourceMode: "desktop" // "desktop" | "sddm"
    property bool demoPlaying: true
    property int demoStep: 0
    property int wpRev: 0
    property date now: new Date()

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

    // ── Real greeter layout, selected the same way ii-pixel's Main.qml does:
    // appearance != "iris" → ClassicLogin; "iris" → irisStyles[irisLoginStyle]. ──
    property string previewState: "clock" // classic: "clock" view → click → "login" view
    readonly property var activeThemeStyles: themeStylesMap[activeThemeName] || []
    readonly property bool themeHasStyles: activeThemeStyles.length > 0
    // Effective login look: UI override first, else the theme's real config
    // (theme.conf merged with theme.conf.user by the backend).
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
    // Real greeter blurs the wallpaper behind the login view (classic) / always (lens).
    readonly property bool greeterBlurActive: previewSourceMode === "sddm"
        && (realStyle === "lens" || (classicStyle && previewState === "login"))
    readonly property string clockFormat: {
        let f = String(activeThemeConf.irisclockformat || "").toLowerCase();
        if (f.indexOf("12") !== -1 || f === "hh:mm") return "hh:mm";
        return classicStyle ? "hh:mm" : "HH:mm";
    }
    readonly property color themeOnSurface: isHexColor(activeThemeConf.onsurfacecolor)
        ? activeThemeConf.onsurfacecolor : "#ffffff"
    readonly property color themeOnSurfaceVariant: isHexColor(activeThemeConf.onsurfacevariantcolor)
        ? activeThemeConf.onsurfacevariantcolor : ThemeBackend.subtext0
    readonly property color themeSurfaceCol: isHexColor(activeThemeConf.surfacecontainercolor)
        ? activeThemeConf.surfacecontainercolor
        : (isHexColor(activeThemeConf.surfacecolor) ? activeThemeConf.surfacecolor : ThemeBackend.surface0)

    function isHexColor(c) {
        return /^#[0-9a-fA-F]{6}$/.test(String(c || ""));
    }

    // Static stand-in shown under/behind a video preview (and if QtMultimedia fails).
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
    readonly property string shellRel1: Quickshell.shellPath("../scripts/bin/sync-wallpaper.py")
    readonly property string shellRel2: Quickshell.shellPath("../../scripts/bin/sync-wallpaper.py")
    readonly property string shellRel3: Quickshell.shellPath("../../../scripts/bin/sync-wallpaper.py")
    readonly property string helperRel1: Quickshell.shellPath("../scripts/bin/sddm-apply-theme.sh")
    readonly property string helperRel2: Quickshell.shellPath("../../scripts/bin/sddm-apply-theme.sh")
    readonly property string helperRel3: Quickshell.shellPath("../../../scripts/bin/sddm-apply-theme.sh")

    readonly property string pyResolverScript:
        "import os, sys, json, glob, subprocess\n" +
        "candidates = [p for p in sys.argv[1:] if p]\n" +
        "for p in candidates:\n" +
        "    if os.path.isfile(p):\n" +
        "        r = subprocess.run([sys.executable, p, '--sddm-info'], capture_output=True, text=True)\n" +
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
        "                        cur_theme = s.split('=', 1)[1].strip().strip('\"\\'')\n" +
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
        "                            val = s.split('=', 1)[1].strip().strip('\"\\'')\n" +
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
        "matches = bool(desk_wp and sddm_bg and os.path.realpath(desk_wp) == os.path.realpath(sddm_bg))\n" +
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

    // Dropdown.currentIndex is a plain property (assigning breaks any binding),
    // so sync it imperatively whenever theme info (re)loads.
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
        // The greeter is a normal fullscreen window: it would open *behind*
        // this top-layer settings popup and look like nothing happened.
        // Hide Settings first (minimized, not closed) so it takes focus.
        if (sddmTabRoot.rootObj && typeof sddmTabRoot.rootObj.minimize === "function") {
            sddmTabRoot.rootObj.minimize();
        } else if (sddmTabRoot.rootObj && typeof sddmTabRoot.rootObj.closePopup === "function") {
            sddmTabRoot.rootObj.closePopup();
        }
        testWindowProc.running = true;
        sddmTabRoot.statusIsError = false;
        sddmTabRoot.statusText = "Launching SDDM test window (" + t + ")…";
    }

    // iNiR/niri-style login look picker: preview switches instantly, then the
    // choice is written into the theme (theme.conf.user) via the backend.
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
            "t=\"$1\"; s=\"$2\"; shift 2; for p in \"$@\"; do [ -f \"$p\" ] && exec python3 \"$p\" --sddm-style \"$t\" \"$s\"; done; exit 1",
            "sh", t, style,
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.shellRel1,
            sddmTabRoot.shellRel2,
            sddmTabRoot.shellRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper.py",
            Quickshell.env("HOME") + "/.local/bin/sync-wallpaper.py",
            "/usr/local/bin/sync-wallpaper.py"
        ];
        styleProc.running = true;
        sddmTabRoot.statusIsError = false;
        sddmTabRoot.statusText = "Applying login style " + style + " to " + t + "…";
    }

    function runApplyWallpaper() {
        if (applySddmProc.running) return;
        applySddmProc.command = [
            "sh", "-c",
            "for p in \"$@\"; do [ -f \"$p\" ] && exec python3 \"$p\" --apply-sddm; done; exit 1",
            "sh",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.shellRel1,
            sddmTabRoot.shellRel2,
            sddmTabRoot.shellRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper.py",
            Quickshell.env("HOME") + "/.local/bin/sync-wallpaper.py",
            "/usr/local/bin/sync-wallpaper.py"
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
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.serpBaseDir ? (sddmTabRoot.serpBaseDir + "/../../scripts/bin/sync-wallpaper.py") : "",
            sddmTabRoot.shellRel1,
            sddmTabRoot.shellRel2,
            sddmTabRoot.shellRel3,
            Quickshell.env("HOME") + "/.config/quickshell/serpantinum/scripts/bin/sync-wallpaper.py",
            Quickshell.env("HOME") + "/.local/bin/sync-wallpaper.py",
            "/usr/local/bin/sync-wallpaper.py"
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
                        sddmTabRoot.statusText = "Could not read SDDM info (sync-wallpaper.py not found?)";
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
        contentHeight: settingsCol.implicitHeight + sddmTabRoot.sc(20)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: sddmTabRoot.sc(10)

            // ══════════════════════════════════════════════
            // 1. LIVE SDDM GREETER & REAL-TIME WALLPAPER PREVIEW
            // ══════════════════════════════════════════════
            Rectangle {
                id: previewCard
                Layout.fillWidth: true
                Layout.preferredHeight: Math.max(sddmTabRoot.sc(228), Math.min(sddmTabRoot.sc(296), width * 0.46))
                radius: sddmTabRoot.sc(16)
                color: ThemeBackend.crust
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.mauve, 0.45)
                clip: true

                // Frame style: theme mat behind the inset picture
                Rectangle {
                    anchors.fill: parent
                    visible: sddmTabRoot.frameLikeStyle
                    color: sddmTabRoot.themeSurfaceCol
                }

                // A. Static Image Wallpaper (also the still-frame fallback for video)
                Image {
                    id: staticWpImg
                    anchors.fill: parent
                    anchors.margins: sddmTabRoot.frameLikeStyle ? sddmTabRoot.sc(14) : 0
                    anchors.bottomMargin: sddmTabRoot.frameLikeStyle ? sddmTabRoot.sc(58) : 0
                    layer.enabled: sddmTabRoot.greeterBlurActive
                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 0.8 }
                    visible: !sddmTabRoot.isGifPreview
                        && !(sddmTabRoot.isVideoPreview && videoHost.videoItem !== null && !videoHost.videoFailed)
                    source: {
                        let p = sddmTabRoot.isVideoPreview ? sddmTabRoot.stillPreviewPath : sddmTabRoot.activePreviewPath;
                        if (!p) return "";
                        let u = String(p).startsWith("file://") ? String(p) : ("file://" + p);
                        return u + "?v=" + sddmTabRoot.wpRev;
                    }
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    scale: sddmTabRoot.demoPlaying && !sddmTabRoot.isVideoPreview
                        ? (1.0 + Math.sin(sddmTabRoot.demoStep * 0.5) * 0.015)
                        : 1.0
                    Behavior on scale { NumberAnimation { duration: 650; easing.type: Easing.InOutSine } }
                }

                // B. Animated GIF Wallpaper
                AnimatedImage {
                    anchors.fill: parent
                    anchors.margins: sddmTabRoot.frameLikeStyle ? sddmTabRoot.sc(14) : 0
                    anchors.bottomMargin: sddmTabRoot.frameLikeStyle ? sddmTabRoot.sc(58) : 0
                    layer.enabled: sddmTabRoot.greeterBlurActive
                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 0.8 }
                    visible: sddmTabRoot.isGifPreview
                    source: sddmTabRoot.isGifPreview ? sddmTabRoot.activePreviewUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    playing: sddmTabRoot.visible && sddmTabRoot.demoPlaying
                    cache: false
                }

                // C. Real-Time Video Wallpaper Player (QtMultimedia)
                Item {
                    id: videoHost
                    anchors.fill: parent
                    anchors.margins: sddmTabRoot.frameLikeStyle ? sddmTabRoot.sc(14) : 0
                    anchors.bottomMargin: sddmTabRoot.frameLikeStyle ? sddmTabRoot.sc(58) : 0
                    layer.enabled: sddmTabRoot.greeterBlurActive
                    layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 0.8 }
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
                                console.warn("[SddmTab] video preview failed to load");
                                sddmTabRoot.statusIsError = true;
                                sddmTabRoot.statusText = "Video preview unavailable (QtMultimedia) — showing still frame";
                            }
                        }
                        onLoaded: {
                            videoHost.videoItem = item;
                            videoHost.playerObj = item.player;
                            videoHost.videoFailed = !!item.failed;
                            item.autoPlay = sddmTabRoot.demoPlaying;
                            item.sourceUrl = sddmTabRoot.activePreviewUrl;
                            if (sddmTabRoot.visible && sddmTabRoot.demoPlaying) item.player.play();
                            if (sddmTabRoot.statusText.indexOf("Video preview unavailable") !== -1) {
                                sddmTabRoot.statusText = "";
                                sddmTabRoot.statusIsError = false;
                            }
                        }
                    }

                    Connections {
                        target: videoHost.videoItem
                        ignoreUnknownSignals: true
                        function onFailedChanged() {
                            if (videoHost.videoItem && videoHost.videoItem.failed) {
                                videoHost.videoFailed = true;
                                sddmTabRoot.refreshInfo(); // fetch desktopStill for the fallback
                                sddmTabRoot.statusIsError = true;
                                sddmTabRoot.statusText = "Video preview unavailable — showing still frame";
                            }
                        }
                    }

                    function rebuildVideo() {
                        let it = videoLoader.item;
                        if (!it) return;
                        let u = sddmTabRoot.activePreviewUrl;
                        it.autoPlay = sddmTabRoot.demoPlaying;
                        if (it.sourceUrl !== u) it.sourceUrl = u;
                        videoHost.videoFailed = !!it.failed;
                        if (sddmTabRoot.visible && sddmTabRoot.demoPlaying) it.player.play();
                    }

                    Connections {
                        target: sddmTabRoot
                        function onActivePreviewUrlChanged() { videoHost.rebuildVideo(); }
                        function onIsVideoPreviewChanged() { videoHost.rebuildVideo(); }
                        function onWpRevChanged() {
                            if (sddmTabRoot.isVideoPreview) videoHost.rebuildVideo();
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

                    Component.onCompleted: rebuildVideo()
                }

                // Classic/lens greeter smoke wash over the blurred picture (login view)
                Rectangle {
                    anchors.fill: parent
                    visible: sddmTabRoot.greeterBlurActive
                    color: Qt.rgba(0, 0, 0, 0.38)
                    z: 1
                }

                // Classic greeter: click the preview to go clock view ⇄ login view
                MouseArea {
                    anchors.fill: parent
                    z: 2
                    enabled: sddmTabRoot.classicStyle
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sddmTabRoot.previewState = (sddmTabRoot.previewState === "clock" ? "login" : "clock")
                }

                // Soft readable vignette over wallpaper
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.36) }
                        GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.22) }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.68) }
                    }
                }

                // ── Top Controls Overlay ──
                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: sddmTabRoot.sc(10)
                    spacing: sddmTabRoot.sc(6)
                    z: 4

                    // Source Segmented Toggle (Desktop Live vs SDDM Current)
                    Rectangle {
                        implicitWidth: srcRow.implicitWidth + sddmTabRoot.sc(6)
                        implicitHeight: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.sc(13)
                        color: Qt.rgba(0, 0, 0, 0.62)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.16)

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
                                    radius: sddmTabRoot.sc(10)
                                    color: act ? ThemeBackend.mauve : "transparent"
                                    Behavior on color { ColorAnimation { duration: 130 } }

                                    Text {
                                        id: sLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(9)
                                        font.bold: act
                                        color: act ? ThemeBackend.crust : "#ffffff"
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: sddmTabRoot.previewSourceMode = modelData.id
                                    }
                                }
                            }
                        }
                    }

                    // Live / Video Badge
                    Rectangle {
                        implicitWidth: liveTagRow.implicitWidth + sddmTabRoot.sc(12)
                        implicitHeight: sddmTabRoot.sc(24)
                        radius: sddmTabRoot.sc(12)
                        color: Qt.rgba(0, 0, 0, 0.58)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)

                        RowLayout {
                            id: liveTagRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(5)
                            Rectangle {
                                width: sddmTabRoot.sc(6); height: sddmTabRoot.sc(6); radius: sddmTabRoot.sc(3)
                                color: sddmTabRoot.isVideoPreview ? ThemeBackend.blue : ThemeBackend.green
                            }
                            Text {
                                text: sddmTabRoot.isVideoPreview ? "VIDEO WP" : "LIVE PREVIEW"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(8)
                                font.bold: true
                                font.letterSpacing: 0.6
                                color: "#ffffff"
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Play / Pause Button
                    Rectangle {
                        width: sddmTabRoot.sc(26); height: sddmTabRoot.sc(26); radius: sddmTabRoot.sc(13)
                        color: playMa.containsMouse ? ThemeBackend.mauve : Qt.rgba(0, 0, 0, 0.62)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.18)
                        Text {
                            anchors.centerIn: parent
                            text: sddmTabRoot.demoPlaying ? "󰏤" : "󰐊"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: sddmTabRoot.sc(12)
                            color: playMa.containsMouse ? ThemeBackend.crust : "#ffffff"
                        }
                        MouseArea {
                            id: playMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sddmTabRoot.demoPlaying = !sddmTabRoot.demoPlaying
                        }
                    }

                    // Launch Real SDDM Test Window
                    Rectangle {
                        implicitWidth: testBtnRow.implicitWidth + sddmTabRoot.sc(14)
                        implicitHeight: sddmTabRoot.sc(26)
                        radius: sddmTabRoot.sc(13)
                        color: testMa.containsMouse ? ThemeBackend.mauve : Qt.rgba(0, 0, 0, 0.62)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.18)

                        RowLayout {
                            id: testBtnRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(4)
                            Text {
                                text: "󰍹"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(11)
                                color: testMa.containsMouse ? ThemeBackend.crust : "#ffffff"
                            }
                            Text {
                                text: "Test Window"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(9)
                                font.bold: true
                                color: testMa.containsMouse ? ThemeBackend.crust : "#ffffff"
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

                // ── Greeter mock, laid out like the real theme:
                // classic = centered (clock view ⇄ login view on click),
                // cover/lens = editorial column bottom-left, frame = bottom band. ──
                ColumnLayout {
                    x: (sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle)
                        ? sddmTabRoot.sc(18)
                        : (parent.width - implicitWidth) / 2
                    y: sddmTabRoot.coverLikeStyle
                        ? (parent.height - implicitHeight - sddmTabRoot.sc(46))
                        : sddmTabRoot.frameLikeStyle
                            ? (parent.height - implicitHeight - sddmTabRoot.sc(52))
                            : (parent.height - implicitHeight) / 2
                    spacing: sddmTabRoot.sc(7)
                    z: 3

                    // Clock block (classic clock view has no backing pill, like the real theme)
                    Rectangle {
                        Layout.alignment: sddmTabRoot.coverLikeStyle ? Qt.AlignLeft : Qt.AlignHCenter
                        visible: !sddmTabRoot.frameLikeStyle
                            && (sddmTabRoot.coverLikeStyle || sddmTabRoot.previewState === "clock")
                        implicitWidth: Math.max(clkTxt.implicitWidth, dateTxt.implicitWidth,
                            hintTxt.visible ? hintTxt.implicitWidth : 0) + sddmTabRoot.sc(28)
                        implicitHeight: clkCol.implicitHeight + sddmTabRoot.sc(10)
                        radius: sddmTabRoot.sc(14)
                        color: (sddmTabRoot.classicStyle && sddmTabRoot.previewState === "clock")
                            ? "transparent" : Qt.rgba(0.05, 0.05, 0.08, 0.42)

                        ColumnLayout {
                            id: clkCol
                            anchors.centerIn: parent
                            spacing: 0

                            Text {
                                id: clkTxt
                                Layout.alignment: Qt.AlignHCenter
                                text: Qt.formatTime(sddmTabRoot.now, sddmTabRoot.clockFormat)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.coverLikeStyle ? sddmTabRoot.sc(38)
                                    : (sddmTabRoot.previewState === "clock" ? sddmTabRoot.sc(42) : sddmTabRoot.sc(32))
                                font.bold: true
                                color: sddmTabRoot.themeOnSurface
                            }

                            Text {
                                id: dateTxt
                                Layout.alignment: Qt.AlignHCenter
                                text: Qt.formatDate(sddmTabRoot.now, "dddd, d MMMM")
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(9.5)
                                color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.88)
                            }

                            Text {
                                id: hintTxt
                                Layout.alignment: Qt.AlignHCenter
                                visible: sddmTabRoot.classicStyle && sddmTabRoot.previewState === "clock"
                                text: "Press any key or click to login"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(8.5)
                                color: Qt.alpha(sddmTabRoot.themeOnSurfaceVariant, 0.95)
                            }
                        }
                    }

                    // SDDM User & Password Box in the theme's own surface colors
                    Rectangle {
                        Layout.alignment: (sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle)
                            ? Qt.AlignLeft : Qt.AlignHCenter
                        visible: sddmTabRoot.coverLikeStyle || sddmTabRoot.frameLikeStyle
                            || sddmTabRoot.previewState === "login"
                        implicitWidth: sddmTabRoot.sc(224)
                        implicitHeight: sddmTabRoot.sc(76)
                        radius: sddmTabRoot.sc(14)
                        color: Qt.alpha(sddmTabRoot.themeSurfaceCol, 0.88)
                        border.width: 1
                        border.color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.25)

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
                                    // Real avatar the greeter would show (AccountsService icon)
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
                                    implicitWidth: sesTxt.implicitWidth + sddmTabRoot.sc(10)
                                    implicitHeight: sddmTabRoot.sc(17)
                                    radius: sddmTabRoot.sc(6)
                                    color: Qt.rgba(1, 1, 1, 0.1)
                                    Text {
                                        id: sesTxt
                                        anchors.centerIn: parent
                                        text: sddmTabRoot.sessionLabel
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(8)
                                        font.bold: true
                                        color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.82)
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: sddmTabRoot.sc(26)
                                radius: sddmTabRoot.sc(8)
                                color: Qt.alpha(sddmTabRoot.themeOnSurface, 0.12)
                                border.width: 1
                                border.color: sddmTabRoot.demoStep >= 9 ? ThemeBackend.green : Qt.alpha(sddmTabRoot.themeOnSurface, 0.18)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: sddmTabRoot.sc(8)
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
                                            ? ThemeBackend.green
                                            : (dotCount === 0
                                                ? Qt.alpha(sddmTabRoot.themeOnSurface, 0.45)
                                                : sddmTabRoot.themeOnSurface)
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        width: sddmTabRoot.sc(18); height: sddmTabRoot.sc(18); radius: sddmTabRoot.sc(5)
                                        color: sddmTabRoot.demoStep >= 9 ? ThemeBackend.green : sddmTabRoot.themeAccent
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

                // ── Bottom Metadata & Sync Status Strip (Layout.minimumWidth: 0 prevents clipping) ──
                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: sddmTabRoot.sc(10)
                    spacing: sddmTabRoot.sc(8)
                    z: 4

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: "󰸉  " + sddmTabRoot.basenameOf(sddmTabRoot.activePreviewPath)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: sddmTabRoot.sc(9.5)
                        color: Qt.rgba(1, 1, 1, 0.9)
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        implicitWidth: thPill.implicitWidth + sddmTabRoot.sc(12)
                        implicitHeight: sddmTabRoot.sc(20)
                        radius: sddmTabRoot.sc(6)
                        color: Qt.rgba(0, 0, 0, 0.62)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.16)
                        Text {
                            id: thPill
                            anchors.centerIn: parent
                            text: "Theme: " + sddmTabRoot.themeDisplayName
                                + (sddmTabRoot.themeStyleHint ? " • " + sddmTabRoot.themeStyleHint : "")
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: sddmTabRoot.sc(8.5)
                            font.bold: true
                            color: "#ffffff"
                        }
                    }

                    Rectangle {
                        implicitWidth: syncPillRow.implicitWidth + sddmTabRoot.sc(12)
                        implicitHeight: sddmTabRoot.sc(20)
                        radius: sddmTabRoot.sc(6)
                        color: sddmTabRoot.sddmMatches
                            ? Qt.rgba(0.10, 0.28, 0.16, 0.85)
                            : Qt.rgba(0.30, 0.22, 0.08, 0.85)
                        border.width: 1
                        border.color: sddmTabRoot.sddmMatches ? ThemeBackend.green : ThemeBackend.yellow

                        RowLayout {
                            id: syncPillRow
                            anchors.centerIn: parent
                            spacing: sddmTabRoot.sc(4)
                            Text {
                                text: sddmTabRoot.sddmMatches ? "󰄬" : "󰀦"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(9.5)
                                color: sddmTabRoot.sddmMatches ? ThemeBackend.green : ThemeBackend.yellow
                            }
                            Text {
                                text: sddmTabRoot.sddmMatches ? "Synced" : "Differs"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: sddmTabRoot.sc(8.5)
                                font.bold: true
                                color: sddmTabRoot.sddmMatches ? ThemeBackend.green : ThemeBackend.yellow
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
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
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
                    icon: "󰸉"
                    title: I18n.t("guide.sddm.desktop.title", "Desktop wallpaper")
                    description: sddmTabRoot.wpBasename()

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: sddmTabRoot.sc(32)
                        horizontalPadding: sddmTabRoot.sc(14)
                        buttonText: I18n.t("guide.sddm.apply_now", "Apply to SDDM now")
                        buttonIcon: "󰌾"
                        iconFontSize: sddmTabRoot.sc(15)
                        textFontSize: sddmTabRoot.sc(11)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: sddmTabRoot.runApplyWallpaper()
                    }
                }
            }

            // ══════════════════════════════════════════════
            // 3. LOGIN THEME SELECTOR & APPLY
            // ══════════════════════════════════════════════
            SettingsBlob {
                z: 5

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
                            radius: ThemeBackend.borderRadius
                            color: refThMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                            border.width: 1
                            border.color: Qt.alpha(ThemeBackend.surface2, 0.6)

                            Text {
                                anchors.centerIn: parent
                                text: "󰑐"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: sddmTabRoot.sc(13)
                                color: ThemeBackend.subtext1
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
                            accentColor: ThemeBackend.mauve
                            baseColor: ThemeBackend.surface0
                            hoverColor: ThemeBackend.surface1
                            dropdownColor: ThemeBackend.surface0
                            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                            textColor: ThemeBackend.text
                            activeTextColor: ThemeBackend.crust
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
                                radius: sddmTabRoot.sc(12)
                                color: selected ? "#ffffff" : Qt.alpha(ThemeBackend.surface0, 0.55)
                                border.width: selected ? sddmTabRoot.sc(2) : 1
                                border.color: selected ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.12)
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
                                        radius: sddmTabRoot.sc(8)
                                        color: ThemeBackend.surface2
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
                                        color: styleCard.selected ? "#17171f" : ThemeBackend.text
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: styleCard.modelData.desc
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(9)
                                        horizontalAlignment: Text.AlignHCenter
                                        color: styleCard.selected ? Qt.rgba(0.09, 0.09, 0.12, 0.62) : ThemeBackend.subtext0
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
                                    radius: sddmTabRoot.sc(8)
                                    color: ThemeBackend.mauve
                                    Text {
                                        anchors.centerIn: parent
                                        text: "✓"
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: sddmTabRoot.sc(10)
                                        font.bold: true
                                        color: ThemeBackend.crust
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
                        accentColor: ThemeBackend.mauve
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
            // 4. STATUS & FEEDBACK BANNER
            // ══════════════════════════════════════════════
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: statusBannerRow.implicitHeight + sddmTabRoot.sc(16)
                radius: sddmTabRoot.sc(12)
                readonly property color stCol: sddmTabRoot.statusText !== ""
                    ? (sddmTabRoot.statusIsError ? ThemeBackend.red : ThemeBackend.mauve)
                    : (sddmTabRoot.sddmMatches ? ThemeBackend.green : ThemeBackend.yellow)
                color: Qt.alpha(stCol, 0.14)
                border.width: 1
                border.color: Qt.alpha(stCol, 0.35)

                RowLayout {
                    id: statusBannerRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: sddmTabRoot.sc(12)
                    spacing: sddmTabRoot.sc(8)

                    Text {
                        text: sddmTabRoot.statusText !== ""
                            ? (sddmTabRoot.statusIsError ? "󰅙" : "󰄬")
                            : (sddmTabRoot.sddmMatches ? "󰄬" : "󰀦")
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: sddmTabRoot.sc(15)
                        color: parent.parent.stCol
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: sddmTabRoot.statusText !== ""
                            ? sddmTabRoot.statusText
                            : (sddmTabRoot.sddmMatches
                                ? I18n.t("guide.sddm.matches", "Login screen matches the desktop wallpaper")
                                : I18n.t("guide.sddm.nomatch", "Login screen differs from the desktop wallpaper"))
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: sddmTabRoot.sc(11)
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}