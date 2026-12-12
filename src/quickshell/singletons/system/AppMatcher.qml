pragma Singleton
import QtQuick
import Quickshell
import "AppMatcherInternal.js" as Internal

Item {
    id: root

    signal indexChanged()

    readonly property var wrapperExecs: ["env", "sh", "bash", "zsh", "fish", "flatpak", "snap", "gtk-launch", "xdg-open", "gio", "systemd-run", "uwsm", "uwsm-app", "nix", "nix-shell", "java", "python", "python3", "wine", "electron", "dex", "sudo", "pkexec", "quickshell", "qs", "qml", "qml6", "qmlscene", "run.sh", "start.sh", "launch.sh"]

    readonly property var genericRuntimeClasses: ["quickshell", "org.quickshell", "qs", "qml", "qml6", "qmlscene", "python", "python3", "java", "electron", "wine", "sh", "bash", "zsh", "fish", "env", "run.sh", "start.sh", "launch.sh"]

    function canonicalId(id) {
        if (!id) return "";
        let s = String(id).toLowerCase().trim();
        while (s.endsWith(".desktop")) {
            s = s.slice(0, -8);
        }
        return s;
    }

    function normalizeKey(value) {
        return value ? String(value).toLowerCase().trim() : "";
    }

    function isGenericRuntime(value) {
        let k = normalizeKey(value);
        let c = canonicalId(k);
        return (k !== "" && genericRuntimeClasses.indexOf(k) !== -1)
            || (c !== "" && genericRuntimeClasses.indexOf(c) !== -1);
    }

    function _isSubAppCommand(entry, cid, base) {
        let sc = normalizeKey(entry.startupClass);
        if (sc !== "" && sc !== base && sc !== cid) {
            return true;
        }
        let cmds = entry.command || [];
        if (cid !== base) {
            for (let j = 1; j < cmds.length; j++) {
                let arg = String(cmds[j] || "").trim();
                if (arg === "-e" || arg === "--command" || arg === "--bulk-rename"
                    || arg === "--server" || arg === "--base" || arg === "--calc"
                    || arg === "--writer" || arg === "--draw" || arg === "--impress"
                    || arg === "--math" || arg === "-T"
                    || arg.startsWith("--app=") || arg.startsWith("--app-id=")) {
                    return true;
                }
            }
        }
        return false;
    }

    function _put(map, key, id) {
        if (key && map[key] === undefined) map[key] = id;
    }

    function rebuild() {
        let entries = (typeof DesktopEntries !== "undefined" && DesktopEntries.applications && DesktopEntries.applications.values)
            ? DesktopEntries.applications.values : [];
        let byId = {};
        let idKeys = {};
        let classKeys = {};
        let execKeys = {};
        let execScore = {};
        let tailKeys = {};
        let nameKeys = {};

        for (let i = 0; i < entries.length; i++) {
            let e = entries[i];
            if (!e || !e.id || e.noDisplay) continue;
            let cid = canonicalId(e.id);
            if (byId[cid] === undefined) byId[cid] = e;
            _put(idKeys, cid, cid);

            let cls = normalizeKey(e.startupClass);
            if (cls !== "" && genericRuntimeClasses.indexOf(cls) === -1) {
                _put(classKeys, cls, cid);
            }

            let tail = cid.substring(cid.lastIndexOf(".") + 1);
            if (tail !== cid && tail.length >= 2 && !/^\d+$/.test(tail) && genericRuntimeClasses.indexOf(tail) === -1) {
                _put(tailKeys, tail, cid);
            }

            let cmd = (e.command && e.command.length > 0) ? String(e.command[0]) : "";
            let base = normalizeKey(cmd.substring(cmd.lastIndexOf("/") + 1));
            if (base !== "" && wrapperExecs.indexOf(base) === -1 && !_isSubAppCommand(e, cid, base)) {
                let score = (cid === base) ? 3
                    : ((tail === base || cid === base + "-browser" || cid === base + "-startcenter") ? 2 : 1);
                if (execScore[base] === undefined || score > execScore[base]) {
                    execScore[base] = score;
                    execKeys[base] = cid;
                }
            }

            _put(nameKeys, normalizeKey(e.name), cid);
        }

        Internal.setTables(byId, Object.assign({}, nameKeys, tailKeys, execKeys, classKeys, idKeys));
    }

    function resolve(appId) {
        let key = normalizeKey(appId);
        if (key === "") return "";
        if (Internal.isDirty()) rebuild();
        let cidKey = canonicalId(key);
        if (isGenericRuntime(key) || isGenericRuntime(cidKey)) {
            return cidKey;
        }
        let cached = Internal.getCached(key);
        if (cached !== undefined) return cached;

        let tail = cidKey.substring(cidKey.lastIndexOf(".") + 1);
        let id = Internal.lookupKey(key, cidKey, tail);
        if (id === undefined && typeof DesktopEntries !== "undefined" && typeof DesktopEntries.heuristicLookup === "function") {
            let found = DesktopEntries.heuristicLookup(String(appId));
            if (found && found.id) {
                let hCid = canonicalId(found.id);
                if (!isGenericRuntime(hCid)) {
                    id = hCid;
                }
            }
        }
        if (id === undefined) {
            id = cidKey;
        }
        let out = id !== undefined ? id : "";
        return Internal.setCached(key, out);
    }

    function resolveWindow(appId, title) {
        let cidKey = canonicalId(appId);
        if (cidKey === "org.quickshell" || cidKey === "quickshell") {
            let t = normalizeKey(title);
            if (t === "serpantinum settings" || t.startsWith("serpantinum ")) {
                return "serpantinum-settings";
            }
            if (t === "pirus" || t.startsWith("pirus ") || t.startsWith("pirus—") || t.startsWith("pirus —") || t.startsWith("pirus-")) {
                return "pirus";
            }
            return "org.quickshell";
        }
        return resolve(appId);
    }

    function entry(id) {
        if (Internal.isDirty()) rebuild();
        let cid = canonicalId(id);
        if (cid === "") return null;
        let ent = Internal.getEntry(cid);
        if (ent) return ent;
        // NoDisplay entries (e.g. satty.desktop) are absent from
        // DesktopEntries.applications, so the byId table misses them;
        // fall back to heuristicLookup (matches id / exec / name /
        // StartupWMClass). Only accept results that really are this app.
        if (typeof DesktopEntries !== "undefined" && typeof DesktopEntries.heuristicLookup === "function") {
            let found = null;
            try { found = DesktopEntries.heuristicLookup(String(id)); } catch (e) { found = null; }
            if (found && found.id) {
                let fCid = canonicalId(found.id);
                let fClass = normalizeKey(found.startupClass);
                if (fCid === cid || (fClass !== "" && fClass === cid)) return found;
            }
        }
        return null;
    }

    Component.onCompleted: {
        rebuild();
    }

    function iconSource(icon) {
        let ic = String(icon || "");
        if (ic === "") return "";
        if (ic.startsWith("file://") || ic.startsWith("image://") || ic.startsWith("http://") || ic.startsWith("https://")) return ic;
        if (ic.startsWith("/")) return "file://" + ic;
        return "image://icon/" + ic.replace(/\.(png|svg|xpm|ico)$/i, "");
    }

    property var missingIconCache: ({})

    function iconMissing(source) {
        let src = String(source || "");
        if (!src.startsWith("image://icon/") || src.indexOf("?") !== -1) return false;
        let name = src.substring(13);
        if (root.missingIconCache[name] === undefined) root.missingIconCache[name] = Quickshell.iconPath(name, true) === "";
        return root.missingIconCache[name];
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined") ? DesktopEntries : null
        function onApplicationsChanged() {
            Internal.markDirty();
            root.indexChanged();
        }
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined" && DesktopEntries.applications) ? DesktopEntries.applications : null
        function onValuesChanged() {
            Internal.markDirty();
            root.indexChanged();
        }
    }
}
