pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../"

Singleton {
    id: root

    property var _holders: []
    readonly property int _consumers: root._holders.length
    property bool mangoHudInstalled: false
    property bool gameModeActive: false

    property bool gameDetected: false
    property string gameName: ""
    property string gameAppId: ""
    property int gamePid: 0

    property bool telemetryAvailable: false
    property real _mangoFps: -1
    property real _mangoFrametime: -1
    property real _mangoCpuLoad: -1
    property real _mangoCpuPower: -1
    property real _mangoCpuFrequencyMhz: -1
    property real _mangoGpuLoad: -1
    property real _mangoCpuTemp: -1
    property real _mangoGpuTemp: -1
    property real _mangoGpuCoreClockMhz: -1
    property real _mangoGpuMemoryClockMhz: -1
    property real _mangoVramUsedGb: -1
    property real _mangoGpuPower: -1
    property real _mangoGpuVoltage: -1
    property real _mangoRamUsedGb: -1
    property real _mangoSwapUsedGb: -1
    property real _mangoProcessMemoryGb: -1
    property string _mangoGraphicsApi: ""
    property string _mangoWineProton: ""
    property string _mangoHudVersion: ""
    property string _mangoCpuName: ""
    property string _mangoGpuName: ""
    property string _mangoGpuDriver: ""

    property string _rigCpuName: ""
    property int _rigCpuCores: 0
    property string _rigGpuName: ""
    property string _rigGpuDriver: ""
    property real _rigVramTotalGb: -1
    property real _rigRamTotalGb: -1
    property string _rigKernelVersion: ""

    property string _lastSampleId: ""
    property string _gameTargetKey: ""
    property bool _allowDirectoryTitleMatch: false
    property string gameResolution: ""
    property var _lastGameWindow: null

    property list<real> fpsHistory: []
    property list<real> frametimeHistory: []
    readonly property int historyLength: 60

    readonly property real fps: telemetryAvailable ? _mangoFps : -1
    readonly property real frametime: telemetryAvailable ? _mangoFrametime : -1
    readonly property real cpuLoad: _validMetric(_mangoCpuLoad) ? _mangoCpuLoad : OverlayResourceService.cpuUsage * 100
    readonly property real cpuPower: _mangoCpuPower > 0 ? _mangoCpuPower : -1
    readonly property real cpuFrequencyMhz: _mangoCpuFrequencyMhz > 0 ? _mangoCpuFrequencyMhz : OverlayResourceService.cpuFrequencyMhz
    readonly property list<real> cpuCoreLoads: OverlayResourceService.cpuCoreUsage.map(v => v >= 0 ? v * 100 : -1)
    readonly property int cpuCoreCount: _rigCpuCores > 0 ? _rigCpuCores : OverlayResourceService.cpuCoreUsage.length
    readonly property real gpuLoad: _preferSystemMetric(_mangoGpuLoad, OverlayResourceService.gpuUsage * 100)
    readonly property real cpuTemp: _mangoCpuTemp > 0 ? _mangoCpuTemp : (OverlayResourceService.cpuTemp > 0 ? OverlayResourceService.cpuTemp : -1)
    readonly property real gpuTemp: _preferSystemMetric(_mangoGpuTemp, OverlayResourceService.gpuTemp > 0 ? OverlayResourceService.gpuTemp : -1)
    readonly property real gpuCoreClockMhz: _preferSystemMetric(_mangoGpuCoreClockMhz, OverlayResourceService.gpuCoreClockMhz)
    readonly property real gpuMemoryClockMhz: _preferSystemMetric(_mangoGpuMemoryClockMhz, OverlayResourceService.gpuMemoryClockMhz)
    readonly property real gpuPower: _preferSystemMetric(_mangoGpuPower, OverlayResourceService.gpuPower)
    readonly property real gpuVoltage: _mangoGpuVoltage > 0 ? _mangoGpuVoltage : -1
    readonly property real ramUsedGb: _validMetric(_mangoRamUsedGb) ? _mangoRamUsedGb : OverlayResourceService.memoryUsed / (1024 * 1024)
    readonly property real ramTotalGb: OverlayResourceService.memoryTotal > 0 ? OverlayResourceService.memoryTotal / (1024 * 1024) : _rigRamTotalGb
    readonly property real vramUsedGb: _validMetric(OverlayResourceService.gpuMemoryUsedGb) ? OverlayResourceService.gpuMemoryUsedGb : _mangoVramUsedGb
    readonly property real vramTotalGb: _validMetric(OverlayResourceService.gpuMemoryTotalGb) ? OverlayResourceService.gpuMemoryTotalGb : _rigVramTotalGb
    readonly property real vramUsagePercent: _validMetric(root.vramUsedGb) && root.vramTotalGb > 0 ? Math.min(100, root.vramUsedGb / root.vramTotalGb * 100) : -1
    readonly property real processMemoryGb: _validMetric(_mangoProcessMemoryGb) ? _mangoProcessMemoryGb : -1
    readonly property real swapUsedGb: _validMetric(_mangoSwapUsedGb) ? _mangoSwapUsedGb : OverlayResourceService.swapUsed / (1024 * 1024)
    readonly property real swapTotalGb: OverlayResourceService.swapTotal / (1024 * 1024)
    readonly property real diskUsagePercent: OverlayResourceService.diskUsedPercentage * 100

    readonly property string graphicsApi: _mangoGraphicsApi.length > 0 ? _mangoGraphicsApi : "--"
    readonly property string wineProtonVersion: _mangoWineProton.length > 0 ? _mangoWineProton : "--"
    readonly property string mangoHudVersion: _mangoHudVersion.length > 0 ? _mangoHudVersion : "--"
    readonly property string cpuName: _mangoCpuName.length > 0 ? _mangoCpuName : (_rigCpuName.length > 0 ? _rigCpuName : "--")
    readonly property string gpuName: _mangoGpuName.length > 0 ? _mangoGpuName : (_rigGpuName.length > 0 ? _rigGpuName : "--")
    readonly property string gpuDriver: _mangoGpuDriver.length > 0 ? _mangoGpuDriver : (_rigGpuDriver.length > 0 ? _rigGpuDriver : "--")
    readonly property string kernelVersion: _rigKernelVersion.length > 0 ? _rigKernelVersion : "--"

    readonly property string mangoHudLogDirectory: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/mangohud"
    readonly property string accelPath: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/inir/accel/current/inir-accel"
    property bool hasAccel: false

    readonly property real averageFps: {
        if (root.fpsHistory.length === 0) return -1;
        let total = 0;
        for (const v of root.fpsHistory) total += v;
        return total / root.fpsHistory.length;
    }
    readonly property real minimumFps: root.fpsHistory.length > 0 ? Math.min(...root.fpsHistory) : -1
    readonly property real maximumFps: root.fpsHistory.length > 0 ? Math.max(...root.fpsHistory) : -1
    readonly property real averageFrametime: root.frametimeHistory.length > 0
        ? root.frametimeHistory.reduce((t, v) => t + v, 0) / root.frametimeHistory.length : -1
    readonly property real framePacingJitterMs: {
        if (root.frametimeHistory.length === 0) return -1;
        const avg = root.averageFrametime;
        let sq = 0;
        for (const v of root.frametimeHistory) sq += Math.pow(v - avg, 2);
        return Math.sqrt(sq / root.frametimeHistory.length);
    }
    readonly property real frametimeGraphScale: {
        let highest = 16;
        for (const v of root.frametimeHistory) highest = Math.max(highest, v);
        return Math.max(16, Math.ceil(highest / 4) * 4);
    }
    readonly property var frametimeGraphValues: {
        const scale = root.frametimeGraphScale;
        return root.frametimeHistory.map(v => Math.max(0, Math.min(1, v / scale)));
    }

    readonly property string telemetryState: {
        if (!root.gameDetected) return "no-game";
        if (root.telemetryAvailable) return "live";
        return root.mangoHudInstalled ? "logging-not-configured" : "mangohud-missing";
    }

    function _validMetric(value: real): bool { return value >= 0 && isFinite(value); }
    function _preferSystemMetric(mango: real, system: real): real {
        return _validMetric(system) && (!_validMetric(mango) || mango <= 0 && system > 0) ? system : mango;
    }

    function acquire(holder: var): void {
        if (!holder || root._holders.includes(holder)) return;
        const wasEmpty = root._holders.length === 0;
        root._holders = root._holders.concat([holder]);
        if (wasEmpty) {
            if (!rigInfoProcess.running) rigInfoProcess.running = true;
            if (!probeToolsProc.running) probeToolsProc.running = true;
            activeWinProc.running = true;
        }
    }

    function release(holder: var): void {
        root._holders = root._holders.filter(h => h !== holder && h !== null && h !== undefined);
        if (root._holders.length === 0) {
            if (telemetryProcess.running) telemetryProcess.running = false;
            telemetryRestartTimer.stop();
            root._resetTelemetry();
            root.gameDetected = false;
            root.gameName = "";
            root.gameAppId = "";
            root.gamePid = 0;
            root.gameResolution = "";
            root._gameTargetKey = "";
            root._allowDirectoryTitleMatch = false;
            root._lastGameWindow = null;
        }
    }

    function _isLikelyGame(appId: string, title: string): bool {
        const identity = `${appId} ${title}`.toLowerCase();
        return /(steam_app_|steam_proton|proton|wine|lutris|heroic|gamescope|godot|unity|unreal|minecraft|counter[- ]strike|overwatch|warframe|dirt|rally|\.exe)/.test(identity);
    }

    function _allowsDirectoryTitleMatch(appId: string): bool {
        return /(steam_app_|steam_proton|proton|wine|lutris|heroic|gamescope)/i.test(appId);
    }

    function _consumeActiveWindow(jsonText: string): void {
        if (root._consumers === 0) return;
        let win = null;
        try {
            const parsed = JSON.parse(jsonText.trim() || "{}");
            if (parsed && parsed.pid > 0) win = parsed;
        } catch (e) {}

        if (!win && OverlayController.isVisible && root._lastGameWindow) {
            win = root._lastGameWindow;
        }

        if (!win) {
            root._lastGameWindow = null;
            root.gameDetected = false;
            root.gameName = "";
            root.gameAppId = "";
            root.gamePid = 0;
            root.gameResolution = "";
            root._gameTargetKey = "";
            root._allowDirectoryTitleMatch = false;
            root._resetTelemetry();
            if (telemetryProcess.running) telemetryProcess.running = false;
            telemetryRestartTimer.stop();
            return;
        }

        const appId = String(win.class ?? win.initialClass ?? "").trim();
        const pid = Number(win.pid ?? 0);
        const title = String(win.title ?? win.initialTitle ?? "").trim();
        const name = (title.length > 0 && !/^steam_app_\d+$/i.test(title)) ? title : appId;
        const addr = String(win.address ?? "").trim();
        const targetKey = addr.length > 0 ? `hyprland:${addr}` : `${pid}:${appId}:${title}`;
        const size = win.size;
        const res = (Array.isArray(size) && size.length >= 2 && size[0] > 0 && size[1] > 0)
            ? `${Math.round(size[0])}x${Math.round(size[1])}` : "";

        const allowTitle = root._allowsDirectoryTitleMatch(appId);
        const changed = targetKey !== root._gameTargetKey || (appId !== root.gameAppId && !root.telemetryAvailable);

        root._gameTargetKey = targetKey;
        root._allowDirectoryTitleMatch = allowTitle;
        root.gameAppId = appId;
        root.gameName = name;
        root.gameResolution = res;
        root._lastGameWindow = win;
        root.gameModeActive = Boolean(win.fullscreen) || root._isLikelyGame(appId, title);

        if (changed) {
            root.gamePid = pid;
            root._resetTelemetry();
            root.gameDetected = root._isLikelyGame(appId, title);
            root._restartTelemetryMonitor();
        } else if (root._isLikelyGame(appId, title)) {
            root.gameDetected = true;
        }

        if (root.hasAccel && !telemetryProcess.running && !telemetryRestartTimer.running && root.gamePid > 0) {
            telemetryProcess.running = true;
        }
    }

    function _restartTelemetryMonitor(): void {
        telemetryRestartTimer.stop();
        if (telemetryProcess.running) {
            telemetryRestartTimer.restart();
            telemetryProcess.running = false;
        } else if (root._consumers > 0 && root.gamePid > 0 && root.hasAccel) {
            telemetryProcess.running = true;
        }
    }

    function _resetTelemetry(): void {
        root.telemetryAvailable = false;
        root._mangoFps = -1;
        root._mangoFrametime = -1;
        root._mangoCpuLoad = -1;
        root._mangoCpuPower = -1;
        root._mangoCpuFrequencyMhz = -1;
        root._mangoGpuLoad = -1;
        root._mangoCpuTemp = -1;
        root._mangoGpuTemp = -1;
        root._mangoGpuCoreClockMhz = -1;
        root._mangoGpuMemoryClockMhz = -1;
        root._mangoVramUsedGb = -1;
        root._mangoGpuPower = -1;
        root._mangoGpuVoltage = -1;
        root._mangoRamUsedGb = -1;
        root._mangoSwapUsedGb = -1;
        root._mangoProcessMemoryGb = -1;
        root._mangoGraphicsApi = "";
        root._mangoWineProton = "";
        root._mangoHudVersion = "";
        root._mangoCpuName = "";
        root._mangoGpuName = "";
        root._mangoGpuDriver = "";
        root._lastSampleId = "";
        root.fpsHistory = [];
        root.frametimeHistory = [];
    }

    function _payloadMetric(payload: var, key: string): real {
        const raw = payload?.[key];
        if (raw === null || raw === undefined || raw === "") return -1;
        const v = Number(raw);
        return isFinite(v) ? v : -1;
    }

    function _consumeTelemetry(output: string): void {
        if (root._consumers === 0 || root.gamePid <= 0) return;
        const lines = output.trim().split("\n").filter(l => l.trim().length > 0);
        if (lines.length === 0) return;
        let payload;
        try { payload = JSON.parse(lines[lines.length - 1]); } catch (e) { return; }
        if (Number(payload?.pid ?? 0) !== root.gamePid || String(payload?.targetKey ?? "") !== root._gameTargetKey) return;

        telemetryWatchdog.restart();
        const fps = root._payloadMetric(payload, "fps");
        const frametime = root._payloadMetric(payload, "frametime");
        const age = root._payloadMetric(payload, "logAgeMs");
        const live = payload?.available === true && root._validMetric(fps) && root._validMetric(frametime) && age >= 0 && age <= 3000;
        root.telemetryAvailable = live;
        if (!live) return;

        root.gameDetected = true;
        root._mangoFps = fps;
        root._mangoFrametime = frametime;
        root._mangoCpuLoad = root._payloadMetric(payload, "cpu_load");
        root._mangoCpuPower = root._payloadMetric(payload, "cpu_power");
        root._mangoCpuFrequencyMhz = root._payloadMetric(payload, "cpu_mhz");
        root._mangoGpuLoad = root._payloadMetric(payload, "gpu_load");
        root._mangoCpuTemp = root._payloadMetric(payload, "cpu_temp");
        root._mangoGpuTemp = root._payloadMetric(payload, "gpu_temp");
        root._mangoGpuCoreClockMhz = root._payloadMetric(payload, "gpu_core_clock");
        root._mangoGpuMemoryClockMhz = root._payloadMetric(payload, "gpu_mem_clock");
        root._mangoVramUsedGb = root._payloadMetric(payload, "gpu_vram_used");
        root._mangoGpuPower = root._payloadMetric(payload, "gpu_power");
        root._mangoGpuVoltage = root._payloadMetric(payload, "gpu_voltage");
        root._mangoRamUsedGb = root._payloadMetric(payload, "ram_used");
        root._mangoSwapUsedGb = root._payloadMetric(payload, "swap_used");
        root._mangoProcessMemoryGb = root._payloadMetric(payload, "process_rss");
        root._mangoGraphicsApi = String(payload?.graphicsApi ?? "").trim();
        root._mangoWineProton = String(payload?.wineProton ?? "").trim();
        root._mangoHudVersion = String(payload?.mangoHudVersion ?? "").trim();
        root._mangoCpuName = String(payload?.cpuName ?? "").trim();
        root._mangoGpuName = String(payload?.gpuName ?? "").trim();
        root._mangoGpuDriver = String(payload?.gpuDriver ?? "").trim();

        const sampleId = String(payload?.sampleId ?? "");
        if (sampleId === "" || sampleId !== root._lastSampleId) {
            const nextFps = root.fpsHistory.slice(-(root.historyLength - 1));
            nextFps.push(fps);
            const nextFt = root.frametimeHistory.slice(-(root.historyLength - 1));
            nextFt.push(frametime);
            root.fpsHistory = nextFps;
            root.frametimeHistory = nextFt;
            if (sampleId !== "") root._lastSampleId = sampleId;
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: root._consumers > 0
        onTriggered: if (!activeWinProc.running) activeWinProc.running = true
    }

    Connections {
        target: typeof Hyprland !== "undefined" ? Hyprland : null
        enabled: root._consumers > 0
        function onFocusedMonitorChanged(): void { if (!activeWinProc.running) activeWinProc.running = true; }
    }

    Process {
        id: activeWinProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: root._consumeActiveWindow(text)
        }
    }

    Process {
        id: probeToolsProc
        command: [
            "bash", "-c",
            "mh=$(command -v mangohud >/dev/null 2>&1 && echo 1 || echo 0); " +
            "ac=$([ -x \"$1\" ] && echo 1 || echo 0); " +
            "printf '%s\\t%s\\n' \"$mh\" \"$ac\"",
            "_", root.accelPath
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim().split("\t");
                root.mangoHudInstalled = p[0] === "1";
                root.hasAccel = p[1] === "1";
                if (root.hasAccel && root._consumers > 0 && root.gamePid > 0 && !telemetryProcess.running) {
                    telemetryProcess.running = true;
                }
            }
        }
    }

    Process {
        id: rigInfoProcess
        command: [
            "bash", "-c",
            "cpu_model=$(awk -F: '/^model name/{gsub(/^[[:space:]]+/, \"\", $2); print $2; exit}' /proc/cpuinfo); " +
            "cpu_cores=$(getconf _NPROCESSORS_ONLN 2>/dev/null || printf '0'); " +
            "ram_kb=$(awk '/^MemTotal:/{print $2; exit}' /proc/meminfo); " +
            "kernel=$(uname -r); " +
            "gpu_name=''; gpu_driver=''; gpu_vram_mb=''; " +
            "if command -v nvidia-smi >/dev/null 2>&1; then " +
            "  gpu_row=$(nvidia-smi --query-gpu=name,driver_version,memory.total --format=csv,noheader,nounits 2>/dev/null | awk 'NR == 1 {print; exit}'); " +
            "  IFS=',' read -r gpu_name gpu_driver gpu_vram_mb <<< \"$gpu_row\"; " +
            "fi; " +
            "printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' \"$cpu_model\" \"$cpu_cores\" \"$gpu_name\" \"$gpu_driver\" \"$gpu_vram_mb\" \"$ram_kb\" \"$kernel\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n")[0] || "";
                if (!line) return;
                const f = line.split("\t").map(s => s.trim());
                root._rigCpuName = f[0] ?? "";
                root._rigCpuCores = Number(f[1] ?? 0);
                root._rigGpuName = f[2] ?? "";
                root._rigGpuDriver = f[3] ?? "";
                const vramMb = Number(f[4] ?? -1);
                const ramKb = Number(f[5] ?? -1);
                root._rigVramTotalGb = vramMb > 0 ? vramMb / 1024 : -1;
                root._rigRamTotalGb = ramKb > 0 ? ramKb / (1024 * 1024) : -1;
                root._rigKernelVersion = f[6] ?? "";
            }
        }
    }

    Process {
        id: telemetryProcess
        command: {
            const home = Quickshell.env("HOME") || "";
            const args = [
                root.accelPath, "game-performance-monitor",
                "--pid", String(root.gamePid),
                "--target-key", root._gameTargetKey,
                "--target-app-id", root.gameAppId,
                "--target-name", root.gameName,
                "--watch",
                "--interval-ms", "500",
                "--log-dir", root.mangoHudLogDirectory,
                "--log-dir", home,
                "--allow-directory-fallback"
            ];
            if (root._allowDirectoryTitleMatch) args.push("--allow-title-match");
            return args;
        }
        stdout: SplitParser { onRead: line => root._consumeTelemetry(line) }
        onRunningChanged: {
            if (running) telemetryWatchdog.restart();
            else telemetryWatchdog.stop();
        }
        onExited: {
            if (root._consumers > 0 && root.gamePid > 0 && root.hasAccel) {
                root.telemetryAvailable = false;
                telemetryRestartTimer.restart();
            }
        }
    }

    Timer {
        id: telemetryWatchdog
        interval: 3500
        onTriggered: {
            root.telemetryAvailable = false;
            root._restartTelemetryMonitor();
        }
    }

    Timer {
        id: telemetryRestartTimer
        interval: 600
        onTriggered: {
            if (root._consumers > 0 && root.gamePid > 0 && root.hasAccel && !telemetryProcess.running) {
                telemetryProcess.running = true;
            }
        }
    }
}
