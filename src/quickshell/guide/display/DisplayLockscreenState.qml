import QtQuick
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../lock/redactor"
import "../../lock/LockIntro.js" as LockIntro

GuideTab {
    id: displayLockscreenRoot
    subTabIndex: 2

    property var defaultLockscreenSettings: ({
        "fingerprintEnabled": true,
        "attemptLimitEnabled": false,
        "passwordMaxAttempts": 5,
        "fingerprintMaxAttempts": 5,
        "backgroundMode": "follow",
        "customBackground": "",
        "promptBackdropMode": "desktop",
        "wallpaperBlur": 50,
        "introMode": "custom",
        "introPool": ["wave"]
    })

    property var lockscreenSettings: {
        if (typeof Config !== "undefined" && typeof Config.getSetting === "function") {
            return Config.getSetting("lockscreen", displayLockscreenRoot.defaultLockscreenSettings);
        }
        return displayLockscreenRoot.defaultLockscreenSettings;
    }

    property bool fingerprintSupported: false
    property string currentBackgroundMode: lockscreenSettings.backgroundMode === "custom" ? "custom" : "follow"
    property string currentCustomBackground: lockscreenSettings.customBackground ? String(lockscreenSettings.customBackground) : ""
    readonly property var intro: LockIntro.settings(lockscreenSettings)
    readonly property var introIds: LockIntro.ids
    readonly property var introModes: LockIntro.modes
    property string currentPromptBackdropMode: lockscreenSettings.promptBackdropMode === "wallpaper" ? "wallpaper" : "desktop"
    readonly property string currentWallpaperPath: {
        Wallpaper.screenWallpaperPaths;
        return Wallpaper.getWallpaperPath("");
    }
    readonly property bool customBackgroundActive: displayLockscreenRoot.currentBackgroundMode === "custom" && displayLockscreenRoot.currentCustomBackground !== ""
    readonly property string effectiveBackgroundPath: displayLockscreenRoot.customBackgroundActive ? displayLockscreenRoot.currentCustomBackground : displayLockscreenRoot.currentWallpaperPath
    readonly property bool effectiveBackgroundIsVideo: displayLockscreenRoot.isVideoPath(displayLockscreenRoot.effectiveBackgroundPath)
    readonly property string previewBackgroundSource: {
        if (effectiveBackgroundPath === "") return "";
        if (effectiveBackgroundIsVideo) return customBackgroundActive ? "" : "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
        return "file://" + effectiveBackgroundPath;
    }
    readonly property int currentWallpaperBlur: {
        let v = Number(lockscreenSettings.wallpaperBlur);
        return isNaN(v) ? 50 : Math.max(0, Math.min(100, Math.round(v)));
    }
    property bool currentFingerprintEnabled: lockscreenSettings.fingerprintEnabled !== false
    property bool currentAttemptLimitEnabled: lockscreenSettings.attemptLimitEnabled === true
    property int currentPasswordMaxAttempts: lockscreenSettings.passwordMaxAttempts !== undefined ? lockscreenSettings.passwordMaxAttempts : 5
    property int currentFingerprintMaxAttempts: lockscreenSettings.fingerprintMaxAttempts !== undefined ? lockscreenSettings.fingerprintMaxAttempts : 5

    Process {
        id: fingerprintProbe
        command: ["serpantinum-core", "system", "fingerprint"]
        onExited: (exitCode) => displayLockscreenRoot.fingerprintSupported = exitCode === 0
    }

    Component.onCompleted: fingerprintProbe.running = true

    function isVideoPath(path) {
        let lp = String(path || "").toLowerCase();
        return lp.endsWith(".mp4") || lp.endsWith(".mkv") || lp.endsWith(".mov") || lp.endsWith(".webm");
    }

    function setBackgroundMode(mode) {
        displayLockscreenRoot.currentBackgroundMode = mode;
        displayLockscreenRoot.updateLockscreenSetting("backgroundMode", mode);
    }

    function setPromptBackdropMode(mode) {
        displayLockscreenRoot.currentPromptBackdropMode = mode;
        displayLockscreenRoot.updateLockscreenSetting("promptBackdropMode", mode);
    }

    function introName(id) {
        return I18n.t("guide.display.lockscreen.intro." + id + ".name");
    }

    function introDuration(id) {
        return LockIntro.duration(id);
    }

    function isIntroInRotation(id) {
        return intro.mode !== "custom" || intro.pool.indexOf(id) !== -1;
    }

    function setIntroMode(mode) {
        if (intro.mode !== mode) displayLockscreenRoot.updateLockscreenSetting("introMode", mode);
    }

    function pickIntro(id) {
        if (intro.mode !== "custom") return;
        let pool = intro.pool.slice();
        let idx = pool.indexOf(id);
        if (idx === -1) {
            pool.push(id);
        } else if (pool.length > 1) {
            pool.splice(idx, 1);
        } else {
            return;
        }
        displayLockscreenRoot.updateLockscreenSetting("introPool", LockIntro.ids.filter(x => pool.indexOf(x) !== -1));
    }

    function setCustomBackground(path) {
        displayLockscreenRoot.currentCustomBackground = path;
        displayLockscreenRoot.updateLockscreenSetting("customBackground", path);
    }

    function openRedactor() {
        LockLayoutStore.openRedactor("");
        if (rootObj && typeof rootObj.closePopup === "function") {
            rootObj.closePopup();
        } else {
            let dir = (typeof Caching !== "undefined" && Caching.serpantinumDir) ? Caching.serpantinumDir : "";
            Quickshell.execDetached(["bash", dir ? (dir + "/scripts/qs_manager.sh") : "qs_manager.sh", "close"]);
        }
    }

    function updateLockscreenSetting(key, value) {
        let current = JSON.parse(JSON.stringify((typeof Config !== "undefined" && typeof Config.getSetting === "function") ? (Config.getSetting("lockscreen", defaultLockscreenSettings) || defaultLockscreenSettings) : defaultLockscreenSettings));
        current[key] = value;
        if (typeof Config !== "undefined" && typeof Config.setSetting === "function") {
            Config.setSetting("lockscreen", current);
        }
        displayLockscreenRoot.lockscreenSettings = current;
    }

    function updateLockscreenSettingDebounced(key, value) {
        updateLockscreenSetting(key, value);
    }

    function flushLockscreenSettings() {
    }
}
