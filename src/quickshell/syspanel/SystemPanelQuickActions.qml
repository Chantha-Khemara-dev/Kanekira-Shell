import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import "../"
import "../reusables"

Item {
    id: view
    required property var panel
    property alias nightLight: nightLightState
    property alias coffee: coffeeState

    readonly property var defaultToggleLayout: [
        { id: "wifi", hidden: false },
        { id: "bluetooth", hidden: false },
        { id: "audio", hidden: false },
        { id: "mic", hidden: false },
        { id: "powerProfile", hidden: false },
        { id: "easyEffects", hidden: false },
        { id: "screenSnip", hidden: false },
        { id: "nightLight", hidden: false },
        { id: "warp", hidden: false },
        { id: "coffee", hidden: false },
        { id: "airplane", hidden: false },
        { id: "media", hidden: false },
        { id: "colorPicker", hidden: false },
        { id: "gameMode", hidden: false },
        { id: "darkMode", hidden: false },
        { id: "hotspot", hidden: false }
    ]

    property int layoutRevision: 0
    property var toggleLayout: defaultToggleLayout.slice()
    property int selectedEditIndex: -1
    property int dragSourceIndex: -1
    property int dragTargetIndex: -1
    property var gridCards: []

    function registerGridCard(cardItem) {
        let arr = gridCards.slice();
        if (arr.indexOf(cardItem) === -1) arr.push(cardItem);
        gridCards = arr;
    }

    function unregisterGridCard(cardItem) {
        let idx = gridCards.indexOf(cardItem);
        if (idx === -1) return;
        let arr = gridCards.slice();
        arr.splice(idx, 1);
        gridCards = arr;
    }

    // Find the nearest toggle slot across *both* grids so dragging works
    // seamlessly between the primary box and the extra box.
    function findDropTarget(controllerPt) {
        let bestIdx = -1;
        let bestDist = Infinity;
        let margin = panel.s(18);
        for (let i = 0; i < gridCards.length; i++) {
            let c = gridCards[i];
            if (!c || !c.visible) continue;
            let p = c.mapFromItem(view, controllerPt.x, controllerPt.y);
            if (p.x < -margin || p.y < -margin || p.x > c.width + margin || p.y > c.height + margin) continue;
            let idx = c.dropIndexAt(p.x, p.y);
            if (idx < 0) continue;
            if (p.x >= 0 && p.y >= 0 && p.x <= c.width && p.y <= c.height) {
                return idx; // pointer is inside this card — prefer it
            }
            let cx = c.width / 2;
            let cy = c.height / 2;
            let d = (p.x - cx) * (p.x - cx) + (p.y - cy) * (p.y - cy);
            if (d < bestDist) {
                bestDist = d;
                bestIdx = idx;
            }
        }
        return bestIdx;
    }

    readonly property var activeDisplayList: {
        let dummy = layoutRevision;
        let out = [];
        for (let i = 0; i < toggleLayout.length; i++) {
            let item = toggleLayout[i];
            if (!item) continue;
            if (item.id === "warp" && !warpInstalled && !panel.editMode) continue;
            if (panel.editMode || !item.hidden) {
                out.push({ id: item.id, hidden: Boolean(item.hidden), layoutIdx: i });
            }
        }
        return out;
    }

    readonly property bool splitTwoCards: panel.layoutMode === "bento" && panel.showExtraButtons
    readonly property int splitCount: Math.max(1, Number(panel.leftButtonCount) || 8)

    readonly property var primaryDisplayList: {
        let list = activeDisplayList;
        if (!splitTwoCards) return list;
        return list.slice(0, splitCount);
    }

    readonly property var secondaryDisplayList: {
        let list = activeDisplayList;
        if (!splitTwoCards) return [];
        return list.slice(splitCount);
    }

    readonly property string togglesFilePath: (typeof Caching !== "undefined" && Caching.getCacheDir)
        ? (Caching.getCacheDir("syspanel") + "/toggles.json")
        : ((Quickshell.env("HOME") || "") + "/.cache/serpantinum/syspanel/toggles.json")

    function loadToggleLayout() {
        let raw = typeof togglesFile.text === "function" ? togglesFile.text() : togglesFile.text;
        if (!raw || String(raw).trim() === "") return;
        try {
            let parsed = JSON.parse(raw);
            if (!Array.isArray(parsed) || parsed.length === 0) return;
            let knownIds = defaultToggleLayout.map(t => t.id);
            let merged = [];
            let seen = {};
            for (let i = 0; i < parsed.length; i++) {
                let entry = parsed[i];
                if (entry && entry.id && knownIds.indexOf(entry.id) !== -1 && !seen[entry.id]) {
                    seen[entry.id] = true;
                    merged.push({ id: entry.id, hidden: Boolean(entry.hidden) });
                }
            }
            for (let j = 0; j < knownIds.length; j++) {
                if (!seen[knownIds[j]]) merged.push({ id: knownIds[j], hidden: false });
            }
            toggleLayout = merged;
            layoutRevision++;
        } catch (e) {}
    }

    function saveToggleLayout() {
        let jsonStr = JSON.stringify(toggleLayout);
        saveTogglesProc.command = [
            "bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "toggles-save", view.togglesFilePath, jsonStr
        ];
        saveTogglesProc.running = false;
        saveTogglesProc.running = true;
    }

    function resetToggleLayout() {
        toggleLayout = defaultToggleLayout.slice();
        selectedEditIndex = -1;
        dragSourceIndex = -1;
        dragTargetIndex = -1;
        layoutRevision++;
        saveToggleLayout();
    }

    function swapToggles(idxA, idxB) {
        if (idxA === idxB || idxA < 0 || idxB < 0 || idxA >= toggleLayout.length || idxB >= toggleLayout.length) return;
        let next = toggleLayout.slice();
        let tmp = next[idxA];
        next[idxA] = next[idxB];
        next[idxB] = tmp;
        toggleLayout = next;
        selectedEditIndex = -1;
        layoutRevision++;
        saveToggleLayout();
    }

    function moveToggle(fromIdx, toIdx) {
        if (fromIdx === toIdx || fromIdx < 0 || toIdx < 0 || fromIdx >= toggleLayout.length || toIdx >= toggleLayout.length) return;
        let next = toggleLayout.slice();
        let item = next.splice(fromIdx, 1)[0];
        next.splice(toIdx, 0, item);
        toggleLayout = next;
        selectedEditIndex = -1;
        layoutRevision++;
        saveToggleLayout();
    }

    function toggleHiddenAt(idx) {
        if (idx < 0 || idx >= toggleLayout.length) return;
        let next = toggleLayout.slice();
        next[idx] = { id: next[idx].id, hidden: !next[idx].hidden };
        toggleLayout = next;
        layoutRevision++;
        saveToggleLayout();
    }

    Connections {
        target: view.panel
        function onEditModeChanged() {
            if (!view.panel.editMode) {
                view.selectedEditIndex = -1;
                view.dragSourceIndex = -1;
                view.dragTargetIndex = -1;
            }
        }
    }

    FileView {
        id: togglesFile
        path: view.togglesFilePath
        onLoaded: view.loadToggleLayout()
    }

    Process {
        id: saveTogglesProc
        running: false
    }

    function refreshAllStates() {
        nightLightState.updateState();
        coffeeState.updateState();
        easyEffectsCheck.running = false;
        easyEffectsCheck.running = true;
        warpCheck.running = false;
        warpCheck.running = true;
        warpProbe.running = false;
        warpProbe.running = true;
        hotspotCheck.running = false;
        hotspotCheck.running = true;
        gameModeCheck.running = false;
        gameModeCheck.running = true;
    }

    // State Holders for Night Light & Caffeine
    QtObject {
        id: nightLightState
        property bool isActive: false
        function updateState() {
            let anyEnabled = false;
            if (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") {
                anyEnabled = Gamma.isAnyEnabled();
            }
            isActive = anyEnabled;
        }
        Component.onCompleted: updateState()
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        enabled: view.panel.visible
        ignoreUnknownSignals: true
        function onSettingsLoaded() {
            nightLightState.updateState();
            coffeeState.updateState();
        }
    }
    Connections {
        target: typeof Gamma !== "undefined" ? Gamma : null
        enabled: view.panel.visible
        ignoreUnknownSignals: true
        function onSettingsChanged() { nightLightState.updateState(); }
    }

    QtObject {
        id: coffeeState
        property bool isActive: false
        property double coffeeStartTime: 0
        property double coffeeEndTime: 0
        property int remainingSeconds: 0

        readonly property string remainingTimeString: {
            if (isActive && coffeeEndTime <= 0) return "∞";
            let secs = remainingSeconds;
            if (secs <= 0) return "< 1m";
            let h = Math.floor(secs / 3600);
            let m = Math.floor((secs % 3600) / 60);
            if (h > 0) return h + "h " + (m < 10 ? "0" + m : m) + "m";
            return Math.max(1, m) + "m";
        }

        function updateRemaining() {
            if (!isActive || coffeeEndTime <= 0) {
                remainingSeconds = 0;
                return;
            }
            let diff = Math.round((coffeeEndTime - Date.now()) / 1000);
            if (diff <= 0) {
                remainingSeconds = 0;
                disableCaffeine();
            } else {
                remainingSeconds = diff;
            }
        }

        function syncConfig(enabled) {
            if (typeof Config === "undefined") return;
            let idleObj = Object.assign({}, Config.getSetting("idle", {}));
            idleObj.manualInhibit = enabled;
            idleObj.caffeineStartTime = enabled ? coffeeStartTime : 0;
            idleObj.caffeineEndTime = enabled ? coffeeEndTime : 0;
            Config.setSetting("idle", idleObj);
        }

        function enableCaffeine(durationMs) {
            let now = Date.now();
            coffeeStartTime = now;
            coffeeEndTime = durationMs > 0 ? now + durationMs : 0;
            isActive = true;
            updateRemaining();
            syncConfig(true);
        }

        function increaseCaffeine(addMs) {
            let now = Date.now();
            if (!isActive || coffeeEndTime <= now) enableCaffeine(addMs);
            else {
                coffeeEndTime += addMs;
                updateRemaining();
                syncConfig(true);
            }
        }

        function disableCaffeine() {
            isActive = false;
            coffeeStartTime = 0;
            coffeeEndTime = 0;
            remainingSeconds = 0;
            syncConfig(false);
        }

        function updateState() {
            if (typeof Config === "undefined") return;
            let idleObj = Config.getSetting("idle", {}) || {};
            let endTime = Number(idleObj.caffeineEndTime) || 0;
            if (!idleObj.manualInhibit) {
                isActive = false;
                coffeeStartTime = 0;
                coffeeEndTime = 0;
                remainingSeconds = 0;
            } else if (endTime > 0 && endTime <= Date.now()) {
                disableCaffeine();
            } else {
                coffeeStartTime = Number(idleObj.caffeineStartTime) || 0;
                coffeeEndTime = endTime;
                isActive = true;
                updateRemaining();
            }
        }
        Component.onCompleted: updateState()
    }

    Timer {
        interval: view.panel.visible ? 1000 : 15000
        repeat: true
        running: coffeeState.isActive
        triggeredOnStart: true
        onTriggered: coffeeState.updateRemaining()
    }

    // Background process checks for EasyEffects, WARP, Hotspot, GameMode
    property bool easyEffectsActive: false
    property bool warpInstalled: false
    property bool warpConnected: false
    property bool warpDaemonRunning: true
    property bool hotspotActive: false
    property bool gameModeActive: false
    property bool gameModeSavedBlur: ThemeBackend.blurBackground
    property real gameModeSavedOpacity: ThemeBackend.elementOpacity
    property bool warpBusy: false

    Process {
        id: easyEffectsCheck
        running: false
        command: ["pgrep", "-x", "easyeffects"]
        onExited: (code) => { view.easyEffectsActive = (code === 0); }
    }

    Process {
        id: warpProbe
        running: false
        command: ["bash", "-c", "command -v warp-cli"]
        stdout: StdioCollector {
            onStreamFinished: { view.warpInstalled = ((this.text || "").trim().length > 0); }
        }
    }

    Process {
        id: warpCheck
        running: false
        command: ["warp-cli", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                let txt = this.text || "";
                view.warpDaemonRunning = !txt.includes("Unable to connect");
                view.warpConnected = txt.includes("Connected") && !txt.includes("Disconnected");
            }
        }
        onExited: (code) => {
            if (code !== 0 && !view.warpConnected) view.warpDaemonRunning = false;
        }
    }

    Process {
        id: warpToggleProc
        running: false
        onExited: (code) => {
            view.warpBusy = false;
            if (code !== 0) {
                Quickshell.execDetached([
                    "serpantinum-core", "notify",
                    "--app", "Cloudflare WARP",
                    "--urgency", "normal",
                    "--",
                    "Cloudflare WARP",
                    "Could not toggle Cloudflare VPN (warp-svc / warp-cli)."
                ]);
            }
            warpPollDelay.restart();
        }
    }

    Timer {
        id: warpPollDelay
        interval: 600
        onTriggered: { warpCheck.running = false; warpCheck.running = true; }
    }

    Process {
        id: hotspotCheck
        running: false
        command: ["nmcli", "-t", "-f", "NAME", "connection", "show", "--active"]
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = (this.text || "").split("\n");
                view.hotspotActive = lines.some(l => l.trim() === "Hotspot");
            }
        }
    }

    Process {
        id: hotspotActionProc
        running: false
        onExited: { hotspotCheck.running = false; hotspotCheck.running = true; }
    }

    Process {
        id: gameModeCheck
        running: false
        command: ["hyprctl", "getoption", "animations:enabled", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(this.text);
                    let isGame = (obj.int === 0 || obj.bool === false);
                    view.gameModeActive = isGame;
                    if (ThemeBackend.gameModeOverride !== isGame) {
                        ThemeBackend.gameModeOverride = isGame;
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: pickerProc
        running: false
        command: ["hyprpicker", "-a"]
        stdout: StdioCollector {
            onStreamFinished: {
                let hex = (this.text || "").trim();
                if (hex !== "") {
                    Quickshell.execDetached([
                        "serpantinum-core", "notify",
                        "--app", "Color Picker",
                        "--",
                        "Copied color",
                        hex
                    ]);
                }
            }
        }
    }

    Timer {
        id: delayedSnipTimer
        interval: 280
        property bool fullMode: false
        onTriggered: {
            if (fullMode) Quickshell.execDetached(["serpantinum", "screenshot", "--full"]);
            else Quickshell.execDetached(["serpantinum", "screenshot"]);
        }
    }

    Timer {
        id: delayedPickerTimer
        interval: 280
        onTriggered: {
            pickerProc.running = false;
            pickerProc.running = true;
        }
    }

    function toggleMeta(id) {
        switch (id) {
            case "wifi":
                return {
                    active: view.panel.wifiRadioEnabled,
                    icon: view.panel.wifiRadioEnabled ? "󰤨" : "󰤮",
                    tip: "Wi-Fi" + (view.panel.wifiRadioEnabled ? " · R-Click: Networks" : " (Off)"),
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "bluetooth":
                return {
                    active: view.panel.btRadioEnabled,
                    icon: view.panel.btRadioEnabled ? "󰂯" : "󰂲",
                    tip: "Bluetooth" + (view.panel.btRadioEnabled ? " · R-Click: Devices" : " (Off)"),
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "audio":
                return {
                    active: !view.panel.sysMuted,
                    icon: !view.panel.sysMuted ? "󰕾" : "󰖁",
                    tip: "Audio · R-Click: Output",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "mic":
                return {
                    active: !view.panel.sysMicMuted,
                    icon: !view.panel.sysMicMuted ? "󰍬" : "󰍭",
                    tip: "Mic · R-Click: Input",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "powerProfile":
                return {
                    active: view.panel.powerProfile !== "balanced",
                    icon: view.panel.powerProfile === "performance" ? "󰈸"
                        : (view.panel.powerProfile === "power-saver" ? "󰌪" : "󰗑"),
                    tip: "Profile: " + view.panel.powerProfile,
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "easyEffects":
                return {
                    active: view.easyEffectsActive,
                    icon: "󰺢",
                    tip: "EasyEffects · R-Click: GUI",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "screenSnip":
                return {
                    active: false,
                    icon: "󰆞",
                    tip: "Screenshot · R-Click: Full",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "nightLight":
                return {
                    active: nightLightState.isActive,
                    icon: "󰖔",
                    tip: "Night Light · R-Click: Temp",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "warp":
                return {
                    active: view.warpConnected,
                    icon: "󰅟",
                    tip: view.warpDaemonRunning
                        ? ("VPN (Cloudflare): " + (view.warpConnected ? "Connected" : "Off"))
                        : "VPN (Cloudflare) · warp-svc stopped",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "coffee":
                return {
                    active: coffeeState.isActive,
                    icon: "󰅶",
                    tip: coffeeState.isActive ? ("Caffeine (" + coffeeState.remainingTimeString + ") · R-Click: +1h") : "Caffeine (Keep Awake)",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "airplane":
                return {
                    active: !view.panel.wifiRadioEnabled && !view.panel.btRadioEnabled,
                    icon: "󰀝",
                    tip: (!view.panel.wifiRadioEnabled && !view.panel.btRadioEnabled) ? "Airplane Mode (On)" : "Airplane Mode",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalCoral : ThemeBackend.red
                };
            case "media":
                return {
                    active: view.panel.showMediaCard || MprisController.isPlaying,
                    icon: "󰎈",
                    tip: "Media Player · R-Click: Equalizer",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "colorPicker":
                return {
                    active: false,
                    icon: "󰏘",
                    tip: "Color Picker · R-Click: Clipboard",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "gameMode":
                return {
                    active: view.gameModeActive,
                    icon: "󰊗",
                    tip: "Game Mode" + (view.gameModeActive ? " (On)" : ""),
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            case "darkMode": {
                let t = Config.getSetting("theme", { "mode": "dark" });
                let isDark = (t && t.mode !== "light");
                return {
                    active: isDark,
                    icon: "󰔎",
                    tip: isDark ? "Theme: Dark" : "Theme: Light",
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            }
            case "hotspot":
                return {
                    active: view.hotspotActive,
                    icon: "󰀃",
                    tip: "Hotspot" + (view.hotspotActive ? " (Active)" : ""),
                    accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                };
            default:
                return { active: false, icon: "", tip: "", accent: view.panel.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue };
        }
    }

    function triggerToggle(id, isRight) {
        if (!isRight) Sounds.playSfx("system/quick_click.wav");
        switch (id) {
            case "wifi":
                if (isRight) view.panel.openDialog("wifi");
                else Networking.wifiEnabled = !Networking.wifiEnabled;
                break;
            case "bluetooth":
                if (isRight) view.panel.openDialog("bluetooth");
                else if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                break;
            case "audio":
                if (isRight) view.panel.openDialog("audioOutput");
                else if (Audio.defaultSink) Audio.toggleMute(Audio.defaultSink);
                break;
            case "mic":
                if (isRight) view.panel.openDialog("audioInput");
                else if (Audio.defaultSource) Audio.toggleMute(Audio.defaultSource);
                break;
            case "powerProfile":
                if (isRight) {
                    view.panel.openBottomTab(2);
                } else if (PowerProfiles.hasPerformanceProfile) {
                    if (PowerProfiles.profile === PowerProfile.PowerSaver) PowerProfiles.profile = PowerProfile.Balanced;
                    else if (PowerProfiles.profile === PowerProfile.Balanced) PowerProfiles.profile = PowerProfile.Performance;
                    else PowerProfiles.profile = PowerProfile.PowerSaver;
                } else {
                    PowerProfiles.profile = (PowerProfiles.profile === PowerProfile.Balanced) ? PowerProfile.PowerSaver : PowerProfile.Balanced;
                }
                break;
            case "easyEffects":
                if (isRight) {
                    view.panel.closeAnim.start();
                    Quickshell.execDetached(["easyeffects"]);
                } else if (view.easyEffectsActive) {
                    Quickshell.execDetached(["pkill", "-x", "easyeffects"]);
                    view.easyEffectsActive = false;
                } else {
                    Quickshell.execDetached(["easyeffects", "--gapplication-service"]);
                    view.easyEffectsActive = true;
                }
                break;
            case "screenSnip":
                delayedSnipTimer.fullMode = isRight;
                view.panel.closeAnim.start();
                delayedSnipTimer.restart();
                break;
            case "nightLight":
                if (isRight) {
                    view.panel.openDialog("nightLight");
                } else {
                    let target = !(Gamma.isAnyEnabled && Gamma.isAnyEnabled());
                    Gamma.setEnabled("", target);
                    nightLightState.updateState();
                }
                break;
            case "warp":
                if (isRight) {
                    warpCheck.running = false;
                    warpCheck.running = true;
                } else if (!view.warpBusy) {
                    view.warpBusy = true;
                    if (!view.warpConnected) {
                        if (!view.warpDaemonRunning) {
                            warpToggleProc.command = ["bash", "-c", "pkexec systemctl start warp-svc && sleep 1 && warp-cli connect"];
                        } else {
                            warpToggleProc.command = ["warp-cli", "connect"];
                        }
                    } else {
                        warpToggleProc.command = ["bash", "-c", "warp-cli disconnect; pkexec systemctl stop warp-svc"];
                    }
                    warpToggleProc.running = false;
                    warpToggleProc.running = true;
                }
                break;
            case "coffee":
                if (isRight) coffeeState.increaseCaffeine(3600 * 1000);
                else if (coffeeState.isActive) coffeeState.disableCaffeine();
                else coffeeState.enableCaffeine(0);
                break;
            case "airplane":
                if (!isRight) {
                    let enableAirplane = !(!view.panel.wifiRadioEnabled && !view.panel.btRadioEnabled);
                    if (enableAirplane) {
                        view.panel.btStateBeforeAirplane = view.panel.btRadioEnabled;
                        view.panel.wifiStateBeforeAirplane = view.panel.wifiRadioEnabled;
                        Networking.wifiEnabled = false;
                        if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = false;
                    } else {
                        let restoreWifi = view.panel.wifiStateBeforeAirplane;
                        let restoreBt = view.panel.btStateBeforeAirplane;
                        if (!restoreWifi && !restoreBt) restoreWifi = true;
                        Networking.wifiEnabled = restoreWifi;
                        if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = restoreBt;
                    }
                }
                break;
            case "media":
                if (isRight) view.panel.switchAppWidget("music", "");
                else view.panel.showMediaCard = !view.panel.showMediaCard;
                break;
            case "colorPicker":
                if (isRight) {
                    view.panel.startExit(function() {
                        if (typeof ClipboardController !== "undefined") ClipboardController.toggle();
                    });
                } else {
                    view.panel.closeAnim.start();
                    delayedPickerTimer.restart();
                }
                break;
            case "gameMode":
                if (!isRight) {
                    let next = !view.gameModeActive;
                    view.gameModeActive = next;
                    ThemeBackend.gameModeOverride = next;
                    if (next) {
                        Quickshell.execDetached([
                            "hyprctl", "eval",
                            "hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false } } })"
                        ]);
                    } else {
                        Quickshell.execDetached(["hyprctl", "reload"]);
                    }
                }
                break;
            case "darkMode":
                if (!isRight) {
                    let t = Object.assign({}, Config.getSetting("theme", { "mode": "dark", "matugen": true }));
                    let nextMode = (t.mode === "light") ? "dark" : "light";
                    t.mode = nextMode;
                    Config.setSetting("theme", t);
                    if (typeof AppTheming !== "undefined" && typeof AppTheming.requestColorSchemeSync === "function") {
                        AppTheming.requestColorSchemeSync();
                    }
                    let wp = Caching.getCacheDir("wallpaper") + "/current_wallpaper.png";
                    if (typeof Matugen !== "undefined" && typeof Matugen.generate === "function") {
                        Matugen.generate(Matugen.lastWallpaper || wp, nextMode, t.schemeType);
                    }
                }
                break;
            case "hotspot":
                if (isRight) {
                    view.panel.openDialog("wifi");
                } else {
                    if (view.hotspotActive) {
                        hotspotActionProc.command = ["nmcli", "connection", "down", "Hotspot"];
                    } else {
                        hotspotActionProc.command = [
                            "bash", "-c",
                            "nmcli connection delete id Hotspot 2>/dev/null; exec nmcli dev wifi hotspot con-name Hotspot ssid Serpantinum password serpantinum123"
                        ];
                    }
                    hotspotActionProc.running = false;
                    hotspotActionProc.running = true;
                }
                break;
        }
    }

    z: 5
    implicitWidth: primaryGridCard.implicitWidth
    implicitHeight: primaryGridCard.implicitHeight
    Layout.fillWidth: true
    Layout.preferredHeight: implicitHeight
    Layout.minimumHeight: implicitHeight
    Layout.maximumHeight: implicitHeight
    opacity: view.panel.introQuickActions
    transform: Translate {
        x: (view.panel.isLeftAnchored ? -view.panel.rowSlideDistance : view.panel.rowSlideDistance) * (1.0 - view.panel.introQuickActions)
    }

    SystemPanelQuickGridCard {
        id: primaryGridCard
        anchors.fill: parent
        controller: view
        panel: view.panel
        itemsModel: view.primaryDisplayList
        gridColumns: view.panel.layoutMode === "bento" ? 4 : 8
        tileHeight: view.panel.layoutMode === "bento" ? 34 : 38
    }
}
