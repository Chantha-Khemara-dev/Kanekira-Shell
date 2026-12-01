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

    readonly property var activeDisplayList: {
        let dummy = layoutRevision;
        let out = [];
        for (let i = 0; i < toggleLayout.length; i++) {
            let item = toggleLayout[i];
            if (!item) continue;
            if (panel.editMode || !item.hidden) {
                out.push({ id: item.id, hidden: Boolean(item.hidden), layoutIdx: i });
            }
        }
        return out;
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
        layoutRevision++;
        saveToggleLayout();
    }

    function moveToggle(fromIdx, toIdx) {
        if (fromIdx === toIdx || fromIdx < 0 || toIdx < 0 || fromIdx >= toggleLayout.length || toIdx >= toggleLayout.length) return;
        let next = toggleLayout.slice();
        let item = next.splice(fromIdx, 1)[0];
        next.splice(toIdx, 0, item);
        toggleLayout = next;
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
                    "Could not toggle warp-svc / warp-cli."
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
                    accent: ThemeBackend.blue
                };
            case "bluetooth":
                return {
                    active: view.panel.btRadioEnabled,
                    icon: view.panel.btRadioEnabled ? "󰂯" : "󰂲",
                    tip: "Bluetooth" + (view.panel.btRadioEnabled ? " · R-Click: Devices" : " (Off)"),
                    accent: ThemeBackend.blue
                };
            case "audio":
                return {
                    active: !view.panel.sysMuted,
                    icon: !view.panel.sysMuted ? "󰕾" : "󰖁",
                    tip: "Audio · R-Click: Output",
                    accent: ThemeBackend.blue
                };
            case "mic":
                return {
                    active: !view.panel.sysMicMuted,
                    icon: !view.panel.sysMicMuted ? "󰍬" : "󰍭",
                    tip: "Mic · R-Click: Input",
                    accent: ThemeBackend.blue
                };
            case "powerProfile":
                return {
                    active: view.panel.powerProfile !== "balanced",
                    icon: view.panel.powerProfile === "performance" ? "󰈸"
                        : (view.panel.powerProfile === "power-saver" ? "󰌪" : "󰗑"),
                    tip: "Profile: " + view.panel.powerProfile,
                    accent: ThemeBackend.blue
                };
            case "easyEffects":
                return {
                    active: view.easyEffectsActive,
                    icon: "󰺢",
                    tip: "EasyEffects · R-Click: GUI",
                    accent: ThemeBackend.blue
                };
            case "screenSnip":
                return {
                    active: false,
                    icon: "󰆞",
                    tip: "Screenshot · R-Click: Full",
                    accent: ThemeBackend.blue
                };
            case "nightLight":
                return {
                    active: nightLightState.isActive,
                    icon: "󰖔",
                    tip: "Night Light · R-Click: Temp",
                    accent: ThemeBackend.blue
                };
            case "warp":
                return {
                    active: view.warpConnected,
                    icon: "󰅟",
                    tip: view.warpDaemonRunning
                        ? ("WARP: " + (view.warpConnected ? "Connected" : "Off"))
                        : "WARP (warp-svc stopped)",
                    accent: ThemeBackend.blue
                };
            case "coffee":
                return {
                    active: coffeeState.isActive,
                    icon: "󰅶",
                    tip: coffeeState.isActive ? ("Caffeine (" + coffeeState.remainingTimeString + ") · R-Click: +1h") : "Caffeine (Keep Awake)",
                    accent: ThemeBackend.blue
                };
            case "airplane":
                return {
                    active: !view.panel.wifiRadioEnabled && !view.panel.btRadioEnabled,
                    icon: "󰀝",
                    tip: (!view.panel.wifiRadioEnabled && !view.panel.btRadioEnabled) ? "Airplane Mode (On)" : "Airplane Mode",
                    accent: ThemeBackend.red
                };
            case "media":
                return {
                    active: view.panel.showMediaCard || MprisController.isPlaying,
                    icon: "󰎈",
                    tip: "Media Player · R-Click: Equalizer",
                    accent: ThemeBackend.blue
                };
            case "colorPicker":
                return {
                    active: false,
                    icon: "󰏘",
                    tip: "Color Picker · R-Click: Clipboard",
                    accent: ThemeBackend.blue
                };
            case "gameMode":
                return {
                    active: view.gameModeActive,
                    icon: "󰊗",
                    tip: "Game Mode" + (view.gameModeActive ? " (On)" : ""),
                    accent: ThemeBackend.blue
                };
            case "darkMode": {
                let t = Config.getSetting("theme", { "mode": "dark" });
                let isDark = (t && t.mode !== "light");
                return {
                    active: isDark,
                    icon: "󰔎",
                    tip: isDark ? "Theme: Dark" : "Theme: Light",
                    accent: ThemeBackend.blue
                };
            }
            case "hotspot":
                return {
                    active: view.hotspotActive,
                    icon: "󰀃",
                    tip: "Hotspot" + (view.hotspotActive ? " (Active)" : ""),
                    accent: ThemeBackend.blue
                };
            default:
                return { active: false, icon: "", tip: "", accent: ThemeBackend.blue };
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
    Layout.fillWidth: true
    Layout.preferredHeight: outerCol.implicitHeight + view.panel.s(14)
    Layout.maximumHeight: outerCol.implicitHeight + view.panel.s(14)
    opacity: view.panel.introQuickActions
    transform: Translate {
        x: (view.panel.isLeftAnchored ? -view.panel.rowSlideDistance : view.panel.rowSlideDistance) * (1.0 - view.panel.introQuickActions)
    }

    Rectangle {
        anchors.fill: parent
        radius: view.panel.boxRadius
        color: qaBgGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))
        border.width: view.panel.editMode ? 1 : 0
        border.color: view.panel.editMode ? ThemeBackend.blue : "transparent"

        GlassFill {
            id: qaBgGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.surface0
            tintAmount: 0.3
        }
    }

    ColumnLayout {
        id: outerCol
        anchors.fill: parent
        anchors.margins: view.panel.s(7)
        spacing: view.panel.s(6)

        // Edit/Arrange Toolbar (shown when Pencil icon is active)
        RowLayout {
            visible: view.panel.editMode
            Layout.fillWidth: true
            Layout.leftMargin: view.panel.s(4)
            Layout.rightMargin: view.panel.s(4)
            spacing: view.panel.s(6)

            Text {
                Layout.fillWidth: true
                text: view.dragSourceIndex >= 0
                    ? "Dragging toggle... drop on slot"
                    : (view.selectedEditIndex >= 0
                        ? "Tap slot to swap"
                        : "Drag or Tap: Reorder · R-Click: Hide")
                font.family: ThemeBackend.fontFamily
                font.weight: Font.Bold
                font.pixelSize: view.panel.s(9)
                color: ThemeBackend.blue
                elide: Text.ElideRight
            }

            ClickButton {
                Layout.preferredHeight: view.panel.s(26)
                horizontalPadding: view.panel.s(9)
                cornerRadius: view.panel.s(8)
                buttonIcon: "󰸉"
                buttonText: "Wall"
                textFontSize: view.panel.s(10)
                iconFontSize: view.panel.s(12)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onTriggered: {
                    view.panel.editMode = false;
                    view.panel.switchAppWidget("wallpaper", "");
                }
            }

            ClickButton {
                Layout.preferredHeight: view.panel.s(26)
                horizontalPadding: view.panel.s(9)
                cornerRadius: view.panel.s(8)
                buttonIcon: "󰑓"
                buttonText: "Reset"
                textFontSize: view.panel.s(10)
                iconFontSize: view.panel.s(12)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                onTriggered: view.resetToggleLayout()
            }

            ClickButton {
                Layout.preferredHeight: view.panel.s(26)
                horizontalPadding: view.panel.s(9)
                cornerRadius: view.panel.s(8)
                buttonIcon: "󰄬"
                buttonText: "Done"
                textFontSize: view.panel.s(10)
                iconFontSize: view.panel.s(12)
                accentColor: ThemeBackend.blue
                textColor: ThemeBackend.crust
                onTriggered: view.panel.editMode = false
            }
        }

        GridLayout {
            id: quickGrid
            Layout.fillWidth: true
            columns: 8
            columnSpacing: view.panel.s(6)
            rowSpacing: view.panel.s(6)

            Repeater {
                model: view.activeDisplayList

                delegate: Rectangle {
                    id: qaBtn
                    required property var modelData
                    readonly property var meta: view.toggleMeta(modelData.id)
                    readonly property bool isActive: meta.active
                    readonly property bool isSelectedForSwap: view.panel.editMode && view.selectedEditIndex === modelData.layoutIdx
                    readonly property bool isDragSource: view.panel.editMode && view.dragSourceIndex === modelData.layoutIdx
                    readonly property bool isDragTarget: view.panel.editMode && view.dragTargetIndex === modelData.layoutIdx && !isDragSource
                    readonly property bool isHiddenItem: Boolean(modelData.hidden)

                    Layout.fillWidth: true
                    Layout.preferredHeight: view.panel.s(38)
                    Layout.maximumHeight: view.panel.s(38)
                    radius: height / 2
                    z: isDragSource ? 100 : (qaMa.containsMouse ? 50 : 1)
                    opacity: isHiddenItem ? 0.35 : (isDragSource ? 0.85 : 1.0)
                    border.width: (isSelectedForSwap || isDragTarget) ? 2 : (view.panel.editMode ? 1 : 0)
                    border.color: (isSelectedForSwap || isDragTarget) ? ThemeBackend.text : (view.panel.editMode ? Qt.alpha(ThemeBackend.blue, 0.45) : "transparent")

                    property real dragX: 0
                    property real dragY: 0
                    transform: Translate {
                        x: qaBtn.dragX
                        y: qaBtn.dragY
                    }

                    property real togglePulse: 0.0
                    onIsActiveChanged: {
                        if (qaGlass.active) togglePulseAnim.restart();
                    }

                    SequentialAnimation {
                        id: togglePulseAnim
                        NumberAnimation { target: qaBtn; property: "togglePulse"; to: 1.0; duration: 90; easing.type: Easing.OutQuad }
                        NumberAnimation { target: qaBtn; property: "togglePulse"; to: 0.0; duration: 480; easing.type: Easing.OutCubic }
                    }

                    color: qaGlass.active ? "transparent"
                        : (isActive ? meta.accent
                        : ThemeBackend.faded(qaMa.containsMouse ? ThemeBackend.surface1 : Qt.darker(ThemeBackend.surface0, 1.04)))

                    GlassFill {
                        id: qaGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: qaBtn.isActive ? qaBtn.meta.accent : (qaMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
                        tintAmount: qaBtn.isActive ? 0.65 : 0.35
                        shadow: 1
                        press: (qaMa.pressed || qaBtn.isDragSource) ? 1 : (qaMa.containsMouse ? 0.25 : 0)
                        pulse: qaBtn.togglePulse
                        Behavior on press { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                        Behavior on tintAmount { NumberAnimation { duration: 150 } }
                    }

                    Behavior on color {
                        enabled: view.panel.visible
                        ColorAnimation { duration: 150 }
                    }

                    scale: qaBtn.isDragSource ? 1.12 : (qaMa.pressed ? 0.92 : (qaMa.containsMouse ? 1.03 : 1.0))
                    Behavior on scale {
                        enabled: view.panel.visible
                        NumberAnimation { duration: 200; easing.type: Easing.OutQuart }
                    }

                    Loader {
                        z: 3
                        anchors.fill: parent
                        active: Festive.decorations
                        sourceComponent: Component {
                            SystemPanelQuickActionChristmasDecor {
                                panel: view.panel
                                actionId: qaBtn.meta && qaBtn.meta.id ? String(qaBtn.meta.id) : ""
                                isActive: qaBtn.isActive
                                isHovered: qaMa.containsMouse
                                cornerRadius: qaBtn.radius
                                bulbColor: qaBtn.meta && qaBtn.meta.accent ? qaBtn.meta.accent : Festive.gold
                                seed: qaBtn.tileIdx + 1
                                showHat: qaBtn.tileIdx === 0
                                showHolly: qaBtn.tileIdx === 3
                            }
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: view.panel.s(17)
                        color: (qaBtn.isActive && !qaGlass.active) ? ThemeBackend.crust
                            : ((qaBtn.isActive || qaMa.containsMouse) ? ThemeBackend.text : ThemeBackend.subtext1)
                        text: qaBtn.meta.icon
                        Behavior on color {
                            enabled: view.panel.visible
                            ColorAnimation { duration: 150 }
                        }
                    }

                    Rectangle {
                        visible: qaMa.containsMouse && qaBtn.meta.tip !== "" && view.dragSourceIndex < 0
                        anchors.bottom: parent.top
                        anchors.bottomMargin: view.panel.s(4)
                        x: Math.max(-qaBtn.x, Math.min(quickGrid.width - qaBtn.x - width, (qaBtn.width - width) / 2))
                        width: Math.min(quickGrid.width, tipText.implicitWidth + view.panel.s(12))
                        height: tipText.implicitHeight + view.panel.s(6)
                        radius: view.panel.s(6)
                        color: ThemeBackend.crust
                        border.width: 1
                        border.color: ThemeBackend.surface2
                        z: 50

                        Text {
                            id: tipText
                            anchors.centerIn: parent
                            text: view.panel.editMode
                                ? (qaBtn.isHiddenItem ? "Hidden (R-Click to show)" : "Drag to move · Tap to swap · R-Click: Hide")
                                : qaBtn.meta.tip
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Medium
                            font.pixelSize: view.panel.s(9)
                            color: ThemeBackend.text
                        }
                    }

                    MouseArea {
                        id: qaMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: view.panel.editMode ? Qt.OpenHandCursor : Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton

                        property real pressStartX: 0
                        property real pressStartY: 0
                        property bool isDraggingThis: false

                        onPressed: (mouse) => {
                            if (view.panel.editMode && mouse.button === Qt.LeftButton) {
                                pressStartX = mouse.x;
                                pressStartY = mouse.y;
                                isDraggingThis = false;
                            }
                        }

                        onPositionChanged: (mouse) => {
                            if (!view.panel.editMode || !(mouse.buttons & Qt.LeftButton)) return;
                            let dx = mouse.x - pressStartX;
                            let dy = mouse.y - pressStartY;
                            let dist = Math.sqrt(dx * dx + dy * dy);
                            if (!isDraggingThis && dist > 6) {
                                isDraggingThis = true;
                                view.dragSourceIndex = qaBtn.modelData.layoutIdx;
                                cursorShape = Qt.ClosedHandCursor;
                            }
                            if (isDraggingThis) {
                                qaBtn.dragX = dx;
                                qaBtn.dragY = dy;

                                // Find hover target child in quickGrid (skip qaBtn itself since it is translated on top)
                                let ptInGrid = qaBtn.mapToItem(quickGrid, mouse.x, mouse.y);
                                let foundIdx = -1;
                                for (let ci = 0; ci < quickGrid.children.length; ci++) {
                                    let child = quickGrid.children[ci];
                                    if (!child || child === qaBtn || child.modelData === undefined) continue;
                                    if (ptInGrid.x >= child.x && ptInGrid.x <= child.x + child.width
                                            && ptInGrid.y >= child.y && ptInGrid.y <= child.y + child.height) {
                                        foundIdx = child.modelData.layoutIdx;
                                        break;
                                    }
                                }
                                view.dragTargetIndex = foundIdx;
                            }
                        }

                        onReleased: (mouse) => {
                            if (isDraggingThis) {
                                qaBtn.dragX = 0;
                                qaBtn.dragY = 0;
                                isDraggingThis = false;
                                cursorShape = Qt.OpenHandCursor;
                                let src = view.dragSourceIndex;
                                let tgt = view.dragTargetIndex;
                                view.dragSourceIndex = -1;
                                view.dragTargetIndex = -1;
                                if (src >= 0 && tgt >= 0 && src !== tgt) {
                                    Sounds.playSfx("system/quick_click.wav");
                                    view.moveToggle(src, tgt);
                                }
                                return;
                            }
                            if (view.panel.editMode) {
                                if (mouse.button === Qt.RightButton) {
                                    view.toggleHiddenAt(qaBtn.modelData.layoutIdx);
                                } else if (mouse.button === Qt.LeftButton) {
                                    if (view.selectedEditIndex < 0) {
                                        view.selectedEditIndex = qaBtn.modelData.layoutIdx;
                                    } else {
                                        Sounds.playSfx("system/quick_click.wav");
                                        view.swapToggles(view.selectedEditIndex, qaBtn.modelData.layoutIdx);
                                        view.selectedEditIndex = -1;
                                    }
                                }
                                return;
                            }
                            if (mouse.button === Qt.LeftButton || mouse.button === Qt.RightButton) {
                                view.triggerToggle(qaBtn.modelData.id, mouse.button === Qt.RightButton);
                            }
                        }

                        onCanceled: {
                            if (isDraggingThis) {
                                qaBtn.dragX = 0;
                                qaBtn.dragY = 0;
                                isDraggingThis = false;
                                cursorShape = Qt.OpenHandCursor;
                                view.dragSourceIndex = -1;
                                view.dragTargetIndex = -1;
                            }
                        }
                    }
                }
            }
        }
    }
}
