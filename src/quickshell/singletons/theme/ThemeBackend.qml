pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    property string fontFamily: "Adwaita Mono"
    property string khmerFontFamily: "Kantumruy Pro"
    property string _writtenKhmerFont: ""
    property int borderRadius: 8
    property int clampedBorderRadius: {
        const r = borderRadius;
        return Math.floor(
            r <= 24
                ? r
                : 24 + Math.pow(r - 24, 0.55)
        );
    }

    property real elementOpacity: 1.0
    property bool blurBackground: false
    property string blurStyle: "blur"
    property string liquidGlassStyle: "soft"
    property bool liquidGlassMerge: true
    property bool liquidGlassBarDockMerge: true
    // macOS Native Compositor Blur preset: "sonoma" | "tahoe" | "smoke" | "mist"
    property string macosBlurStyle: "sonoma"
    property bool gameModeOverride: false
    onGameModeOverrideChanged: root.syncElementOpacity()
    readonly property bool safeMode: (Quickshell.env("SERPANTINUM_SAFE_MODE") || "") === "1"
    readonly property bool hyprlandSession: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "") !== ""
    readonly property bool niriSession: (Quickshell.env("NIRI_SOCKET") || "") !== ""
    readonly property real liquidGlassOpacity: 0.1
    readonly property bool glassActive: !safeMode && !gameModeOverride && blurBackground && elementOpacity < 0.999
    // "macos" (and legacy alias "liquid-native") delegates actual backdrop blur
    // straight to the Wayland compositor (Niri BackgroundEffect.blurRegion /
    // Hyprland layerrule), blurring through all apps, widgets, and live videos
    // with ZERO extra WallpaperBlur/LiquidGlass FBO RAM.
    readonly property bool macosBlur: !safeMode && !gameModeOverride && blurBackground && (blurStyle === "macos" || blurStyle === "liquid-native")
    readonly property bool liquidGlass: !safeMode && !gameModeOverride && blurBackground && blurStyle === "liquid"

    readonly property real macosOpacityScale: 0.35 + 0.72 * _userOpacityRatio
    property real _userOpacityRatio: 0.90

    // ── Calibrated macOS Native Blur palette (4 presets × Dark/Light) ──
    function _macosAlpha(baseA) {
        return Math.max(0.10, Math.min(0.90, baseA * macosOpacityScale));
    }
    readonly property color macosSurfaceColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(250/255, 252/255, 255/255, _macosAlpha(0.42));
            if (macosBlurStyle === "smoke") return Qt.rgba(228/255, 232/255, 242/255, _macosAlpha(0.74));
            if (macosBlurStyle === "mist")  return Qt.rgba(246/255, 249/255, 255/255, _macosAlpha(0.56));
            return Qt.rgba(244/255, 246/255, 252/255, _macosAlpha(0.62)); // sonoma
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(20/255, 22/255, 32/255, _macosAlpha(0.32));
        if (macosBlurStyle === "smoke") return Qt.rgba(16/255, 17/255, 23/255, _macosAlpha(0.66));
        if (macosBlurStyle === "mist")  return Qt.rgba(34/255, 38/255, 52/255, _macosAlpha(0.46));
        return Qt.rgba(24/255, 26/255, 34/255, _macosAlpha(0.52)); // sonoma
    }
    readonly property color macosBorderColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(15/255, 20/255, 35/255, 0.12);
            if (macosBlurStyle === "smoke") return Qt.rgba(15/255, 20/255, 35/255, 0.15);
            if (macosBlurStyle === "mist")  return Qt.rgba(15/255, 20/255, 35/255, 0.11);
            return Qt.rgba(15/255, 20/255, 35/255, 0.13);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.24);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.12);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.20);
        return Qt.rgba(1, 1, 1, 0.16);
    }
    readonly property color macosTopSheenColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.36);
            if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.22);
            if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.34);
            return Qt.rgba(1, 1, 1, 0.28);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.16);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.06);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.14);
        return Qt.rgba(1, 1, 1, 0.10);
    }
    readonly property color macosMidSheenColor: {
        if (isLight) {
            if (macosBlurStyle === "mist") return Qt.rgba(1, 1, 1, 0.12);
            return Qt.rgba(1, 1, 1, 0.06);
        }
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.06);
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.03);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.01);
        return Qt.rgba(1, 1, 1, 0.02);
    }
    readonly property color macosBottomSheenColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.14);
            if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.16);
            return Qt.rgba(1, 1, 1, 0.10);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.07);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.02);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.08);
        return Qt.rgba(1, 1, 1, 0.04);
    }
    readonly property color macosTopEdgeColor: {
        if (isLight) {
            if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.58);
            if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.88);
            if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.82);
            return Qt.rgba(1, 1, 1, 0.74);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.30);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.13);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.25);
        return Qt.rgba(1, 1, 1, 0.19);
    }
    readonly property color macosChipColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.46);
            if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.58);
            if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.54);
            return Qt.rgba(1, 1, 1, 0.52);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.10);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.06);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.11);
        return Qt.rgba(1, 1, 1, 0.08);
    }
    readonly property color macosChipBorderColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(15/255, 20/255, 35/255, 0.09);
            if (macosBlurStyle === "smoke") return Qt.rgba(15/255, 20/255, 35/255, 0.11);
            return Qt.rgba(15/255, 20/255, 35/255, 0.08);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.16);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.09);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.15);
        return Qt.rgba(1, 1, 1, 0.12);
    }
    // Grouped full-card surfaces tuned separately per mode so Dark cards stay
    // sleek translucent glass (never milky grey) and Light cards stay crisp
    // frosted white with a subtle dark hairline edge (never flat white-on-white).
    readonly property color macosCardColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.44);
            if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.62);
            if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.52);
            return Qt.rgba(1, 1, 1, 0.56); // sonoma
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.08);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.055);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.09);
        return Qt.rgba(1, 1, 1, 0.07); // sonoma
    }
    readonly property color macosCardBorderColor: {
        if (isLight) {
            if (macosBlurStyle === "tahoe") return Qt.rgba(15/255, 20/255, 35/255, 0.07);
            if (macosBlurStyle === "smoke") return Qt.rgba(15/255, 20/255, 35/255, 0.10);
            if (macosBlurStyle === "mist")  return Qt.rgba(15/255, 20/255, 35/255, 0.07);
            return Qt.rgba(15/255, 20/255, 35/255, 0.08);
        }
        if (macosBlurStyle === "tahoe") return Qt.rgba(1, 1, 1, 0.13);
        if (macosBlurStyle === "smoke") return Qt.rgba(1, 1, 1, 0.09);
        if (macosBlurStyle === "mist")  return Qt.rgba(1, 1, 1, 0.12);
        return Qt.rgba(1, 1, 1, 0.11);
    }
    // Subtle lift for nested/inset rows (groups inside a card).
    readonly property color macosInsetColor: isLight
        ? Qt.rgba(15/255, 20/255, 35/255, 0.045)
        : Qt.rgba(1, 1, 1, 0.045)
    // Count of active per-widget Liquid Glass surfaces (wLiquid) backed by
    // a live video wallpaper. WallpaperEngine keeps its frame-grab timer
    // running while this is > 0 so those widgets follow the live wallpaper
    // even when the global blur theme is off. Maintained by WallpaperBlur.
    property int liveLiquidSurfaces: 0

    property color base: "#1e1e2e"
    property color mantle: "#181825"
    property color crust: "#11111b"
    property color _text: "#cdd6f4"
    property color _subtext0: "#a6adc8"
    property color _subtext1: "#bac2de"
    readonly property color text: liquidGlass ? "#ffffff" : _text
    readonly property color subtext0: liquidGlass ? "#ffffff" : _subtext0
    readonly property color subtext1: liquidGlass ? "#ffffff" : _subtext1
    property color surface0: "#313244"
    property color surface1: "#45475a"
    property color surface2: "#585b70"
    property color overlay0: "#6c7086"
    property color overlay1: "#7f849c"
    property color overlay2: "#9399b2"
    property color blue: "#89b4fa"
    readonly property color primary: blue
    property color sapphire: "#74c7ec"
    property color peach: "#fab387"
    property color green: "#a6e3a1"
    property color red: "#f38ba8"
    property color mauve: "#cba6f7"
    property color pink: "#f5c2e7"
    property color yellow: "#f9e2af"
    property color maroon: "#eba0ac"
    property color teal: "#94e2d5"
    readonly property var accentNames: ["mauve", "blue", "sapphire", "teal", "green", "yellow", "peach", "red", "maroon", "pink"]

    // ── Light / dark mode luminance & contrast helpers ──
    function luma(c) {
        if (!c) return 0;
        let col = Qt.color(c);
        return 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b;
    }

    readonly property bool isLight: luma(base) > 0.5
    readonly property bool isDarkMode: !isLight

    function onColor(bg) {
        let darkInk = isLight ? text : crust;
        let lightInk = isLight ? crust : text;
        return luma(bg) > 0.45 ? darkInk : lightInk;
    }

    function stepSurface(c, factor) {
        let col = Qt.color(c);
        let f = (factor !== undefined) ? Number(factor) : 1.15;
        if (!isLight) return Qt.lighter(col, f);
        let d = 1.0 + Math.max(0.03, (f - 1.0) * 0.42);
        return Qt.darker(col, d);
    }

    function subtleBorder(alpha) {
        let a = (alpha !== undefined) ? Number(alpha) : 0.08;
        return isLight
            ? Qt.rgba(text.r, text.g, text.b, Math.min(1.0, a * 1.6))
            : Qt.rgba(1, 1, 1, a);
    }

    function subtleFill(alpha) {
        let a = (alpha !== undefined) ? Number(alpha) : 0.06;
        return isLight
            ? Qt.rgba(text.r, text.g, text.b, Math.min(1.0, a * 1.25))
            : Qt.rgba(1, 1, 1, a);
    }

    property string configPath: Quickshell.env("QS_COLORS_JSON") ?? "~/.local/state/serpantinum/qs_colors.json"
    property string matugenConfigPath: (typeof Caching !== "undefined" && Caching.stateDir ? Caching.stateDir : ((Quickshell.env("HOME") ?? "") + "/.local/state/serpantinum")) + "/qs_matugen_colors.json"

    property bool _readInProgress: false
    property var matugenColors: null
    property var _colorQueue: []
    property int colorsPerFrame: 3

    property var availableFontPaths: ({})
    property var bundledNames: []
    property string activeFontPath: ""

    FontLoader {
        id: iconFontLoader
        source: (typeof Caching !== "undefined" && Caching.serpantinumDir && Caching.serpantinumDir !== "")
            ? ("file://" + Caching.serpantinumDir + "/assets/fonts/SymbolsNerdFontMono-Regular.ttf")
            : ""
    }

    readonly property string iconFont: (iconFontLoader.status === FontLoader.Ready && iconFontLoader.name !== "")
        ? iconFontLoader.name
        : (root.fontFamily !== "" ? root.fontFamily : "sans-serif")
    readonly property bool iconFontReady: iconFontLoader.status === FontLoader.Ready

    // ── Neo-Brutalism reactive state (single source for every component) ──
    // Components may either keep their own brutalCfgRev/Connections block or
    // bind ThemeBackend.brutalUi directly; both stay in sync because this
    // singleton re-reads Config.options / getSetting on every settings change.
    property int brutalCfgRev: 0

    function _readBrutalFlag(rev) {
        var _ = rev;
        if (typeof Config === "undefined" || !Config) return false;
        var opts = Config.options;
        var raw;
        if (opts) {
            var gVal = (opts.general && opts.general.brutalUi !== undefined) ? opts.general.brutalUi : undefined;
            var tVal = (opts.theme && opts.theme.brutalUi !== undefined) ? opts.theme.brutalUi : undefined;
            raw = (gVal !== undefined) ? gVal : tVal;
        }
        if (raw === undefined && typeof Config.getSetting === "function") {
            var gen = Config.getSetting("general", {}) || {};
            var thm = Config.getSetting("theme", {}) || {};
            raw = (gen.brutalUi !== undefined) ? gen.brutalUi : thm.brutalUi;
        }
        if (typeof raw === "function") {
            try { raw = raw(); } catch (e) { raw = false; }
        }
        return Boolean(raw);
    }

    readonly property bool brutalUi: root._readBrutalFlag(root.brutalCfgRev)
    readonly property color brutalInk: "#141417"
    readonly property color brutalInkSub: "#3d352e"
    // Brutal surfaces follow the active preset: cream tinted strongly toward
    // its base color, then blended toward a pastel of the base hue so the
    // preset's color actually comes out (like its tile) while staying light
    // enough for ink text.
    readonly property color brutalCream: {
        const creamLum = 0.9755;
        const baseLum = 0.2126 * base.r + 0.7152 * base.g + 0.0722 * base.b;
        let a = (creamLum - 0.33) / Math.max(0.05, creamLum - baseLum);
        a = Math.max(0.5, Math.min(0.85, a));
        const rgbMix = Qt.tint("#fff8f0", Qt.alpha(base, a));
        const hue = base.hslHue;
        const sat = base.hslSaturation;
        const lig = base.hslLightness;
        if (typeof hue !== "number" || isNaN(hue) || typeof sat !== "number" || isNaN(sat) || typeof lig !== "number" || isNaN(lig))
            return rgbMix;
        const pHue = sat < 0.03 ? 0.1 : hue;
        const pSat = Math.max(0.10, Math.min(0.78, sat * 0.95 + 0.18));
        const pLig = 0.45 + Math.max(0, Math.min(1, (lig - 0.12) / 0.83)) * 0.47;
        const pastel = Qt.hsla(pHue, pSat, pLig, 1);
        return Qt.tint(rgbMix, Qt.alpha(pastel, 0.82));
    }
    readonly property color brutalCreamAlt: Qt.darker(brutalCream, 1.05)
    // Text on brutalCream/brutalCreamAlt fills (incl. the brutal sidebar
    // panel itself): cream follows the preset hue and goes dark in dark
    // presets, so flip ink -> white when cream luminance drops below the
    // same 0.45 raw-weighted threshold used elsewhere for accent text.
    readonly property color brutalOnCream: (0.2126 * brutalCream.r + 0.7152 * brutalCream.g + 0.0722 * brutalCream.b) > 0.45 ? brutalInk : "#ffffff"
    readonly property color brutalOnCreamSub: (0.2126 * brutalCream.r + 0.7152 * brutalCream.g + 0.0722 * brutalCream.b) > 0.45 ? brutalInkSub : Qt.rgba(1, 1, 1, 0.72)
    readonly property color brutalOnCreamAlt: (0.2126 * brutalCreamAlt.r + 0.7152 * brutalCreamAlt.g + 0.0722 * brutalCreamAlt.b) > 0.45 ? brutalInk : "#ffffff"
    readonly property color brutalOnCreamAltSub: (0.2126 * brutalCreamAlt.r + 0.7152 * brutalCreamAlt.g + 0.0722 * brutalCreamAlt.b) > 0.45 ? brutalInkSub : Qt.rgba(1, 1, 1, 0.72)
    readonly property color brutalYellow: "#fee440"
    readonly property color brutalPurple: "#a370f7"
    readonly property color brutalTeal: "#4ecdc4"
    readonly property color brutalCoral: "#ff6b6b"
    readonly property int brutalBorderWidth: 2

    // ── Global icon theme (shell-wide override; "" = system theme) ─────
    // Written by the Dock tab icon picker (theme.iconTheme). ThemedIcon
    // components resolve icon names against this pack first, then fall
    // back to the system icon provider, so one click re-skins every app
    // icon in the shell (dock, launcher, notifications, ...).
    function _readIconTheme(rev) {
        var _ = rev;
        if (typeof Config === "undefined" || !Config) return "";
        var opts = Config.options;
        var thm = (opts && opts.theme) ? opts.theme : null;
        var raw = (thm && thm.iconTheme !== undefined) ? thm.iconTheme : undefined;
        if (raw === undefined && typeof Config.getSetting === "function") {
            var t = Config.getSetting("theme", {}) || {};
            raw = t.iconTheme;
        }
        if (typeof raw === "function") {
            try { raw = raw(); } catch (e) { raw = undefined; }
        }
        return raw ? String(raw) : "";
    }

    readonly property string iconTheme: root._readIconTheme(root.brutalCfgRev)

    function _iconThemeRootsFor(themeName) {
        if (!themeName) return [];
        var home = "";
        if (typeof Quickshell !== "undefined" && typeof Quickshell.env === "function") {
            home = Quickshell.env("HOME") || "";
        }
        var roots = [];
        if (home) roots.push("file://" + home + "/.local/share/icons/" + themeName);
        roots.push("file:///usr/share/icons/" + themeName);
        return roots;
    }

    readonly property var iconThemeRoots: root._iconThemeRootsFor(root.iconTheme)

    // Ordered candidate URLs for an icon name (no extension) inside the
    // active override pack. Empty when no override is set.
    function themedIconCandidates(name) {
        return root.themedIconCandidatesFor(root.iconTheme, name);
    }

    function themedIconCandidatesFor(themeName, name, trimmed) {
        var t = themeName ? String(themeName) : "";
        if (!t || !name) return [];
        var n = String(name).replace(/ /g, "%20");
        // Trimmed lists keep picker-preview fallback probing (several
        // alternative names per tile) from flooding the image loader:
        // only the layouts real packs actually ship files in.
        var subs = trimmed ? [
            "scalable/apps/" + n + ".svg",
            "apps/scalable/" + n + ".svg",
            "apps/" + n + ".svg",
            "48x48/apps/" + n + ".svg", "48x48/apps/" + n + ".png",
            "apps/48/" + n + ".svg",
            "32x32/apps/" + n + ".svg", "32x32/apps/" + n + ".png"
        ] : [
            "scalable/apps/" + n + ".svg",
            "apps/scalable/" + n + ".svg", "apps/scalable/" + n + ".png",
            "apps/" + n + ".svg", "apps/" + n + ".png",
            "48x48/apps/" + n + ".svg", "48x48/apps/" + n + ".png",
            "apps/48/" + n + ".svg", "apps/32/" + n + ".svg",
            "32x32/apps/" + n + ".svg", "32x32/apps/" + n + ".png",
            "256x256/apps/" + n + ".svg", "256x256/apps/" + n + ".png",
            "128x128/apps/" + n + ".svg", "128x128/apps/" + n + ".png"
        ];
        var out = [];
        var roots = root._iconThemeRootsFor(t);
        for (var r = 0; r < roots.length; r++) {
            for (var i = 0; i < subs.length; i++) out.push(roots[r] + "/" + subs[i]);
        }
        return out;
    }

    onFontFamilyChanged: {
        root.updateActiveFontLoader();
    }

    onKhmerFontFamilyChanged: {
        root.applyKhmerFontConfig();
    }

    function _escapeXml(str) {
        return String(str)
            .replace(/&/g, "&amp;")
            .replace(/</g, "&lt;")
            .replace(/>/g, "&gt;")
            .replace(/"/g, "&quot;")
            .replace(/'/g, "&apos;");
    }

    function applyKhmerFontConfig() {
        let kmFont = (root.khmerFontFamily || "").trim();
        if (kmFont === "" || kmFont === root._writtenKhmerFont) return;
        root._writtenKhmerFont = kmFont;

        let home = (typeof Caching !== "undefined" && Caching.home) ? Caching.home : (Quickshell.env("HOME") ?? "");
        if (!home) return;

        let confDir = (Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")) + "/fontconfig/conf.d";
        let confPath = confDir + "/99-serpantinum-font.conf";
        let sysFonts = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? (Caching.serpantinumDir + "/assets/fonts") : "";
        let usrFonts = (typeof Caching !== "undefined" && Caching.stateDir) ? (Caching.stateDir + "/fonts") : (home + "/.local/state/serpantinum/fonts");

        let xml = "<?xml version=\"1.0\"?>\n"
            + "<!DOCTYPE fontconfig SYSTEM \"urn:fontconfig:fonts.dtd\">\n"
            + "<fontconfig>\n"
            + "  <!-- Managed by Serpantinum: Khmer font override for quickshell -->\n";
        if (sysFonts !== "") {
            xml += "  <dir>" + root._escapeXml(sysFonts) + "</dir>\n";
        }
        xml += "  <dir>" + root._escapeXml(usrFonts) + "</dir>\n"
            + "  <match target=\"pattern\">\n"
            + "    <test target=\"pattern\" name=\"prgname\"><string>quickshell</string></test>\n"
            + "    <test name=\"lang\" compare=\"contains\"><string>km</string></test>\n"
            + "    <edit name=\"family\" mode=\"prepend_first\" binding=\"strong\">\n"
            + "      <string>" + root._escapeXml(kmFont) + "</string>\n"
            + "    </edit>\n"
            + "  </match>\n"
            + "  <match target=\"pattern\">\n"
            + "    <test target=\"pattern\" name=\"prgname\"><string>.quickshell-wrapped</string></test>\n"
            + "    <test name=\"lang\" compare=\"contains\"><string>km</string></test>\n"
            + "    <edit name=\"family\" mode=\"prepend_first\" binding=\"strong\">\n"
            + "      <string>" + root._escapeXml(kmFont) + "</string>\n"
            + "    </edit>\n"
            + "  </match>\n"
            + "</fontconfig>\n";

        khmerFontConfigWriter.path = confPath;
        khmerFontConfigWriter.setText(xml);
    }

    FileView {
        id: khmerFontConfigWriter
        printErrors: false
        preload: false
    }

    function isMatugenTheme() {
        if (typeof Matugen !== "undefined" && typeof Matugen.isMatugenTheme === "function") {
            return Matugen.isMatugenTheme();
        }
        let themeConfig = Config.getSetting("theme", { "matugen": true, "activePreset": "Matugen" });
        if (themeConfig.matugen !== undefined) {
            return themeConfig.matugen === true;
        }
        return themeConfig.theme === "matugen"
            || themeConfig.name === "matugen"
            || themeConfig.currentTheme === "matugen"
            || themeConfig.current === "matugen"
            || themeConfig.activePreset === "Matugen"
            || themeConfig.activePreset === undefined;
    }

    function updateActiveFontLoader() {
        if (!root.fontFamily || root.fontFamily === "") return;
        let key = root.fontFamily.toLowerCase();
        let path = root.availableFontPaths ? root.availableFontPaths[key] : "";

        if (path && root.activeFontPath !== path) {
            root.activeFontPath = path;
        }
    }

    FontLoader {
        id: staticFontLoader
        source: (root.activeFontPath && root.activeFontPath !== "") ? ("file://" + root.activeFontPath) : ""
        onStatusChanged: {
            if (status === FontLoader.Ready) {
                Qt.callLater(() => { let cur = root.fontFamily; if (cur !== "") { root.fontFamily = ""; root.fontFamily = cur; } });
            }
        }
    }

    Process {
        id: fontFetcher
        property bool forceRescan: false

        command: {
            let sys = Caching.serpantinumDir ? (Caching.serpantinumDir + "/assets/fonts") : "";
            let usr = Caching.stateDir ? (Caching.stateDir + "/fonts") : (Caching.home + "/.local/state/serpantinum/fonts");
            let cacheFile = Caching.stateDir ? (Caching.stateDir + "/fonts_cache.txt") : (Caching.home + "/.local/state/serpantinum/fonts_cache.txt");
            let force = forceRescan ? "true" : "false";

            let cmd = "CACHE=\"" + cacheFile + "\"; ";
            cmd += "if [ \"" + force + "\" = \"true\" ] || [ ! -f \"$CACHE\" ]; then ";
            cmd += "mkdir -p \"$(dirname \"$CACHE\")\"; ";
            cmd += "find ";
            if (sys !== "") cmd += "\"" + sys + "\" ";
            cmd += "\"" + usr + "\" -type f \\( -iname \"*.ttf\" -o -iname \"*.otf\" -o -iname \"*.ttc\" \\) -print0 2>/dev/null | sort -z | ";
            cmd += "xargs -0 -r fc-scan -f '%{family[0]}\\t%{style[0]}\\t%{file}\\n' 2>/dev/null | ";
            cmd += "awk -F'\\t' '{ fam=$1; stl=$2; f=$3; if (fam==\"\") { n=split(f,a,\"/\"); fam=a[n]; sub(/\\.[^.]*$/,\"\",fam) } if (stl!=\"\" && stl!=\"Regular\") print fam \" \" stl \"|\" f; else print fam \"|\" f }' ";
            cmd += "> \"$CACHE.tmp\" || true; mv \"$CACHE.tmp\" \"$CACHE\"; ";
            cmd += "fi; ";
            cmd += "cat \"$CACHE\" || true";

            return ["bash", "-c", cmd];
        }
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                fontFetcher.forceRescan = false;

                let lines = this.text.trim().split('\n');
                let newPaths = {};
                let names = [];
                let seen = new Set();

                for (let i = 0; i < lines.length; i++) {
                    let line = lines[i].trim();
                    if (line === "") continue;

                    let idx = line.indexOf('|');
                    if (idx !== -1) {
                        let fName = line.substring(0, idx).trim();
                        if (fName.toLowerCase().indexOf("symbols nerd font") !== -1) continue;

                        let fPath = line.substring(idx + 1).trim();
                        let key = fName.toLowerCase();

                        newPaths[key] = fPath;

                        if (!seen.has(key)) {
                            seen.add(key);
                            names.push(fName);
                        }
                    }
                }

                root.availableFontPaths = newPaths;
                root.bundledNames = names;
                root.updateActiveFontLoader();
                if (staticFontLoader.status === FontLoader.Ready) {
                    Qt.callLater(() => { let cur = root.fontFamily; if (cur !== "") { root.fontFamily = ""; root.fontFamily = cur; } });
                }
            }
        }
    }

    function scanFonts() {
        fontFetcher.running = false;
        fontFetcher.forceRescan = true;
        fontFetcher.running = true;
    }

    function reloadColors() {
        if (root._readInProgress) return;
        root._readInProgress = true;
        root.updateColors();
    }

    IpcHandler {
        target: "theme"

        function reloadColors() {
            root.reloadColors();
        }
    }

    // Game Mode = Hyprland animations disabled. Read the real compositor state
    // (not just the UI toggles) so the shell's own blur stays off after a shell
    // reload/restart, or when game mode is enabled from a script.
    Process {
        id: gameModeProbe
        running: false
        command: ["hyprctl", "getoption", "animations:enabled", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const obj = JSON.parse(this.text);
                    const on = (obj.int === 0 || obj.bool === false);
                    if (root.gameModeOverride !== on) root.gameModeOverride = on;
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 8000
        running: root.hyprlandSession
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!gameModeProbe.running) gameModeProbe.running = true;
        }
    }

    IpcHandler {
        target: "fonts"
        function rescan() {
            root.scanFonts();
        }
    }

    Connections {
        target: Config
        function onSettingsLoaded() {
            root.updateColors();
        }
        function onRawSettingsChanged() {
            root.syncElementOpacity();
            root.syncFontSettings();
        }
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.brutalCfgRev++; }
        function onSettingsLoaded() { root.brutalCfgRev++; }
        function onRawSettingsChanged() { root.brutalCfgRev++; }
    }

    Connections {
        target: typeof Matugen !== "undefined" ? Matugen : null
        function onGenerationFinished(success) {
            root._readInProgress = false;
            if (success) {
                themeWatcher.reload();
                matugenColorsWatcher.reload();
            }
        }
    }

    function applyMatugenColors(): bool {
        if (root.matugenColors) {
            root.applyColorObject(root.matugenColors);
            return true;
        }
        return false;
    }

    function faded(c) {
        return Qt.alpha(c, root.elementOpacity);
    }

    function syncElementOpacity() {
        if (root.gameModeOverride) {
            root.blurBackground = false;
            root.elementOpacity = 1.0;
            return;
        }
        const themeConfig = Config.getSetting("theme", {});
        const pct = themeConfig.elementOpacity !== undefined ? Number(themeConfig.elementOpacity) : 100;
        root.blurBackground = themeConfig.blurBackground !== undefined ? Boolean(themeConfig.blurBackground) : false;
        const rawStyle = String(themeConfig.blurStyle || "blur");
        root.blurStyle = (rawStyle === "liquid" || rawStyle === "macos" || rawStyle === "liquid-native") ? rawStyle : "blur";
        root.liquidGlassStyle = (themeConfig.liquidGlassStyle === "crystal" || themeConfig.liquidGlassStyle === "prism") ? themeConfig.liquidGlassStyle : "soft";
        root.liquidGlassMerge = themeConfig.liquidGlassMerge !== undefined ? Boolean(themeConfig.liquidGlassMerge) : true;
        root.liquidGlassBarDockMerge = themeConfig.liquidGlassBarDockMerge !== undefined ? Boolean(themeConfig.liquidGlassBarDockMerge) : true;
        const rawMacos = String(themeConfig.macosBlurStyle || "sonoma");
        root.macosBlurStyle = (rawMacos === "tahoe" || rawMacos === "smoke" || rawMacos === "mist") ? rawMacos : "sonoma";

        const userAlpha = isNaN(pct) ? 1.0 : Math.max(0, Math.min(1.0, pct / 100.0));
        root._userOpacityRatio = userAlpha;
        root.elementOpacity = root.liquidGlass ? root.liquidGlassOpacity : (root.macosBlur ? Math.max(0.10, userAlpha * 0.14) : userAlpha);
    }

    function syncFontSettings() {
        let themeConfig = Config.getSetting("theme", {});
        if (themeConfig.fontFamily !== undefined && root.fontFamily !== themeConfig.fontFamily) {
            root.fontFamily = themeConfig.fontFamily;
        }
        if (themeConfig.khmerFontFamily !== undefined && root.khmerFontFamily !== themeConfig.khmerFontFamily) {
            root.khmerFontFamily = themeConfig.khmerFontFamily;
        }
    }

    function updateColors() {
        let themeConfig = Config.getSetting("theme", {});

        root.syncFontSettings();
        if (themeConfig.borderRadius !== undefined) {
            root.borderRadius = themeConfig.borderRadius;
        }
        root.syncElementOpacity();

        let customColors = themeConfig.colors || themeConfig.palette || (themeConfig.base !== undefined ? themeConfig : null);

        if (root.isMatugenTheme()) {
            root.applyMatugenColors();
            let wp = themeConfig.wallpaper || Config.getSetting("wallpaper", "");
            if (typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                Matugen.generate(wp, themeConfig.mode, themeConfig.schemeType);
            }
            root._readInProgress = false;
        } else {
            root._readInProgress = false;
            if (customColors) {
                root.applyColorObject(customColors);
                if (typeof Matugen !== "undefined" && typeof Matugen.generateFromStatic === "function") {
                    Matugen.generateFromStatic(customColors, themeConfig.mode);
                }
            } else {
                themeWatcher.reload();
            }
        }
    }

    function applyColorObject(c) {
        if (!c) return;

        let resolveHex = function(val) {
            if (!val) return "";
            if (typeof val === "string") return val;
            if (typeof val === "object") {
                if (val.hex) return val.hex;
                if (val.color) return val.color;
                if (val.default && val.default.hex) return val.default.hex;
            }
            return val.toString();
        };

        let names = ["base", "mantle", "crust", "surface0", "surface1", "surface2",
                     "overlay0", "overlay1", "overlay2", "text", "subtext0", "subtext1",
                     "blue", "sapphire", "peach", "green", "red", "mauve", "pink",
                     "yellow", "maroon", "teal"];

        let queue = [];
        for (let i = 0; i < names.length; i++) {
            let hexColor = resolveHex(c[names[i]]);
            if (!hexColor) continue;
            let nextColor = Qt.color(hexColor);
            let slot = (names[i] === "text" || names[i] === "subtext0" || names[i] === "subtext1") ? "_" + names[i] : names[i];
            if (root[slot].toString() !== nextColor.toString()) {
                queue.push({ name: slot, value: nextColor });
            }
        }

        let nextBaseHex = resolveHex(c.base);
        let polarityChanged = nextBaseHex !== "" && (root.luma(Qt.color(nextBaseHex)) > 0.5) !== root.isLight;

        root._colorQueue = queue;
        if (queue.length > 0) {
            if (polarityChanged) {
                // Dark <-> Light transitions must flip base, surfaces, and text
                // atomically in one frame so isLight never clashes with stale ink.
                colorStepTimer.stop();
                for (let j = 0; j < queue.length; j++) {
                    root[queue[j].name] = queue[j].value;
                }
                root._colorQueue = [];
            } else {
                root._flushColorQueue();
                if (root._colorQueue.length > 0) colorStepTimer.restart();
            }
        }
    }

    function _flushColorQueue() {
        let n = Math.min(root.colorsPerFrame, root._colorQueue.length);
        for (let i = 0; i < n; i++) {
            let item = root._colorQueue[i];
            root[item.name] = item.value;
        }
        root._colorQueue = root._colorQueue.slice(n);
    }

    FrameAnimation {
        id: colorStepTimer
        onTriggered: {
            root._flushColorQueue();
            if (root._colorQueue.length === 0) stop();
        }
    }

    FileView {
        id: matugenColorsWatcher
        path: root.matugenConfigPath
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let txt = text().trim();
            if (txt !== "") {
                try {
                    let c = JSON.parse(txt);
                    let target = c && c.colors ? c.colors : c;
                    if (target) {
                        root.matugenColors = target;
                        if (root.isMatugenTheme()) {
                            root.applyColorObject(target);
                        }
                    }
                } catch(e) {}
            }
        }
    }

    FileView {
        id: themeWatcher
        path: root.configPath.startsWith("~") ? (Quickshell.env("HOME") ?? "") + root.configPath.slice(1) : root.configPath
        watchChanges: false

        onLoaded: {
            root._readInProgress = false;
            let txt = text().trim();
            if (txt !== "") {
                try {
                    let c = JSON.parse(txt);
                    let target = c && c.colors ? c.colors : c;
                    if (target) {
                        if (root.isMatugenTheme()) {
                            root.matugenColors = target;
                        }
                        root.applyColorObject(target);
                    }
                } catch(e) {}
            }
        }
    }

    Component.onCompleted: {
        root._readInProgress = true;
        root.updateColors();
        root.updateActiveFontLoader();
        root.applyKhmerFontConfig();
    }
}
