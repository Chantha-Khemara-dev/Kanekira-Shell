pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var _holders: []
    readonly property bool active: root._holders.length > 0

    property real cpuUsage: 0
    property list<real> cpuCoreUsage: []
    property real cpuFrequencyMhz: -1
    property int cpuTemp: 0
    property real memoryTotal: 0
    property real memoryFree: 0
    readonly property real memoryUsed: Math.max(0, root.memoryTotal - root.memoryFree)
    readonly property real memoryUsedPercentage: root.memoryTotal > 0 ? root.memoryUsed / root.memoryTotal : 0
    property real swapTotal: 0
    property real swapFree: 0
    readonly property real swapUsed: Math.max(0, root.swapTotal - root.swapFree)
    readonly property real swapUsedPercentage: root.swapTotal > 0 ? root.swapUsed / root.swapTotal : 0

    property real gpuUsage: 0
    property real gpuMemoryUsedGb: -1
    property real gpuMemoryTotalGb: -1
    property real gpuPower: -1
    property real gpuCoreClockMhz: -1
    property real gpuMemoryClockMhz: -1
    property int gpuTemp: 0

    property real diskTotal: 1
    property real diskUsed: 0
    readonly property real diskUsedPercentage: root.diskTotal > 0 ? root.diskUsed / root.diskTotal : 0

    readonly property int tempWarningThreshold: 80
    readonly property int historyLength: 60

    property list<real> cpuUsageHistory: []
    property list<real> gpuUsageHistory: []
    property list<real> memoryUsageHistory: []
    property list<real> swapUsageHistory: []

    property string maxAvailableCpuString: "100%"
    readonly property string maxAvailableGpuString: "100%"
    readonly property string maxAvailableMemoryString: root.kbToGbString(root.memoryTotal)
    readonly property string maxAvailableSwapString: root.kbToGbString(root.swapTotal)

    property var _prevCpu: null
    property var _prevCores: ({})
    property string _cpuTempPath: ""
    property bool _hasNvidia: false
    property bool _probed: false

    function kbToGbString(kb: real): string {
        return (kb / (1024 * 1024)).toFixed(1) + " GB";
    }

    function acquire(holder: var): void {
        if (!holder || root._holders.includes(holder)) return;
        const wasEmpty = root._holders.length === 0;
        root._holders = root._holders.concat([holder]);
        if (wasEmpty) {
            if (!root._probed) {
                root._probed = true;
                probeProc.running = true;
            }
            root.poll();
        }
    }

    function release(holder: var): void {
        root._holders = root._holders.filter(h => h !== holder && h !== null && h !== undefined);
    }

    function _pushHistory(arr: list<real>, val: real): list<real> {
        const next = arr.slice(-(root.historyLength - 1));
        next.push(Math.max(0, Math.min(1, isFinite(val) ? val : 0)));
        return next;
    }

    function poll(): void {
        statFile.reload();
        memFile.reload();
        freqFile.reload();
        if (root._cpuTempPath !== "") cpuTempFile.reload();
        if (root._hasNvidia && !nvidiaProc.running) nvidiaProc.running = true;
        if (!diskProc.running) diskProc.running = true;
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: root.poll()
    }

    Process {
        id: probeProc
        command: [
            "bash", "-c",
            "nvidia=$(command -v nvidia-smi >/dev/null 2>&1 && echo 1 || echo 0); " +
            "tpath=''; " +
            "for h in /sys/class/hwmon/hwmon*; do " +
            "  n=$(cat \"$h/name\" 2>/dev/null); " +
            "  case \"$n\" in coretemp|k10temp|zenpower|cpu_thermal|x86_pkg_temp|acpitz) " +
            "    for t in \"$h\"/temp*_input; do [ -r \"$t\" ] && { tpath=\"$t\"; break 2; }; done ;; " +
            "  esac; " +
            "done; " +
            "if [ -z \"$tpath\" ]; then " +
            "  for z in /sys/class/thermal/thermal_zone*/temp; do [ -r \"$z\" ] && { tpath=\"$z\"; break; }; done; " +
            "fi; " +
            "cores=$(nproc 2>/dev/null || echo 0); " +
            "printf '%s\\t%s\\t%s\\n' \"$nvidia\" \"$tpath\" \"$cores\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.trim().split("\t");
                root._hasNvidia = parts[0] === "1";
                root._cpuTempPath = parts[1] || "";
                const cores = parseInt(parts[2] || "0");
                if (cores > 0) root.maxAvailableCpuString = cores + " cores";
                if (root._cpuTempPath !== "") cpuTempFile.reload();
                if (root._hasNvidia && root.active && !nvidiaProc.running) nvidiaProc.running = true;
            }
        }
    }

    FileView {
        id: statFile
        path: "/proc/stat"
        printErrors: false
        onLoaded: {
            const lines = (typeof text === "function" ? text() : text).split("\n");
            const coreLoads = [];
            for (const line of lines) {
                const m = /^(cpu\d*)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)\s+(\d+)/.exec(line);
                if (!m) continue;
                const name = m[1];
                const user = Number(m[2]);
                const nice = Number(m[3]);
                const sys = Number(m[4]);
                const idle = Number(m[5]);
                const iowait = Number(m[6]);
                const irq = Number(m[7]);
                const softirq = Number(m[8]);
                const total = user + nice + sys + idle + iowait + irq + softirq;
                const idleTotal = idle + iowait;

                if (name === "cpu") {
                    if (root._prevCpu && total > root._prevCpu.total) {
                        const dt = total - root._prevCpu.total;
                        const di = idleTotal - root._prevCpu.idle;
                        root.cpuUsage = Math.max(0, Math.min(1, (dt - di) / dt));
                    }
                    root._prevCpu = { total: total, idle: idleTotal };
                } else {
                    const prev = root._prevCores[name];
                    let load = 0;
                    if (prev && total > prev.total) {
                        const dt = total - prev.total;
                        const di = idleTotal - prev.idle;
                        load = Math.max(0, Math.min(1, (dt - di) / dt));
                    }
                    root._prevCores[name] = { total: total, idle: idleTotal };
                    coreLoads.push(load);
                }
            }
            if (coreLoads.length > 0) root.cpuCoreUsage = coreLoads;
            root.cpuUsageHistory = root._pushHistory(root.cpuUsageHistory, root.cpuUsage);
        }
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        printErrors: false
        onLoaded: {
            const txt = typeof text === "function" ? text() : text;
            const totalM = /^MemTotal:\s+(\d+)/m.exec(txt);
            const availM = /^MemAvailable:\s+(\d+)/m.exec(txt);
            const swapTM = /^SwapTotal:\s+(\d+)/m.exec(txt);
            const swapFM = /^SwapFree:\s+(\d+)/m.exec(txt);
            if (totalM) root.memoryTotal = Number(totalM[1]);
            if (availM) root.memoryFree = Number(availM[1]);
            if (swapTM) root.swapTotal = Number(swapTM[1]);
            if (swapFM) root.swapFree = Number(swapFM[1]);
            root.memoryUsageHistory = root._pushHistory(root.memoryUsageHistory, root.memoryUsedPercentage);
            root.swapUsageHistory = root._pushHistory(root.swapUsageHistory, root.swapUsedPercentage);
        }
    }

    FileView {
        id: freqFile
        path: "/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq"
        printErrors: false
        onLoaded: {
            const khz = parseFloat(((typeof text === "function" ? text() : text) || "").trim());
            if (!isNaN(khz) && khz > 0) root.cpuFrequencyMhz = khz / 1000;
        }
    }

    FileView {
        id: cpuTempFile
        path: root._cpuTempPath
        printErrors: false
        onLoaded: {
            const raw = parseFloat(((typeof text === "function" ? text() : text) || "").trim());
            if (!isNaN(raw) && raw > 0) root.cpuTemp = Math.round(raw > 1000 ? raw / 1000 : raw);
        }
    }

    Process {
        id: nvidiaProc
        command: [
            "timeout", "2", "nvidia-smi",
            "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw,clocks.gr,clocks.mem",
            "--format=csv,noheader,nounits"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const line = text.trim().split("\n")[0] || "";
                const parts = line.split(",").map(s => s.trim());
                if (parts.length < 4) return;
                const u = parseFloat(parts[0]);
                const t = parseFloat(parts[1]);
                const mUsed = parseFloat(parts[2]);
                const mTot = parseFloat(parts[3]);
                const pwr = parseFloat(parts[4]);
                const gr = parseFloat(parts[5]);
                const mem = parseFloat(parts[6]);
                if (!isNaN(u)) root.gpuUsage = Math.max(0, Math.min(1, u / 100));
                if (!isNaN(t)) root.gpuTemp = Math.round(t);
                if (!isNaN(mUsed)) root.gpuMemoryUsedGb = mUsed / 1024;
                if (!isNaN(mTot)) root.gpuMemoryTotalGb = mTot / 1024;
                if (!isNaN(pwr)) root.gpuPower = pwr;
                if (!isNaN(gr)) root.gpuCoreClockMhz = gr;
                if (!isNaN(mem)) root.gpuMemoryClockMhz = mem;
                root.gpuUsageHistory = root._pushHistory(root.gpuUsageHistory, root.gpuUsage);
            }
        }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", "--output=size,used", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length < 2) return;
                const parts = lines[lines.length - 1].trim().split(/\s+/);
                const tot = parseFloat(parts[0]);
                const used = parseFloat(parts[1]);
                if (!isNaN(tot) && tot > 0) root.diskTotal = tot;
                if (!isNaN(used) && used >= 0) root.diskUsed = used;
            }
        }
    }
}
