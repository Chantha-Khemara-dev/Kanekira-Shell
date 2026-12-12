pragma Singleton
import QtQuick
import Quickshell
import "../../"

Singleton {
    id: root

    property int cfgRev: 0

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.cfgRev++; }
        function onSettingsLoaded() { root.cfgRev++; }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var areaFlags: {
        let _ = root.cfgRev;
        let gen = Config.getSetting("general", {}) || {};
        return {
            "calendar": gen.christmasCalendar !== undefined ? Boolean(gen.christmasCalendar) : true,
            "volume": gen.christmasVolume !== undefined ? Boolean(gen.christmasVolume) : true,
            "brightness": gen.christmasBrightness !== undefined ? Boolean(gen.christmasBrightness) : true,
            "network": gen.christmasNetwork !== undefined ? Boolean(gen.christmasNetwork) : true,
            "music": gen.christmasMusic !== undefined ? Boolean(gen.christmasMusic) : true,
            "airpods": gen.christmasAirpods !== undefined ? Boolean(gen.christmasAirpods) : true,
            "osd": gen.christmasOsd !== undefined ? Boolean(gen.christmasOsd) : true,
            "dock": gen.christmasDock !== undefined ? Boolean(gen.christmasDock) : true,
            "clipboard": gen.christmasClipboard !== undefined ? Boolean(gen.christmasClipboard) : true,
            "launcher": gen.christmasLauncher !== undefined ? Boolean(gen.christmasLauncher) : true,
            "widgets": gen.christmasWidgets !== undefined ? Boolean(gen.christmasWidgets) : true,
            "sidebar": gen.christmasSidebar !== undefined ? Boolean(gen.christmasSidebar) : true,
            "syspanel": gen.christmasSyspanel !== undefined ? Boolean(gen.christmasSyspanel) : true,
            "quickactions": gen.christmasQuickactions !== undefined ? Boolean(gen.christmasQuickactions) : true,
            "lock": gen.christmasLock !== undefined ? Boolean(gen.christmasLock) : true,
            "notifications": gen.christmasNotifications !== undefined ? Boolean(gen.christmasNotifications) : true,
            "wallpaper": gen.christmasWallpaper !== undefined ? Boolean(gen.christmasWallpaper) : true
        };
    }

    function onFor(area) {
        return root.decorations && root.areaFlags[area] !== false;
    }

    readonly property bool decorations: !!(Config.rawSettings && Config.rawSettings.theme && Config.rawSettings.theme.christmasDecorations === true)

    function festive(c, targetHue, sat, val) {
        let h = c.hsvHue;
        if (h < 0) h = targetHue;
        let d = targetHue - h;
        if (d > 0.5) d -= 1;
        else if (d < -0.5) d += 1;
        return Qt.hsva((h + d * 0.85 + 1) % 1, sat, val, 1.0);
    }

    function sparkleTwinkle(ms, period) {
        let p = Math.max(1, period);
        let c = ms % (p * 3);
        let ease = x => 0.5 - 0.5 * Math.cos(Math.PI * x);
        if (c < p) return 0.25 + 0.75 * ease(c / p);
        if (c < p * 2) return 1.0 - 0.75 * ease((c - p) / p);
        return 0.25;
    }

    function ease(kind, x) {
        if (kind === 1) return 0.5 - 0.5 * Math.cos(Math.PI * x);
        if (kind === 2) {
            let t = x - 1;
            return t * t * (2.70158 * t + 1.70158) + 1;
        }
        if (kind === 3) return x * x * x;
        return x;
    }

    function sequence(ms, start, segs) {
        let total = 0;
        let last = start;
        for (let i = 0; i < segs.length; i++) {
            total += segs[i][1];
            if (segs[i][0] !== null) last = segs[i][0];
        }
        if (total <= 0) return last;
        let t = ms;
        let from = start;
        if (t >= total) {
            t = t % total;
            from = last;
        }
        for (let i = 0; i < segs.length; i++) {
            let sg = segs[i];
            if (t < sg[1]) return sg[0] === null ? from : from + (sg[0] - from) * ease(sg[2] || 0, t / sg[1]);
            t -= sg[1];
            if (sg[0] !== null) from = sg[0];
        }
        return from;
    }

    function rng(seed) {
        let st = seed % 2147483647;
        if (st <= 0) st += 2147483646;
        return function() {
            st = st * 16807 % 2147483647;
            return (st - 1) / 2147483646;
        };
    }

    readonly property color red: festive(ThemeBackend.red, 0.99, 0.82, 0.86)
    readonly property color green: festive(ThemeBackend.green, 0.36, 0.78, 0.6)
    readonly property color gold: festive(ThemeBackend.yellow, 0.125, 0.72, 0.98)
    readonly property color blue: festive(ThemeBackend.blue, 0.58, 0.6, 0.98)
    readonly property color snow: "#fbfdff"
    readonly property color snowShade: "#c9d8ee"
    readonly property color cream: "#fff7ef"
}
