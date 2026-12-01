import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower

PanelWindow {
    id: root
    screen: resolveScreen(targetMonitorName)
    visible: showing
    color: "transparent"
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusiveZone: 0
    WlrLayershell.namespace: "forest-notebook"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Fireside hand-drawn palette
    readonly property color colPaper: "#F2E2D2"
    readonly property color colPaperShade: "#E6D3BF"
    readonly property color colInk: "#261F2D"
    readonly property color colSketch: "#544A46"
    readonly property color colMuted: "#7E716A"
    readonly property color colBlueInk: "#6695E3"
    readonly property color colTabBlue: "#6B9AE8"
    readonly property color colTabGreen: "#6AE07C"
    readonly property color colTabYellow: "#ECD86F"
    readonly property color colTabRed: "#E46B6B"
    readonly property string handFont: "Patrick Hand"

    // Dock position: "left" | "right" | "top" | "bottom"
    property string dockEdge: "left"
    property int edgeOffset: 54

    // Panel state
    property bool showing: false
    property bool open: false
    property bool showPins: false
    property int activeTab: 0
    property string targetMonitorName: ""
    property bool quietMode: false
    property string conflictBanner: ""
    property string todayKey: Qt.formatDate(new Date(), "yyyy-MM-dd")
    property Item focusedTaskEditor: null
    property Item focusedPinEditor: null
    readonly property Item activeEditor: taskInput.activeFocus ? taskInput
        : (searchInput.activeFocus ? searchInput
        : (journalEdit.activeFocus ? journalEdit
        : (focusedTaskEditor ? focusedTaskEditor : focusedPinEditor)))

    // Storage paths
    readonly property string dataDir: (Quickshell.env("HOME") || "") + "/Documents/ForestJournal"
    readonly property string tasksPath: dataDir + "/tasks.md"
    property string journalDateKey: Qt.formatDate(new Date(), "yyyy-MM-dd")
    readonly property string journalPath: dataDir + "/" + journalDateKey + ".md"
    readonly property string pinsPath: dataDir + "/pins.json"

    // Per-document state
    property var tasksLines: []
    property var tasks: []
    property bool tasksLoaded: false
    property bool tasksExisted: false
    property string tasksHash: ""
    property bool tasksDirty: false
    property int tasksRev: 0

    property bool journalLoaded: false
    property bool journalExisted: false
    property string journalHash: ""
    property bool journalDirty: false
    property int journalRev: 0

    property var pins: []
    property bool pinsLoaded: false
    property bool pinsExisted: false
    property string pinsHash: ""
    property bool pinsDirty: false
    property int pinsRev: 0
    property string pinsError: ""

    readonly property real completionRatio: {
        if (tasks.length === 0) return 0.55;
        let done = 0;
        for (let i = 0; i < tasks.length; i++) if (tasks[i].done) done++;
        return done / tasks.length;
    }

    // Telemetry
    property real prevCpuTotal: -1
    property real prevCpuIdle: -1
    property string cpuStat: "unavailable"
    property string ramStat: "unavailable"
    property string netStat: "unavailable"
    readonly property string batStat: UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) + "%" : "unavailable"

    readonly property var apps: [
        { name: "Kitty Terminal", cmd: "kitty", glyph: "󰄛" },
        { name: "Firefox Browser", cmd: "firefox", glyph: "󰈹" },
        { name: "Zed Editor", cmd: "zeditor", glyph: "󰨞" },
        { name: "Files (Dolphin)", cmd: "dolphin", glyph: "󰉋" },
        { name: "Obsidian Notes", cmd: "obsidian", glyph: "󰠮" }
    ]

    function setDockEdge(edge) {
        if (edge === "left" || edge === "right" || edge === "top" || edge === "bottom") {
            dockEdge = edge;
        }
    }

    function focusedMonitorName() {
        return (Hyprland.focusedMonitor && Hyprland.focusedMonitor.name) ? Hyprland.focusedMonitor.name : "";
    }

    function resolveScreen(name) {
        if (name) {
            for (let i = 0; i < Quickshell.screens.length; i++) {
                if (Quickshell.screens[i].name === name) return Quickshell.screens[i];
            }
        }
        return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null;
    }

    function isComposing() {
        return !!(activeEditor && activeEditor.inputMethodComposing);
    }

    function focusActiveControl() {
        if (!open) return;
        if (activeTab === 0) taskInput.forceActiveFocus();
        else if (activeTab === 1) searchInput.forceActiveFocus();
        else if (activeTab === 3) journalEdit.forceActiveFocus();
        else bookStage.forceActiveFocus();
    }

    function openJournal(tabIdx) {
        let fm = focusedMonitorName();
        if (fm !== "") targetMonitorName = fm;
        if (tabIdx !== undefined && tabIdx >= 0 && tabIdx <= 3) activeTab = tabIdx;
        if (!journalDirty && journalDateKey !== todayKey) { journalDateKey = todayKey; journalLoaded = false; }
        hideTimer.stop();
        showPins = false;
        showing = true;
        open = true;
        if (!quietMode) dustAnim.restart();
        loadAllFiles();
        sysPollProc.running = true;
        Qt.callLater(() => {
            completionCanvas.requestPaint();
            focusActiveControl();
        });
    }

    function closeJournal() {
        if (!open) return;
        flushSaves();
        showPins = false;
        open = false;
        hideTimer.restart();
    }

    function toggleJournal(edgeArg) {
        if (edgeArg) setDockEdge(edgeArg);
        let fm = focusedMonitorName();
        if (open) {
            if (fm !== "" && targetMonitorName !== "" && fm !== targetMonitorName) {
                targetMonitorName = fm;
                Qt.callLater(focusActiveControl);
            } else {
                closeJournal();
            }
        } else {
            openJournal();
        }
    }

    function switchToTodayJournal() {
        if (journalDirty) { flushSaves(); return; }
        journalDateKey = todayKey;
        journalLoaded = false;
        journalFile.reload();
        loadFallbackTimer.restart();
    }

    function parseTasksDoc(raw) {
        let recs = [], list = [];
        let str = raw || "";
        let lines = str === "" ? [] : str.split("\n");
        if (str.endsWith("\n")) lines.pop();
        for (let i = 0; i < lines.length; i++) {
            let m = lines[i].match(/^(\s*-\s*\[)([ xX])(\]\s*)(.*?)(?:\s*<!--\s*id:([^ ]+)\s*-->)?$/);
            if (m) {
                let id = m[5] || ("t_" + i + "_" + Date.now());
                let rec = { isTask: true, prefix: m[1], done: m[2].toLowerCase() === "x", mid: m[3], text: m[4], id: id };
                recs.push(rec);
                list.push({ lineIdx: i, id: id, done: rec.done, text: rec.text });
            } else {
                recs.push({ isTask: false, raw: lines[i] });
            }
        }
        tasksLines = recs;
        tasks = list;
        completionCanvas.requestPaint();
    }

    function rebuildTaskView() {
        let list = [];
        for (let i = 0; i < tasksLines.length; i++) {
            let r = tasksLines[i];
            if (r.isTask) list.push({ lineIdx: i, id: r.id, done: r.done, text: r.text });
        }
        tasks = list;
        completionCanvas.requestPaint();
    }

    function deleteTask(lineIdx) {
        if (!tasksLoaded || lineIdx < 0 || lineIdx >= tasksLines.length) return;
        let next = tasksLines.slice();
        next.splice(lineIdx, 1);
        tasksLines = next;
        rebuildTaskView();
        tasksDirty = true;
        tasksRev++;
        saveTimer.restart();
    }

    function deletePin(idx) {
        if (!pinsLoaded || pinsError !== "" || idx < 0 || idx >= pins.length) return;
        let next = pins.slice();
        next.splice(idx, 1);
        pins = next;
        pinsDirty = true;
        pinsRev++;
        saveTimer.restart();
    }

    function serializeTasksDoc() {
        if (tasksLines.length === 0) return "";
        return tasksLines.map(r => r.isTask ? (r.prefix + (r.done ? "x" : " ") + r.mid + r.text + " <!-- id:" + r.id + " -->") : r.raw).join("\n") + "\n";
    }

    function loadAllFiles() {
        if (!tasksDirty) { tasksLoaded = false; tasksFile.reload(); }
        if (!journalDirty) { journalLoaded = false; journalFile.reload(); }
        if (!pinsDirty) { pinsLoaded = false; pinsFile.reload(); }
        loadFallbackTimer.restart();
    }

    function flushSaves() {
        if (tasksLoaded && tasksDirty) tasksSaver.startSave(tasksPath, serializeTasksDoc(), tasksHash, tasksExisted, tasksRev);
        if (journalLoaded && journalDirty) journalSaver.startSave(journalPath, journalEdit.text, journalHash, journalExisted, journalRev);
        if (pinsLoaded && pinsDirty && pinsError === "") pinsSaver.startSave(pinsPath, JSON.stringify(pins, null, 2) + "\n", pinsHash, pinsExisted, pinsRev);
    }

    onActiveTabChanged: if (open) Qt.callLater(focusActiveControl)

    // Atomic per-file saver
    component DocSaver: Process {
        id: ds
        property string label: ""
        property int saveRev: 0
        property bool pending: false
        property bool exitedFlag: false
        property bool streamDone: false
        property int lastExit: 0
        property string outBuf: ""
        property var onSaved: null
        property var onConflict: null
        property var onError: null

        function startSave(path, content, baseHash, existed, rev) {
            saveRev = rev;
            if (running) { pending = true; return; }
            pending = false; exitedFlag = false; streamDone = false; outBuf = "";
            let script = "D=\"$1\"; F=\"$2\"; H=\"$3\"; EX=\"$4\"; C=\"$5\"; mkdir -p \"$D\" || exit 2; "
                + "CONF=\"\"; "
                + "if [ \"$EX\" = \"0\" ] && [ -e \"$F\" ]; then CONF=\"created\"; "
                + "elif [ \"$EX\" = \"1\" ] && [ ! -e \"$F\" ]; then CONF=\"deleted\"; "
                + "elif [ \"$EX\" = \"1\" ]; then CUR=$(md5sum \"$F\" | awk '{print $1}'); if [ \"$CUR\" != \"$H\" ]; then CONF=\"modified\"; fi; fi; "
                + "if [ -n \"$CONF\" ]; then "
                + "  DRAFT=\"${F}.draft-$(date +%Y%m%d-%H%M%S)\"; TMP=$(mktemp \"$D/.fj.XXXXXX\") || exit 2; "
                + "  printf '%s' \"$C\" > \"$TMP\" || { rm -f \"$TMP\"; exit 3; }; "
                + "  mv -f \"$TMP\" \"$DRAFT\" || { rm -f \"$TMP\"; exit 4; }; "
                + "  printf 'CONFLICT|%s|%s' \"$CONF\" \"$DRAFT\"; exit 0; "
                + "fi; "
                + "TMP=$(mktemp \"$D/.fj.XXXXXX\") || exit 2; "
                + "printf '%s' \"$C\" > \"$TMP\" || { rm -f \"$TMP\"; exit 3; }; "
                + "mv -f \"$TMP\" \"$F\" || { rm -f \"$TMP\"; exit 4; }; "
                + "NEW=$(md5sum \"$F\" | awk '{print $1}'); printf 'OK|%s' \"$NEW\"";
            command = ["bash", "-c", script, "fj-save", root.dataDir, path, baseHash, existed ? "1" : "0", content];
            running = true;
        }

        function maybeFinish() {
            if (!exitedFlag || !streamDone) return;
            if (lastExit !== 0) { if (onError) onError("Save failed (" + label + ")"); }
            else if (outBuf.startsWith("OK|")) { if (onSaved) onSaved(outBuf.slice(3), saveRev); }
            else if (outBuf.startsWith("CONFLICT|")) { let p = outBuf.split("|"); if (onConflict) onConflict(p[1] || "modified", p[2] || ""); }
            if (pending) { pending = false; root.flushSaves(); }
        }

        stdout: StdioCollector { onStreamFinished: { ds.outBuf = this.text.trim(); ds.streamDone = true; ds.maybeFinish(); } }
        onExited: (code) => { ds.lastExit = code; ds.exitedFlag = true; ds.maybeFinish(); }
    }

    DocSaver {
        id: tasksSaver; label: "tasks.md"
        onSaved: (h, r) => { root.tasksHash = h; root.tasksExisted = true; if (root.tasksRev === r) root.tasksDirty = false; }
        onConflict: (k, d) => { root.conflictBanner = "tasks.md " + k + " externally; draft: " + d; }
        onError: (m) => { root.conflictBanner = m; }
    }
    DocSaver {
        id: journalSaver; label: root.journalDateKey + ".md"
        onSaved: (h, r) => { root.journalHash = h; root.journalExisted = true; if (root.journalRev === r) root.journalDirty = false; }
        onConflict: (k, d) => { root.conflictBanner = "Journal " + k + " externally; draft: " + d; }
        onError: (m) => { root.conflictBanner = m; }
    }
    DocSaver {
        id: pinsSaver; label: "pins.json"
        onSaved: (h, r) => { root.pinsHash = h; root.pinsExisted = true; if (root.pinsRev === r) root.pinsDirty = false; }
        onConflict: (k, d) => { root.conflictBanner = "pins.json " + k + " externally; draft: " + d; }
        onError: (m) => { root.conflictBanner = m; }
    }

    FileView {
        id: tasksFile; path: root.tasksPath
        onLoaded: {
            if (root.tasksDirty) return;
            let raw = text();
            root.tasksHash = Qt.md5(raw); root.tasksExisted = true; root.tasksLoaded = true;
            root.parseTasksDoc(raw);
        }
        onLoadFailed: {
            if (root.tasksDirty) return;
            root.tasksHash = ""; root.tasksExisted = false; root.tasksLoaded = true;
            root.parseTasksDoc("");
        }
    }
    FileView {
        id: journalFile; path: root.journalPath
        onLoaded: {
            if (root.journalDirty) return;
            let raw = text();
            root.journalHash = Qt.md5(raw); root.journalExisted = true; root.journalLoaded = true;
            journalEdit.text = raw;
        }
        onLoadFailed: {
            if (root.journalDirty) return;
            root.journalHash = ""; root.journalExisted = false; root.journalLoaded = true;
            journalEdit.text = "";
        }
    }
    FileView {
        id: pinsFile; path: root.pinsPath
        onLoaded: {
            if (root.pinsDirty) return;
            let raw = text();
            try {
                let parsed = JSON.parse(raw);
                if (!Array.isArray(parsed)) throw new Error("Expected JSON array");
                root.pins = parsed.map((p, i) => ({ id: (p && p.id) ? String(p.id) : ("p_" + i), text: (p && p.text !== undefined) ? String(p.text) : "" }));
                root.pinsError = ""; root.pinsHash = Qt.md5(raw); root.pinsExisted = true; root.pinsLoaded = true;
            } catch (e) {
                root.pinsError = "Invalid pins.json (save blocked)";
                root.conflictBanner = root.pinsError;
                root.pinsLoaded = true;
            }
        }
        onLoadFailed: {
            if (root.pinsDirty) return;
            root.pins = []; root.pinsError = ""; root.pinsHash = ""; root.pinsExisted = false; root.pinsLoaded = true;
        }
    }

    Timer { id: hideTimer; interval: 180; onTriggered: if (!root.open) root.showing = false }
    Timer { id: loadFallbackTimer; interval: 500; onTriggered: { root.tasksLoaded = true; root.journalLoaded = true; root.pinsLoaded = true; } }
    Timer { id: saveTimer; interval: 700; onTriggered: root.flushSaves() }
    Timer { id: dateTimer; interval: 30000; running: true; repeat: true; onTriggered: { root.todayKey = Qt.formatDate(new Date(), "yyyy-MM-dd"); if (!root.open && !root.journalDirty) root.journalDateKey = root.todayKey; } }
    Timer { id: cpuWarmupTimer; interval: 500; onTriggered: sysPollProc.running = true }
    Timer { id: pollTimer; interval: 3000; running: root.open && root.activeTab === 2; repeat: true; onTriggered: sysPollProc.running = true }

    Process {
        id: sysPollProc
        command: ["bash", "-c", "CPU=$(awk '/^cpu /{idle=$5+$6; tot=0; for(i=2;i<=NF;i++) tot+=$i; printf \"%s:%s\", tot, idle}' /proc/stat 2>/dev/null); RAM=$(free -m 2>/dev/null | awk '/Mem:/{if($2>0) printf \"%d%%\", $3*100/$2}'); NET=$(ip route get 1.1.1.1 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i==\"dev\") print $(i+1)}' | head -n1); printf '%s|%s|%s' \"${CPU:-}\" \"${RAM:-unavailable}\" \"${NET:-unavailable}\""]
        stdout: StdioCollector {
            onStreamFinished: {
                let p = this.text.trim().split("|");
                let c = (p[0] || "").split(":");
                let tot = Number(c[0]), idle = Number(c[1]);
                if (!isNaN(tot) && !isNaN(idle) && tot > 0) {
                    if (root.prevCpuTotal >= 0 && tot > root.prevCpuTotal) {
                        let dt = tot - root.prevCpuTotal, di = idle - root.prevCpuIdle;
                        root.cpuStat = Math.max(0, Math.min(100, Math.round((dt - di) * 100 / dt))) + "%";
                    } else if (root.prevCpuTotal < 0) cpuWarmupTimer.restart();
                    root.prevCpuTotal = tot; root.prevCpuIdle = idle;
                } else root.cpuStat = "unavailable";
                root.ramStat = p[1] || "unavailable";
                root.netStat = p[2] || "unavailable";
            }
        }
    }

    IpcHandler {
        target: "forestNotebook"
        function toggle(): void { root.toggleJournal(""); }
        function toggleAt(edge: string): void { root.toggleJournal(edge); }
        function setEdge(edge: string): void { root.setDockEdge(edge); }
        function setQuiet(v: bool): void { root.quietMode = v; }
    }

    // Clicking outside closes the book cleanly
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.05, 0.04, 0.07, root.open ? 0.22 : 0.0)
        Behavior on color { ColorAnimation { duration: 150 } }
        MouseArea { anchors.fill: parent; onClicked: root.closeJournal() }
    }

    // ── Edge-Attached Fireside Storybook Stage ──
    Item {
        id: bookStage
        width: 856
        height: 492
        focus: root.open

        readonly property real fitScale: Math.min(1.0, (parent.width - 110) / width, (parent.height - 96) / height)
        readonly property real baseX: root.dockEdge === "left" ? root.edgeOffset
            : (root.dockEdge === "right" ? parent.width - width - root.edgeOffset
            : Math.round((parent.width - width) / 2))
        readonly property real baseY: root.dockEdge === "top" ? root.edgeOffset
            : (root.dockEdge === "bottom" ? parent.height - height - root.edgeOffset
            : Math.round((parent.height - height) / 2))
        readonly property real closedDx: root.dockEdge === "left" ? -34 : (root.dockEdge === "right" ? 34 : 0)
        readonly property real closedDy: root.dockEdge === "top" ? -34 : (root.dockEdge === "bottom" ? 34 : 0)

        x: root.open ? baseX : baseX + closedDx
        y: root.open ? baseY : baseY + closedDy
        scale: (root.open ? 1.0 : 0.94) * fitScale
        opacity: root.open ? 1.0 : 0.0
        transformOrigin: root.dockEdge === "left" ? Item.Left
            : (root.dockEdge === "right" ? Item.Right
            : (root.dockEdge === "top" ? Item.Top : Item.Bottom))

        Behavior on x { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 190; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        Keys.onPressed: (e) => {
            if (e.modifiers & Qt.ControlModifier) {
                if (e.key === Qt.Key_1) { root.activeTab = 0; e.accepted = true; return; }
                if (e.key === Qt.Key_2) { root.activeTab = 1; e.accepted = true; return; }
                if (e.key === Qt.Key_3) { root.activeTab = 2; e.accepted = true; return; }
                if (e.key === Qt.Key_4) { root.activeTab = 3; e.accepted = true; return; }
                if (e.key === Qt.Key_E) { root.showPins = !root.showPins; e.accepted = true; return; }
            }
            if (e.key === Qt.Key_Escape && root.open) {
                if (root.isComposing()) { Qt.inputMethod.reset(); e.accepted = true; return; }
                if (root.focusedTaskEditor) { bookStage.forceActiveFocus(); e.accepted = true; return; }
                if (root.conflictBanner !== "") { root.conflictBanner = ""; e.accepted = true; return; }
                if (root.showPins) { root.showPins = false; e.accepted = true; return; }
                root.closeJournal(); e.accepted = true; return;
            }
        }

        // One-shot leaf dust on open
        Item {
            id: dustLayer
            anchors.fill: parent; z: 12; visible: dustProg > 0 && dustProg < 1
            property real dustProg: 0
            NumberAnimation on dustProg { id: dustAnim; from: 0.01; to: 1.0; duration: 460; easing.type: Easing.OutQuad }
            Repeater {
                model: 6
                Rectangle {
                    width: 7; height: 4; radius: 2; color: index % 2 === 0 ? root.colTabGreen : root.colTabYellow
                    x: 60 + index * 115 + dustLayer.dustProg * 20
                    y: 36 + (index % 3) * 135 + dustLayer.dustProg * 32
                    rotation: index * 40 + dustLayer.dustProg * 110
                    opacity: (1.0 - dustLayer.dustProg) * 0.72
                }
            }
        }

        // 1. Stacked sheet peeking behind left card
        Canvas {
            x: 16; y: 26; width: 266; height: 440; rotation: -0.5; z: 1
            onPaint: {
                let ctx = getContext("2d"); ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = root.colPaperShade; ctx.strokeStyle = root.colInk; ctx.lineWidth = 3.2; ctx.lineJoin = "round";
                ctx.beginPath();
                ctx.moveTo(8, 10); ctx.lineTo(width - 10, 6); ctx.lineTo(width - 8, height - 10);
                ctx.lineTo(14, height - 8); ctx.lineTo(10, height - 38); ctx.lineTo(15, height - 48); ctx.lineTo(8, height - 56);
                ctx.closePath(); ctx.fill(); ctx.stroke();
            }
        }

        // 2. Four Colored Tilted Bookmark Tabs
        Item {
            x: 700; y: 46; width: 152; height: 390; z: 1
            Repeater {
                model: [
                    { idx: 0, y: 12,  rot: -14, col: root.colTabBlue,   kind: "star"  },
                    { idx: 1, y: 106, rot: 2,   col: root.colTabGreen,  kind: "smile" },
                    { idx: 2, y: 196, rot: 4,   col: root.colTabYellow, kind: "flag"  },
                    { idx: 3, y: 286, rot: -10, col: root.colTabRed,    kind: "heart" }
                ]
                delegate: Item {
                    required property var modelData
                    readonly property bool sel: root.activeTab === modelData.idx
                    property bool hovered: false
                    x: sel ? 20 : (hovered ? 10 : 0)
                    y: modelData.y
                    width: 114; height: 64
                    rotation: sel ? modelData.rot * 0.35 : modelData.rot
                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
                    Behavior on rotation { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Canvas {
                        anchors.fill: parent
                        onPaint: {
                            let ctx = getContext("2d"); ctx.clearRect(0, 0, width, height);
                            ctx.fillStyle = modelData.col; ctx.strokeStyle = root.colInk; ctx.lineWidth = 3.2; ctx.lineJoin = "round";
                            ctx.beginPath();
                            ctx.moveTo(4, 6); ctx.lineTo(width - 8, 4); ctx.lineTo(width - 4, height - 6); ctx.lineTo(6, height - 4);
                            ctx.closePath(); ctx.fill(); ctx.stroke();

                            ctx.strokeStyle = "#FFFFFF"; ctx.lineWidth = 3.0; ctx.lineCap = "round"; ctx.lineJoin = "round";
                            let cx = width - 36, cy = height / 2;
                            if (modelData.kind === "star") {
                                ctx.beginPath();
                                for (let i = 0; i < 10; i++) {
                                    let r = (i % 2 === 0) ? 15 : 6.5;
                                    let a = -Math.PI / 2 + i * Math.PI / 5;
                                    if (i === 0) ctx.moveTo(cx + r * Math.cos(a), cy + r * Math.sin(a));
                                    else ctx.lineTo(cx + r * Math.cos(a), cy + r * Math.sin(a));
                                }
                                ctx.closePath(); ctx.stroke();
                            } else if (modelData.kind === "smile") {
                                ctx.beginPath(); ctx.arc(cx, cy, 12.5, 0, Math.PI * 2); ctx.stroke();
                                ctx.beginPath(); ctx.arc(cx - 4, cy - 3, 1.3, 0, Math.PI * 2); ctx.stroke();
                                ctx.beginPath(); ctx.arc(cx + 4, cy - 3, 1.3, 0, Math.PI * 2); ctx.stroke();
                                ctx.beginPath(); ctx.arc(cx, cy + 1, 5.5, 0.2 * Math.PI, 0.8 * Math.PI); ctx.stroke();
                                ctx.beginPath(); ctx.moveTo(cx - 11, cy + 12); ctx.quadraticCurveTo(cx, cy + 7, cx + 11, cy + 12); ctx.stroke();
                            } else if (modelData.kind === "flag") {
                                ctx.beginPath(); ctx.moveTo(cx - 6, cy + 14); ctx.lineTo(cx - 4, cy - 13);
                                ctx.lineTo(cx + 11, cy - 6); ctx.lineTo(cx - 4, cy + 1); ctx.stroke();
                                ctx.beginPath(); ctx.moveTo(cx - 11, cy + 14); ctx.lineTo(cx + 4, cy + 14); ctx.stroke();
                            } else if (modelData.kind === "heart") {
                                ctx.beginPath();
                                ctx.moveTo(cx, cy + 12);
                                ctx.bezierCurveTo(cx - 17, cy + 2, cx - 17, cy - 13, cx, cy - 5);
                                ctx.bezierCurveTo(cx + 17, cy - 13, cx + 17, cy + 2, cx, cy + 12);
                                ctx.stroke();
                                ctx.lineWidth = 2.0;
                                ctx.beginPath(); ctx.moveTo(cx - 5, cy - 4); ctx.lineTo(cx - 2, cy + 5);
                                ctx.moveTo(cx, cy - 3); ctx.lineTo(cx + 3, cy + 5);
                                ctx.moveTo(cx + 5, cy - 4); ctx.lineTo(cx + 6, cy + 2); ctx.stroke();
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onEntered: parent.hovered = true; onExited: parent.hovered = false
                        onClicked: root.activeTab = modelData.idx
                    }
                }
            }
        }

        // 3. Main Parchment Page
        Item {
            id: mainPage
            x: 222; y: 28; width: 528; height: 438; z: 2
            MouseArea { anchors.fill: parent }

            Canvas {
                anchors.fill: parent
                onPaint: {
                    let ctx = getContext("2d"); ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = "rgba(22, 16, 26, 0.28)";
                    ctx.fillRect(10, 14, width - 16, height - 16);

                    ctx.fillStyle = root.colPaper; ctx.strokeStyle = root.colInk; ctx.lineWidth = 3.5; ctx.lineJoin = "round";
                    ctx.beginPath();
                    ctx.moveTo(8, 12);
                    ctx.lineTo(width * 0.45, 9);
                    ctx.lineTo(width - 78, 12); ctx.lineTo(width - 66, 22); ctx.lineTo(width - 54, 10);
                    ctx.lineTo(width - 8, 8);
                    ctx.lineTo(width - 12, height * 0.46); ctx.lineTo(width - 19, height * 0.49); ctx.lineTo(width - 11, height * 0.53);
                    ctx.lineTo(width - 8, height - 12);
                    ctx.lineTo(width - 96, height - 9); ctx.lineTo(width - 104, height - 19); ctx.lineTo(width - 112, height - 10);
                    ctx.lineTo(8, height - 12);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();

                    ctx.strokeStyle = root.colBlueInk; ctx.lineWidth = 2.6; ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.moveTo(80, 52); ctx.lineTo(98, 30);
                    ctx.arc(101, 33, 5, -Math.PI * 0.75, Math.PI * 0.25);
                    ctx.lineTo(86, 56);
                    ctx.arc(83, 53, 4.5, Math.PI * 0.25, Math.PI * 1.25);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(width - 172, 22);
                    ctx.quadraticCurveTo(width - 138, 35, width - 102, 24);
                    ctx.quadraticCurveTo(width - 90, 22, width - 84, 35);
                    ctx.moveTo(width - 148, 30); ctx.lineTo(width - 142, 41);
                    ctx.moveTo(width - 124, 28); ctx.lineTo(width - 129, 40);
                    ctx.moveTo(width - 108, 25); ctx.lineTo(width - 102, 37);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(width - 42, height - 60); ctx.lineTo(width - 42, height - 122);
                    ctx.moveTo(width - 42, height - 120); ctx.lineTo(width - 54, height - 104); ctx.lineTo(width - 42, height - 104);
                    ctx.moveTo(width - 42, height - 102); ctx.lineTo(width - 57, height - 84); ctx.lineTo(width - 42, height - 84);
                    ctx.moveTo(width - 42, height - 82); ctx.lineTo(width - 59, height - 64); ctx.lineTo(width - 42, height - 64);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(width - 114, height - 26);
                    ctx.quadraticCurveTo(width - 122, height - 46, width - 108, height - 44);
                    ctx.quadraticCurveTo(width - 104, height - 60, width - 94, height - 48);
                    ctx.quadraticCurveTo(width - 88, height - 38, width - 98, height - 26);
                    ctx.stroke();

                    ctx.beginPath();
                    ctx.arc(80, height - 90, 21, -Math.PI * 0.45, Math.PI * 0.55);
                    ctx.moveTo(76, height - 69); ctx.lineTo(76, height - 18);
                    ctx.stroke();

                    ctx.strokeStyle = root.colSketch; ctx.lineWidth = 2.6;
                    ctx.beginPath();
                    ctx.moveTo(width - 62, 26); ctx.lineTo(width - 26, 20); ctx.lineTo(width - 30, 58); ctx.closePath();
                    ctx.moveTo(width - 50, 32); ctx.lineTo(width - 34, 30); ctx.lineTo(width - 36, 46);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.moveTo(width - 56, height - 24); ctx.lineTo(width - 24, height - 26); ctx.lineTo(width - 28, height - 50); ctx.closePath();
                    ctx.stroke();
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 86
                anchors.rightMargin: 44
                anchors.topMargin: 22
                anchors.bottomMargin: 26
                spacing: 8

                Rectangle {
                    visible: root.conflictBanner !== ""
                    Layout.fillWidth: true; height: 24; radius: 4
                    color: Qt.alpha(root.colTabRed, 0.2); border.color: root.colTabRed; border.width: 1.5
                    Text { anchors.fill: parent; anchors.margins: 4; verticalAlignment: Text.AlignVCenter; text: root.conflictBanner; font.pixelSize: 10; color: root.colInk; elide: Text.ElideRight }
                }

                // Header + Dock Position Switcher
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 22
                    spacing: 6

                    Text {
                        text: ["NOTES", "APPS", "ALMANAC", "JOURNAL"][root.activeTab]
                        font.family: root.handFont; font.bold: true; font.pixelSize: 27; font.letterSpacing: 1.5
                        color: root.colSketch
                    }

                    Item { Layout.fillWidth: true }

                    Row {
                        spacing: 3
                        Repeater {
                            model: [
                                { edge: "left",   glyph: "←" },
                                { edge: "top",    glyph: "↑" },
                                { edge: "bottom", glyph: "↓" },
                                { edge: "right",  glyph: "→" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool act: root.dockEdge === modelData.edge
                                width: 22; height: 22; radius: 3
                                color: act ? root.colSketch : Qt.alpha(root.colPaperShade, 0.75)
                                border.color: root.colInk; border.width: 1.4
                                Text {
                                    anchors.centerIn: parent; text: modelData.glyph
                                    font.bold: true; font.pixelSize: 11
                                    color: act ? root.colPaper : root.colInk
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setDockEdge(modelData.edge)
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: 62; height: 24; radius: 3; rotation: -2
                        color: root.showPins ? root.colTabYellow : "#F7E69E"
                        border.color: root.colInk; border.width: 1.8
                        Text { anchors.centerIn: parent; text: root.showPins ? "× Pins" : "📌 Pins"; font.family: root.handFont; font.bold: true; font.pixelSize: 12; color: root.colInk }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.showPins = !root.showPins }
                    }
                }

                StackLayout {
                    Layout.fillWidth: true; Layout.fillHeight: true; currentIndex: root.activeTab

                    // Tab 0: Tasks with inline edit + delete
                    ColumnLayout {
                        spacing: 8
                        Item {
                            Layout.fillWidth: true; height: 30
                            TextInput {
                                id: taskInput
                                anchors.fill: parent; anchors.bottomMargin: 4
                                color: root.colInk; font.family: root.handFont; font.pixelSize: 15
                                verticalAlignment: TextInput.AlignVCenter; selectByMouse: true
                                enabled: root.open && root.activeTab === 0 && !root.showPins
                                onAccepted: {
                                    let txt = text.trim();
                                    if (txt === "" || !root.tasksLoaded) return;
                                    let next = root.tasksLines.slice();
                                    next.push({ isTask: true, prefix: "- [", done: false, mid: "] ", text: txt, id: "t_" + Date.now() });
                                    root.tasksLines = next; root.rebuildTaskView(); text = "";
                                    root.tasksDirty = true; root.tasksRev++; saveTimer.restart();
                                }
                            }
                            Text {
                                anchors.fill: parent; anchors.bottomMargin: 4; verticalAlignment: Text.AlignVCenter
                                text: "- Add task (click any task below to edit)..."
                                font.family: root.handFont; font.pixelSize: 14; color: root.colMuted
                                visible: !taskInput.text && !taskInput.activeFocus
                            }
                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1.5; color: Qt.alpha(root.colSketch, 0.35) }
                        }

                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 5; clip: true; model: root.tasks
                            delegate: Rectangle {
                                id: taskRow
                                required property var modelData
                                width: ListView.view.width; height: 28; radius: 3
                                color: taskEdit.activeFocus ? Qt.alpha(root.colPaperShade, 0.65) : "transparent"
                                border.color: taskEdit.activeFocus ? Qt.alpha(root.colInk, 0.45) : "transparent"
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 2; anchors.rightMargin: 2; spacing: 6
                                    Item {
                                        width: 22; height: 24
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.done ? "✓" : "-"
                                            font.family: root.handFont; font.bold: true; font.pixelSize: 16
                                            color: modelData.done ? root.colTabGreen : root.colSketch
                                        }
                                        MouseArea {
                                            anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (!root.tasksLoaded) return;
                                                let next = root.tasksLines.slice();
                                                next[modelData.lineIdx] = Object.assign({}, next[modelData.lineIdx], { done: !modelData.done });
                                                root.tasksLines = next; root.rebuildTaskView();
                                                root.tasksDirty = true; root.tasksRev++; saveTimer.restart();
                                            }
                                        }
                                    }
                                    TextInput {
                                        id: taskEdit
                                        Layout.fillWidth: true; Layout.fillHeight: true
                                        verticalAlignment: TextInput.AlignVCenter
                                        clip: true; selectByMouse: true
                                        enabled: root.open && root.activeTab === 0 && !root.showPins
                                        text: modelData.text
                                        font.family: root.handFont; font.pixelSize: 15
                                        font.strikeout: modelData.done
                                        color: modelData.done ? root.colMuted : root.colInk
                                        onActiveFocusChanged: {
                                            if (activeFocus) root.focusedTaskEditor = taskEdit;
                                            else if (root.focusedTaskEditor === taskEdit) root.focusedTaskEditor = null;
                                        }
                                        onTextEdited: {
                                            if (root.tasksLines[modelData.lineIdx]) {
                                                root.tasksLines[modelData.lineIdx].text = text;
                                                root.tasksDirty = true; root.tasksRev++; saveTimer.restart();
                                            }
                                        }
                                        onAccepted: bookStage.forceActiveFocus()
                                    }
                                    Item {
                                        width: 20; height: 22
                                        opacity: (delHover.containsMouse || taskEdit.activeFocus) ? 1.0 : 0.45
                                        Text { anchors.centerIn: parent; text: "×"; font.bold: true; font.pixelSize: 14; color: root.colTabRed }
                                        MouseArea {
                                            id: delHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                            onClicked: root.deleteTask(modelData.lineIdx)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Tab 1: Wayfinder
                    ColumnLayout {
                        spacing: 10
                        Item {
                            Layout.fillWidth: true; height: 30
                            TextInput {
                                id: searchInput
                                anchors.fill: parent; anchors.bottomMargin: 4; anchors.rightMargin: 24
                                color: root.colInk; font.family: root.handFont; font.pixelSize: 15
                                verticalAlignment: TextInput.AlignVCenter; selectByMouse: true
                                enabled: root.open && root.activeTab === 1 && !root.showPins
                                onAccepted: {
                                    let q = text.trim().toLowerCase();
                                    if (q === "") return;
                                    for (let i = 0; i < root.apps.length; i++) {
                                        if (root.apps[i].name.toLowerCase().indexOf(q) !== -1) {
                                            Quickshell.execDetached(["bash", "-c", root.apps[i].cmd]); text = ""; root.closeJournal(); return;
                                        }
                                    }
                                }
                            }
                            Text {
                                anchors.fill: parent; anchors.bottomMargin: 4; verticalAlignment: Text.AlignVCenter
                                text: "Search app & press Enter..."
                                font.family: root.handFont; font.pixelSize: 14; color: root.colMuted
                                visible: !searchInput.text && !searchInput.activeFocus
                            }
                            Text {
                                visible: searchInput.text !== ""
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                text: "×"; font.bold: true; font.pixelSize: 15; color: root.colMuted
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: searchInput.text = "" }
                            }
                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1.5; color: Qt.alpha(root.colSketch, 0.35) }
                        }
                        ListView {
                            Layout.fillWidth: true; Layout.fillHeight: true; spacing: 8; clip: true
                            model: root.apps.filter(a => a.name.toLowerCase().indexOf(searchInput.text.trim().toLowerCase()) !== -1)
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view.width - 10; height: 38; radius: 4
                                color: appMa.containsMouse ? root.colPaperShade : "transparent"
                                border.color: appMa.containsMouse ? root.colInk : Qt.alpha(root.colSketch, 0.35); border.width: 2
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 8; spacing: 10
                                    Text { text: modelData.glyph; color: root.colTabGreen; font.pixelSize: 16 }
                                    Text { Layout.fillWidth: true; text: modelData.name; font.family: root.handFont; font.bold: true; font.pixelSize: 15; color: root.colInk }
                                }
                                MouseArea {
                                    id: appMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                    onClicked: { Quickshell.execDetached(["bash", "-c", modelData.cmd]); root.closeJournal(); }
                                }
                            }
                        }
                    }

                    // Tab 2: Almanac
                    ColumnLayout {
                        spacing: 12
                        Repeater {
                            model: [
                                { k: "CPU LOAD",      v: root.cpuStat, c: root.colBlueInk },
                                { k: "MEMORY",        v: root.ramStat, c: "#C78B36" },
                                { k: "ACORN BATTERY", v: root.batStat, c: "#439952" },
                                { k: "ROOT NETWORK",  v: root.netStat, c: root.colTabRed }
                            ]
                            delegate: ColumnLayout {
                                required property var modelData
                                Layout.fillWidth: true; spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "- " + modelData.k; font.family: root.handFont; font.bold: true; font.pixelSize: 15; color: root.colSketch }
                                    Item { Layout.fillWidth: true }
                                    Text { text: modelData.v; font.family: root.handFont; font.bold: true; font.pixelSize: 16; color: modelData.v === "unavailable" ? root.colMuted : modelData.c }
                                }
                                Rectangle { Layout.fillWidth: true; height: 1.5; color: Qt.alpha(root.colSketch, 0.25) }
                            }
                        }
                        Item { Layout.fillHeight: true }
                    }

                    // Tab 3: Chronicle
                    ColumnLayout {
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: root.journalDateKey; font.family: root.handFont; font.bold: true; font.pixelSize: 14; color: root.colMuted }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                visible: root.journalDateKey !== root.todayKey
                                width: 80; height: 22; radius: 3; color: root.colPaperShade; border.color: root.colInk; border.width: 1.5
                                Text { anchors.centerIn: parent; text: "Today"; font.family: root.handFont; font.pixelSize: 12; color: root.colInk }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.switchToTodayJournal() }
                            }
                        }
                        ScrollView {
                            Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                            TextArea {
                                id: journalEdit
                                enabled: root.open && root.activeTab === 3 && !root.showPins
                                wrapMode: TextEdit.Wrap; color: root.colInk; selectByMouse: true
                                font.family: root.handFont; font.pixelSize: 15; background: null
                                placeholderText: "Write today's forest chronicle..."; placeholderTextColor: root.colMuted
                                onTextChanged: if (activeFocus && root.journalLoaded) { root.journalDirty = true; root.journalRev++; saveTimer.restart(); }
                            }
                        }
                    }
                }
            }

            // Floating Tilted Post-it Overlay
            Rectangle {
                visible: root.showPins
                anchors.right: parent.right; anchors.rightMargin: 24
                anchors.bottom: parent.bottom; anchors.bottomMargin: 24
                width: 266; height: 282; rotation: 1.4; radius: 3; z: 5
                color: "#F9E79F"; border.color: root.colInk; border.width: 2.5

                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 12; spacing: 8
                    RowLayout {
                        Text { text: "Pinned Post-its"; font.family: root.handFont; font.bold: true; font.pixelSize: 15; color: root.colInk }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            visible: root.pinsError === ""; width: 48; height: 22; radius: 3; color: root.colPaper; border.color: root.colInk; border.width: 1.5
                            Text { anchors.centerIn: parent; text: "+ Add"; font.family: root.handFont; font.bold: true; font.pixelSize: 12; color: root.colInk }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!root.pinsLoaded || root.pinsError !== "") return;
                                    let next = root.pins.slice();
                                    next.push({ id: "p_" + Date.now(), text: "" });
                                    root.pins = next; root.pinsDirty = true; root.pinsRev++; saveTimer.restart();
                                }
                            }
                        }
                    }
                    Text { visible: root.pinsError !== ""; Layout.fillWidth: true; wrapMode: Text.WordWrap; text: root.pinsError; font.pixelSize: 11; color: root.colTabRed }
                    ListView {
                        Layout.fillWidth: true; Layout.fillHeight: true; spacing: 6; clip: true; model: root.pins
                        delegate: Rectangle {
                            required property var modelData; required property int index
                            width: ListView.view.width; height: 56; radius: 2; color: "#FCF3C7"; border.color: Qt.alpha(root.colInk, 0.4); border.width: 1.5
                            TextInput {
                                id: pinEdit
                                anchors.fill: parent; anchors.margins: 6; anchors.rightMargin: 22
                                color: root.colInk; font.family: root.handFont; font.pixelSize: 13
                                wrapMode: TextInput.Wrap; selectByMouse: true; clip: true
                                enabled: root.open && root.showPins && root.pinsError === ""; text: modelData.text
                                onActiveFocusChanged: { if (activeFocus) root.focusedPinEditor = pinEdit; else if (root.focusedPinEditor === pinEdit) root.focusedPinEditor = null; }
                                onTextEdited: { root.pins[index].text = text; root.pinsDirty = true; root.pinsRev++; saveTimer.restart(); }
                            }
                            Text {
                                anchors.top: parent.top; anchors.right: parent.right; anchors.margins: 4
                                text: "×"; font.bold: true; font.pixelSize: 13; color: root.colTabRed
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.deletePin(index) }
                            }
                        }
                    }
                }
            }
        }

        // 4. Left Overlapping Tilted Card ("FOREST")
        Item {
            id: leftCard
            x: 26; y: 14; width: 266; height: 454; rotation: -3.2; z: 3
            MouseArea { anchors.fill: parent }

            Canvas {
                anchors.fill: parent
                onPaint: {
                    let ctx = getContext("2d"); ctx.clearRect(0, 0, width, height);
                    ctx.fillStyle = "rgba(22, 16, 26, 0.25)";
                    ctx.fillRect(14, 14, width - 16, height - 16);

                    ctx.fillStyle = root.colPaper; ctx.strokeStyle = root.colInk; ctx.lineWidth = 3.5; ctx.lineJoin = "round";
                    ctx.beginPath();
                    ctx.moveTo(8, 12);
                    ctx.lineTo(width - 76, 8); ctx.lineTo(width - 64, 17); ctx.lineTo(width - 52, 7);
                    ctx.lineTo(width - 8, 6);
                    ctx.lineTo(width - 6, height - 10);
                    ctx.lineTo(10, height - 6);
                    ctx.lineTo(8, height - 84); ctx.lineTo(16, height - 94); ctx.lineTo(8, height - 104);
                    ctx.closePath();
                    ctx.fill(); ctx.stroke();

                    ctx.strokeStyle = root.colSketch; ctx.lineWidth = 2.6; ctx.lineCap = "round"; ctx.lineJoin = "round";
                    ctx.beginPath(); ctx.moveTo(22, 52); ctx.lineTo(24, 24); ctx.lineTo(48, 24); ctx.closePath();
                    ctx.moveTo(30, 39); ctx.lineTo(31, 31); ctx.lineTo(39, 31); ctx.stroke();
                    ctx.beginPath(); ctx.moveTo(width - 50, 22); ctx.lineTo(width - 22, 20); ctx.lineTo(width - 24, 48); ctx.closePath();
                    ctx.moveTo(width - 40, 28); ctx.lineTo(width - 29, 27); ctx.lineTo(width - 30, 37); ctx.stroke();
                    ctx.beginPath(); ctx.moveTo(24, height - 40); ctx.lineTo(22, height - 20); ctx.lineTo(52, height - 20); ctx.lineTo(42, height - 35); ctx.stroke();
                    ctx.beginPath(); ctx.moveTo(width - 50, height - 22); ctx.lineTo(width - 20, height - 24); ctx.lineTo(width - 28, height - 40); ctx.closePath(); ctx.stroke();

                    ctx.strokeStyle = root.colSketch; ctx.lineWidth = 2.5;
                    ctx.beginPath(); ctx.arc(80, 180, 33, 0, Math.PI * 2); ctx.stroke();
                    ctx.beginPath(); ctx.arc(74, 170, 17, Math.PI * 1.1, Math.PI * 1.65); ctx.stroke();
                    ctx.beginPath(); ctx.moveTo(74, 213); ctx.lineTo(72, 288); ctx.moveTo(88, 213); ctx.lineTo(90, 270); ctx.stroke();

                    ctx.beginPath(); ctx.arc(121, 221, 16, 0, Math.PI * 2); ctx.stroke();
                    ctx.beginPath(); ctx.moveTo(117, 237); ctx.lineTo(115, 280); ctx.moveTo(126, 237); ctx.lineTo(128, 280); ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(40, 308); ctx.quadraticCurveTo(28, 280, 50, 276);
                    ctx.quadraticCurveTo(56, 254, 72, 266); ctx.quadraticCurveTo(94, 254, 106, 278);
                    ctx.quadraticCurveTo(122, 272, 126, 298); ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(160, 170); ctx.quadraticCurveTo(160, 142, 178, 142);
                    ctx.quadraticCurveTo(196, 142, 196, 170); ctx.lineTo(194, 258);
                    ctx.quadraticCurveTo(178, 270, 160, 258); ctx.closePath(); ctx.stroke();
                    ctx.beginPath(); ctx.moveTo(172, 262); ctx.lineTo(170, 306); ctx.moveTo(185, 262); ctx.lineTo(187, 304); ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(216, 170); ctx.lineTo(192, 218); ctx.lineTo(238, 218); ctx.closePath();
                    ctx.moveTo(206, 218); ctx.lineTo(188, 252); ctx.lineTo(242, 252); ctx.lineTo(228, 218);
                    ctx.moveTo(204, 252); ctx.lineTo(190, 286); ctx.lineTo(242, 286); ctx.lineTo(228, 252);
                    ctx.moveTo(212, 286); ctx.lineTo(212, 312); ctx.moveTo(222, 286); ctx.lineTo(222, 312); ctx.stroke();

                    ctx.beginPath();
                    ctx.moveTo(134, 300); ctx.quadraticCurveTo(134, 272, 152, 280);
                    ctx.quadraticCurveTo(162, 262, 178, 282); ctx.quadraticCurveTo(194, 274, 202, 300); ctx.stroke();
                }
            }

            Text {
                anchors.top: parent.top; anchors.topMargin: 54
                anchors.horizontalCenter: parent.horizontalCenter
                text: "FOREST"
                font.family: root.handFont; font.bold: true; font.pixelSize: 33; font.letterSpacing: 3
                color: root.colSketch
            }

            Canvas {
                id: completionCanvas
                anchors.bottom: parent.bottom; anchors.bottomMargin: 60
                anchors.horizontalCenter: parent.horizontalCenter
                width: 182; height: 28
                onPaint: {
                    let ctx = getContext("2d"); ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = root.colSketch; ctx.lineWidth = 2.4; ctx.lineCap = "round"; ctx.lineJoin = "round";
                    ctx.beginPath();
                    ctx.moveTo(116, 4); ctx.lineTo(6, 6); ctx.lineTo(8, 24); ctx.lineTo(144, 22);
                    ctx.moveTo(152, 4); ctx.lineTo(174, 4); ctx.lineTo(172, 22); ctx.lineTo(158, 22);
                    ctx.stroke();

                    let fillW = Math.round((width - 20) * Math.max(0, Math.min(1, root.completionRatio)));
                    ctx.strokeStyle = root.colBlueInk; ctx.lineWidth = 2.6;
                    ctx.beginPath();
                    for (let x = 14; x < 14 + fillW; x += 8) {
                        ctx.moveTo(x - 3, 21);
                        ctx.lineTo(x + 3, 8);
                    }
                    ctx.stroke();
                }
            }
        }
    }
}
