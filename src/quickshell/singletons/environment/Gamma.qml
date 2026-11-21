pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    signal settingsChanged()

    readonly property string compositor: Compositor.name

    property var defaultDisplaySettings: ({ "monitors": {} })
    property var pendingTargets: ({})
    property var appliedStates: ({})
    property var currentJob: null
    property bool isBusy: false
    property bool initialSettingsApplied: false

    function getCoordinates() {
        let lat = 0;
        let lon = 0;
        if (typeof Location !== "undefined") {
            if (Location.latitude !== undefined && Location.latitude !== 0) lat = Number(Location.latitude);
            if (Location.longitude !== undefined && Location.longitude !== 0) lon = Number(Location.longitude);
            if (lat === 0 && lon === 0 && Location.locationData) {
                if (Location.locationData.latitude !== undefined) lat = Number(Location.locationData.latitude);
                if (Location.locationData.longitude !== undefined) lon = Number(Location.locationData.longitude);
            }
        }
        if (lat === 0 && lon === 0) {
            let genSet = typeof Config !== "undefined" ? Config.getSetting("general", {}) : {};
            let loc = genSet.location || {};
            if (loc.latitude !== undefined) lat = Number(loc.latitude);
            if (loc.longitude !== undefined) lon = Number(loc.longitude);
        }
        return { "lat": lat, "lon": lon };
    }

    function getSavedTemperature(monName) {
        if (typeof Config === "undefined") return 50;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return 50;
        if (monName && ds.monitors && ds.monitors[monName] && ds.monitors[monName].temperature !== undefined) {
            return ds.monitors[monName].temperature;
        }
        if (ds.temperature !== undefined) {
            return ds.temperature;
        }
        if (ds.monitors) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let m = ds.monitors[keys[i]];
                if (m && m.temperature !== undefined) {
                    return m.temperature;
                }
            }
        }
        return 50;
    }

    function getSavedAuto(monName) {
        if (typeof Config === "undefined") return false;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return false;
        if (monName && ds.monitors && ds.monitors[monName] && ds.monitors[monName].auto !== undefined) {
            return ds.monitors[monName].auto;
        }
        if (ds.auto !== undefined) {
            return ds.auto;
        }
        if (ds.monitors) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let m = ds.monitors[keys[i]];
                if (m && m.auto !== undefined) {
                    return m.auto;
                }
            }
        }
        return false;
    }

    function getSavedCustomSchedule(monName) {
        if (typeof Config === "undefined") return false;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return false;
        if (monName && ds.monitors && ds.monitors[monName] && ds.monitors[monName].customSchedule !== undefined) {
            return !!ds.monitors[monName].customSchedule;
        }
        if (ds.customSchedule !== undefined) {
            return !!ds.customSchedule;
        }
        if (ds.monitors) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let m = ds.monitors[keys[i]];
                if (m && m.customSchedule !== undefined) {
                    return !!m.customSchedule;
                }
            }
        }
        return false;
    }

    function getSavedCustomTimes(monName) {
        let dayHour = 6;
        let nightHour = 19;
        if (typeof Config !== "undefined") {
            let ds = Config.getSetting("display", defaultDisplaySettings);
            let source = null;
            if (ds) {
                if (monName && ds.monitors && ds.monitors[monName]
                    && (ds.monitors[monName].customEndHour !== undefined || ds.monitors[monName].customStartHour !== undefined)) {
                    source = ds.monitors[monName];
                } else if (ds.customEndHour !== undefined || ds.customStartHour !== undefined) {
                    source = ds;
                } else if (ds.monitors) {
                    let keys = Object.keys(ds.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        let m = ds.monitors[keys[i]];
                        if (m && (m.customEndHour !== undefined || m.customStartHour !== undefined)) { source = m; break; }
                    }
                }
            }
            if (source) {
                if (source.customEndHour !== undefined) {
                    let h = Number(source.customEndHour);
                    if (!isNaN(h)) dayHour = Math.max(0, Math.min(23, Math.round(h)));
                }
                if (source.customStartHour !== undefined) {
                    let h = Number(source.customStartHour);
                    if (!isNaN(h)) nightHour = Math.max(0, Math.min(23, Math.round(h)));
                }
            }
        }
        let pad = function(n) { return (n < 10 ? "0" : "") + n; };
        return {
            day: pad(dayHour) + ":00",
            night: pad(nightHour) + ":00"
        };
    }

    function getSavedCustomHours(monName) {
        let t = getSavedCustomTimes(monName);
        let s = parseInt((t.night || "19:00").split(":")[0], 10);
        let e = parseInt((t.day || "06:00").split(":")[0], 10);
        return { start: isNaN(s) ? 19 : s, end: isNaN(e) ? 6 : e };
    }

    function kelvinFromTemp(temp) {
        let t = (temp !== undefined && temp !== null) ? Number(temp) : 50;
        if (t >= 1000) {
            return Math.min(Math.max(Math.round(t), 1000), 10000);
        }
        return Math.round(6500 - (t / 100) * (6500 - 2500));
    }

    function scheduleNext() {
        if (isBusy || runnerProcess.running || retryTimer.running) return;

        let keys = Object.keys(pendingTargets);
        if (keys.length === 0) return;

        let scriptPath = (typeof Caching !== "undefined" && Caching.serpantinumDir)
            ? Caching.serpantinumDir + "/scripts/gamma.sh"
            : "";

        if (!scriptPath) {
            let resolved = Qt.resolvedUrl("../../scripts/gamma.sh").toString();
            if (resolved.indexOf("file://") === 0) {
                resolved = resolved.substring(7);
            }
            scriptPath = resolved;
        }

        if (!scriptPath) {
            retryTimer.interval = 100;
            retryTimer.restart();
            return;
        }

        let key = keys[0];
        let target = pendingTargets[key];
        delete pendingTargets[key];

        currentJob = target;
        isBusy = true;

        let cmd = ["bash", scriptPath];
        if (target.enabled) {
            let kelvin = kelvinFromTemp(target.temp);
            let coords = getCoordinates();
            if (target.autoMode && target.customSchedule) {
                cmd.push("set", kelvin.toString(), target.monName, "custom",
                    coords.lat.toString(), coords.lon.toString(),
                    target.customDay || "06:00", target.customNight || "19:00");
            } else {
                let modeStr = target.autoMode ? "auto" : "manual";
                cmd.push("set", kelvin.toString(), target.monName, modeStr, coords.lat.toString(), coords.lon.toString());
            }
        } else {
            cmd.push("reset", target.monName);
        }

        runnerProcess.command = cmd;
        runnerProcess.running = true;
    }

    function onJobFinished(exitCode) {
        isBusy = false;
        if (!currentJob) {
            scheduleNext();
            return;
        }

        let finishedJob = currentJob;
        let key = finishedJob.monName || "global";

        if (exitCode !== 0) {
            if (finishedJob.retries > 0) {
                finishedJob.retries -= 1;
                currentJob = null;
                if (!pendingTargets[key]) {
                    pendingTargets[key] = finishedJob;
                }
                retryTimer.interval = 200;
                retryTimer.restart();
                return;
            } else {
                delete appliedStates[key];
            }
        }

        currentJob = null;
        scheduleNext();
    }

    Process {
        id: runnerProcess
        running: false
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: function(exitCode) {
            root.onJobFinished(exitCode);
        }
    }

    Timer {
        id: retryTimer
        interval: 200
        repeat: false
        onTriggered: root.scheduleNext()
    }

    function isConnected(monName) {
        if (!monName || typeof Quickshell === "undefined" || !Quickshell.screens || Quickshell.screens.length === 0) return true;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i] && Quickshell.screens[i].name === monName) return true;
        }
        return false;
    }

    function apply(monName, enabled, temp, autoMode) {
        if (!isConnected(monName)) return;
        let key = monName || "global";
        let normEn = !!enabled;
        let normAu = !!autoMode;
        let normTemp = ((temp !== undefined && temp !== null) ? Number(temp) : getSavedTemperature(monName));
        let normCustom = normAu ? getSavedCustomSchedule(monName) : false;
        let customTimes = normCustom ? getSavedCustomTimes(monName) : null;
        let customDay = customTimes ? customTimes.day : "";
        let customNight = customTimes ? customTimes.night : "";

        let prev = appliedStates[key];
        if (prev && prev.enabled === normEn && prev.temp === normTemp && prev.autoMode === normAu
            && prev.customSchedule === normCustom && prev.customDay === customDay && prev.customNight === customNight) {
            return;
        }

        appliedStates[key] = {
            "enabled": normEn,
            "temp": normTemp,
            "autoMode": normAu,
            "customSchedule": normCustom,
            "customDay": customDay,
            "customNight": customNight
        };

        pendingTargets[key] = {
            "monName": monName || "",
            "enabled": normEn,
            "temp": normTemp,
            "autoMode": normAu,
            "customSchedule": normCustom,
            "customDay": customDay,
            "customNight": customNight,
            "retries": 3
        };
        scheduleNext();
    }

    function applyForMonitor(monName) {
        if (!monName) return;
        let ds = typeof Config !== "undefined" ? Config.getSetting("display", defaultDisplaySettings) : defaultDisplaySettings;
        let mSet = (ds && ds.monitors && ds.monitors[monName]) ? ds.monitors[monName] : {};
        let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
        let isAu = mSet.auto !== undefined ? mSet.auto : false;
        let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(monName);
        apply(monName, isEn, temp, isAu);
    }

    function setEnabled(monName, enabled) {
        if (typeof enabled === "undefined" && typeof monName === "boolean") {
            enabled = monName;
            monName = "";
        }
        if (!monName) {
            let temp = getSavedTemperature("");
            let autoMode = getSavedAuto("");
            // Enabling from the quick toggle means "warm right now", so it wins over the schedule.
            // Disabling keeps the schedule setting untouched.
            let forceManual = !!enabled;
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.enabled = enabled;
                if (forceManual) current.auto = false;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].enabled = enabled;
                        if (forceManual) current.monitors[keys[i]].auto = false;
                        let mTemp = current.monitors[keys[i]].temperature !== undefined ? current.monitors[keys[i]].temperature : temp;
                        let mAuto = current.monitors[keys[i]].auto !== undefined ? current.monitors[keys[i]].auto : autoMode;
                        apply(keys[i], enabled, mTemp, mAuto);
                    }
                }
                Config.setSetting("display", current);
            }
            apply("", enabled, temp, forceManual ? false : autoMode);
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "enabled", enabled);
    }

    function setAuto(monName, autoMode) {
        if (typeof autoMode === "undefined" && typeof monName === "boolean") {
            autoMode = monName;
            monName = "";
        }
        if (!monName) {
            let temp = getSavedTemperature("");
            let anyEnabled = isAnyEnabled();
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.auto = autoMode;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].auto = autoMode;
                        let mEn = current.monitors[keys[i]].enabled !== undefined ? current.monitors[keys[i]].enabled : anyEnabled;
                        let mTemp = current.monitors[keys[i]].temperature !== undefined ? current.monitors[keys[i]].temperature : temp;
                        apply(keys[i], mEn, mTemp, autoMode);
                    }
                }
                Config.setSetting("display", current);
            }
            apply("", anyEnabled, temp, autoMode);
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "auto", autoMode);
    }

    function setCustomSchedule(monName, enabled) {
        if (typeof enabled === "undefined" && typeof monName === "boolean") {
            enabled = monName;
            monName = "";
        }
        if (!monName) {
            let temp = getSavedTemperature("");
            let autoMode = getSavedAuto("");
            let anyEnabled = isAnyEnabled();
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.customSchedule = !!enabled;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].customSchedule = !!enabled;
                        let mEn = current.monitors[keys[i]].enabled !== undefined ? current.monitors[keys[i]].enabled : anyEnabled;
                        let mTemp = current.monitors[keys[i]].temperature !== undefined ? current.monitors[keys[i]].temperature : temp;
                        let mAuto = current.monitors[keys[i]].auto !== undefined ? current.monitors[keys[i]].auto : autoMode;
                        apply(keys[i], mEn, mTemp, mAuto);
                    }
                }
                Config.setSetting("display", current);
            }
            apply("", anyEnabled, temp, autoMode);
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "customSchedule", !!enabled);
    }

    function setCustomTimes(monName, startHour, endHour) {
        let s = Math.round(Number(startHour));
        let e = Math.round(Number(endHour));
        if (isNaN(s) || isNaN(e)) return;
        s = Math.max(0, Math.min(23, s));
        e = Math.max(0, Math.min(23, e));
        if (typeof Config === "undefined") return;
        let current = Config.getSetting("display", defaultDisplaySettings);
        if (!current.monitors) current.monitors = {};

        if (!monName) {
            let changed = current.customStartHour !== s || current.customEndHour !== e;
            current.customStartHour = s;
            current.customEndHour = e;
            let anyEnabled = isAnyEnabled();
            let autoMode = getSavedAuto("");
            let temp = getSavedTemperature("");
            let keys = Object.keys(current.monitors);
            for (let i = 0; i < keys.length; i++) {
                current.monitors[keys[i]].customStartHour = s;
                current.monitors[keys[i]].customEndHour = e;
                let mEn = current.monitors[keys[i]].enabled !== undefined ? current.monitors[keys[i]].enabled : anyEnabled;
                let mTemp = current.monitors[keys[i]].temperature !== undefined ? current.monitors[keys[i]].temperature : temp;
                let mAuto = current.monitors[keys[i]].auto !== undefined ? current.monitors[keys[i]].auto : autoMode;
                apply(keys[i], mEn, mTemp, mAuto);
            }
            Config.setSetting("display", current);
            apply("", anyEnabled, temp, autoMode);
            if (changed) root.settingsChanged();
            return;
        }

        if (!current.monitors[monName]) current.monitors[monName] = {};
        if (current.monitors[monName]["customStartHour"] === s && current.monitors[monName]["customEndHour"] === e) return;

        current.monitors[monName]["customStartHour"] = s;
        current.monitors[monName]["customEndHour"] = e;
        Config.setSetting("display", current);

        let mSet = current.monitors[monName];
        let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
        let isAu = mSet.auto !== undefined ? mSet.auto : false;
        let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(monName);
        apply(monName, isEn, temp, isAu);
        root.settingsChanged();
    }

    function setTemperature(monName, temp) {
        if (typeof temp === "undefined" && (typeof monName === "number" || typeof monName === "string")) {
            temp = monName;
            monName = "";
        }
        let numTemp = Number(temp);
        if (!monName) {
            let autoMode = getSavedAuto("");
            let anyEnabled = isAnyEnabled();
            if (typeof Config !== "undefined") {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.temperature = numTemp;
                if (current.monitors) {
                    let keys = Object.keys(current.monitors);
                    for (let i = 0; i < keys.length; i++) {
                        current.monitors[keys[i]].temperature = numTemp;
                        let mEn = current.monitors[keys[i]].enabled !== undefined ? current.monitors[keys[i]].enabled : anyEnabled;
                        let mAuto = current.monitors[keys[i]].auto !== undefined ? current.monitors[keys[i]].auto : autoMode;
                        apply(keys[i], mEn, numTemp, mAuto);
                    }
                }
                Config.setSetting("display", current);
            }
            apply("", anyEnabled, numTemp, autoMode);
            root.settingsChanged();
            return;
        }
        updateMonitorSetting(monName, "temperature", numTemp);
    }

    function reset(monName) {
        let key = monName || "global";
        let prev = appliedStates[key];
        if (prev && !prev.enabled) {
            return;
        }
        let temp = getSavedTemperature(monName);
        appliedStates[key] = {
            "enabled": false,
            "temp": temp,
            "autoMode": false,
            "customSchedule": false,
            "customDay": "",
            "customNight": ""
        };
        pendingTargets[key] = {
            "monName": monName || "",
            "enabled": false,
            "temp": temp,
            "autoMode": false,
            "retries": 3
        };
        scheduleNext();
        root.settingsChanged();
    }

    function isAnyEnabled() {
        if (typeof Config === "undefined") return false;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (ds && ds.enabled) return true;
        if (!ds || !ds.monitors) return false;
        let keys = Object.keys(ds.monitors);
        for (let i = 0; i < keys.length; i++) {
            let m = ds.monitors[keys[i]];
            if (m && m.enabled) return true;
        }
        return false;
    }

    function updateMonitorSetting(monName, key, value) {
        if (!monName || typeof Config === "undefined") return;
        let current = Config.getSetting("display", defaultDisplaySettings);
        if (!current.monitors) current.monitors = {};
        if (!current.monitors[monName]) current.monitors[monName] = {};

        if (current.monitors[monName][key] === value) return;

        current.monitors[monName][key] = value;
        if (key === "enabled" && current.monitors) {
            // keep the global flag in sync: any monitor on => global on
            let any = false;
            let keys = Object.keys(current.monitors);
            for (let i = 0; i < keys.length; i++) {
                if (current.monitors[keys[i]].enabled) { any = true; break; }
            }
            current.enabled = any;
        }
        Config.setSetting("display", current);

        let mSet = current.monitors[monName];
        let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
        let isAu = mSet.auto !== undefined ? mSet.auto : false;
        let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(monName);

        apply(monName, isEn, temp, isAu);
        root.settingsChanged();
    }

    function applyAll() {
        if (typeof Config === "undefined") return;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds) return;

        if (ds.monitors && Object.keys(ds.monitors).length > 0) {
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                let mName = keys[i];
                let mSet = ds.monitors[mName];
                if (mSet) {
                    let isEn = mSet.enabled !== undefined ? mSet.enabled : false;
                    let isAu = mSet.auto !== undefined ? mSet.auto : false;
                    let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(mName);
                    let prev = appliedStates[mName];

                    if (isEn || (prev && prev.enabled)) {
                        apply(mName, isEn, temp, isAu);
                    }
                }
            }
        } else if (ds.enabled !== undefined) {
            let temp = ds.temperature !== undefined ? ds.temperature : getSavedTemperature("");
            let autoMode = ds.auto !== undefined ? ds.auto : false;
            apply("", ds.enabled, temp, autoMode);
        }
        root.settingsChanged();
    }

    function ensureInitialApply() {
        if (typeof Config === "undefined") return;
        let ds = Config.getSetting("display", null);
        if (!ds) return;
        if ((!ds.monitors || Object.keys(ds.monitors).length === 0) && ds.enabled === undefined) return;
        // Repair a stale global flag so the UI matches the per-monitor truth
        if (ds.monitors && Object.keys(ds.monitors).length > 0) {
            let any = false;
            let keys = Object.keys(ds.monitors);
            for (let i = 0; i < keys.length; i++) {
                if (ds.monitors[keys[i]] && ds.monitors[keys[i]].enabled) { any = true; break; }
            }
            if (ds.enabled !== any) {
                let current = Config.getSetting("display", defaultDisplaySettings);
                current.enabled = any;
                Config.setSetting("display", current);
            }
        }
        root.initialSettingsApplied = true;
        root.applyAll();
    }

    function applyAllAutoOnly() {
        if (typeof Config === "undefined") return;
        let ds = Config.getSetting("display", defaultDisplaySettings);
        if (!ds || !ds.monitors) return;
        let keys = Object.keys(ds.monitors);
        for (let i = 0; i < keys.length; i++) {
            let mName = keys[i];
            let mSet = ds.monitors[mName];
            if (mSet && mSet.enabled && mSet.auto) {
                if (getSavedCustomSchedule(mName)) continue; // custom schedule does not depend on location
                let temp = mSet.temperature !== undefined ? mSet.temperature : getSavedTemperature(mName);
                let prev = appliedStates[mName];
                if (prev) delete appliedStates[mName];
                apply(mName, true, temp, true);
            }
        }
    }

    Timer {
        id: locationDebounce
        interval: 5 * 60 * 1000
        repeat: false
        onTriggered: root.applyAllAutoOnly()
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsLoaded() {
            root.ensureInitialApply();
        }
    }

    Connections {
        target: typeof Location !== "undefined" ? Location : null
        ignoreUnknownSignals: true
        function onLocationUpdated() {
            locationDebounce.restart();
        }
    }

    Connections {
        target: typeof Quickshell !== "undefined" ? Quickshell : null
        ignoreUnknownSignals: true
        function onScreensChanged() {
            root.appliedStates = ({});
            root.applyAll();
        }
    }

    Component.onCompleted: {
        root.ensureInitialApply();
    }
}
