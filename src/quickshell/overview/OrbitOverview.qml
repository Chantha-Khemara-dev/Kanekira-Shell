import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../"

PanelWindow {
    id: orbitWin

    screen: OrbitOverviewController.screen

    WlrLayershell.namespace: "serp-orbit-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: true
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    readonly property bool isOpen: OrbitOverviewController.isVisible
    visible: orbitWin.isOpen || rootContainer.opacity > 0.01

    mask: Region {
        item: orbitWin.isOpen ? rootContainer : null
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    // ── Persistent Orbit Studio Settings ──
    property string layoutMode: "gallery"   // stage | orbit | horizon | gallery | deck | atlas
    property string profile: "Balanced"     // Balanced | Classic | Spatial | Minimal | Cinematic
    property int maxVisibleWs: 5            // 3 | 5 | 7
    property int coreSizePct: 48            // 32..62
    property int satSizePct: 42             // 24..55
    property string labelMode: "number"     // number | name | workspace | off
    property bool studioOpen: false
    property bool inspectorOpen: true
    property bool unsavedChanges: false

    readonly property string configPath: Quickshell.env("HOME") + "/.cache/serpantinum/orbit-studio.json"
    readonly property color blueAccent: "#58a6ff"

    FileView {
        id: studioCfgFile
        path: orbitWin.configPath
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                if (d.layoutMode) orbitWin.layoutMode = String(d.layoutMode);
                if (d.profile) orbitWin.profile = String(d.profile);
                if (d.maxVisibleWs) orbitWin.maxVisibleWs = Number(d.maxVisibleWs);
                if (d.coreSizePct) orbitWin.coreSizePct = Number(d.coreSizePct);
                if (d.satSizePct) orbitWin.satSizePct = Number(d.satSizePct);
                if (d.labelMode) orbitWin.labelMode = String(d.labelMode);
                orbitWin.unsavedChanges = false;
            } catch (e) {}
        }
    }

    function saveStudioConfig() {
        const payload = JSON.stringify({
            layoutMode: orbitWin.layoutMode,
            profile: orbitWin.profile,
            maxVisibleWs: orbitWin.maxVisibleWs,
            coreSizePct: orbitWin.coreSizePct,
            satSizePct: orbitWin.satSizePct,
            labelMode: orbitWin.labelMode
        }, null, 2);
        studioCfgFile.setText(payload + "\n");
        orbitWin.unsavedChanges = false;
    }

    function applyProfile(name) {
        orbitWin.profile = name;
        if (name === "Balanced") { orbitWin.coreSizePct = 48; orbitWin.satSizePct = 42; }
        else if (name === "Classic") { orbitWin.coreSizePct = 44; orbitWin.satSizePct = 38; }
        else if (name === "Spatial") { orbitWin.coreSizePct = 52; orbitWin.satSizePct = 44; }
        else if (name === "Minimal") { orbitWin.coreSizePct = 42; orbitWin.satSizePct = 34; }
        else if (name === "Cinematic") { orbitWin.coreSizePct = 56; orbitWin.satSizePct = 40; }
        orbitWin.unsavedChanges = true;
    }

    function resetStudioDefaults() {
        orbitWin.layoutMode = "gallery";
        orbitWin.profile = "Balanced";
        orbitWin.maxVisibleWs = 5;
        orbitWin.coreSizePct = 48;
        orbitWin.satSizePct = 42;
        orbitWin.labelMode = "number";
        orbitWin.unsavedChanges = true;
    }

    // ── Live Niri State ──
    property var workspacesList: []
    property int selectedWsIndex: 0
    property string wallpaperPath: ""
    property int previewRev: 0
    property string searchQuery: ""

    readonly property var currentWs: (workspacesList.length > selectedWsIndex && selectedWsIndex >= 0)
        ? workspacesList[selectedWsIndex]
        : null

    function windowMatches(win) {
        if (!searchQuery || searchQuery.trim() === "") return true;
        const q = searchQuery.trim().toLowerCase();
        const t = String(win.title || "").toLowerCase();
        const a = String(win.app_id || "").toLowerCase();
        return t.indexOf(q) !== -1 || a.indexOf(q) !== -1;
    }

    function firstMatchedWindow() {
        if (!searchQuery || searchQuery.trim() === "") return null;
        for (let i = 0; i < workspacesList.length; i++) {
            const wins = workspacesList[i].windows || [];
            for (let j = 0; j < wins.length; j++) {
                if (windowMatches(wins[j])) return wins[j];
            }
        }
        return null;
    }

    function closeWindowById(winId) {
        Quickshell.execDetached(["niri", "msg", "action", "close-window", "--id", String(winId)]);
        closeRefreshTimer.restart();
    }

    function targetWindowInCurrentWs() {
        if (!currentWs || !currentWs.windows || currentWs.windows.length === 0) return null;
        for (let i = 0; i < currentWs.windows.length; i++) {
            if (currentWs.windows[i].is_focused) return currentWs.windows[i];
        }
        return currentWs.windows[0];
    }

    property string pendingAction: ""
    function launchPanelAfterHide(actionName) {
        pendingAction = actionName;
        OrbitOverviewController.hide();
        panelLaunchTimer.restart();
    }

    Timer {
        id: panelLaunchTimer
        interval: 60
        repeat: false
        onTriggered: {
            const act = orbitWin.pendingAction;
            orbitWin.pendingAction = "";
            if (act === "clipboard") ClipboardController.show(orbitWin.screen);
            else if (act === "launcher") LauncherController.show(orbitWin.screen);
            else if (act === "dashboard") DashboardController.show(orbitWin.screen);
        }
    }

    Timer {
        id: closeRefreshTimer
        interval: 160
        repeat: false
        onTriggered: {
            if (orbitWin.isOpen) {
                instantProc.running = false;
                instantProc.running = true;
            }
        }
    }

    IpcHandler {
        target: "orbit"
        function toggle(): void { OrbitOverviewController.toggle(); }
        function open(): void { OrbitOverviewController.show(); }
        function close(): void { OrbitOverviewController.hide(); }
        function studio(): void {
            orbitWin.studioOpen = true;
            orbitWin.inspectorOpen = true;
            OrbitOverviewController.show();
        }
    }

    onIsOpenChanged: {
        if (isOpen) {
            searchQuery = "";
            instantProc.running = false;
            instantProc.running = true;
            NotificationManager.suppressScreenshots = true;
            refreshProc.running = false;
            refreshProc.running = true;
        }
    }

    // ── Unified 6-Layout Spatial Geometry Engine ──
    function cardGeometry(idx) {
        const aw = stageArea.width;
        const ah = stageArea.height;
        const total = workspacesList.length;
        if (aw <= 0 || ah <= 0 || total === 0) {
            return { x: 0, y: 0, w: 200, h: 120, z: 1, opacity: 0 };
        }

        const rel = idx - selectedWsIndex;
        const absRel = Math.abs(rel);
        const maxSide = Math.floor((maxVisibleWs - 1) / 2);
        const cx = aw / 2;
        const cy = ah / 2;
        const aspect = 16.0 / 9.5;

        const coreW = Math.min(aw * 0.56, Math.max(s(320), aw * (coreSizePct / 100.0)));
        const coreH = Math.min(ah * 0.72, coreW / aspect);
        const satScale = satSizePct / Math.max(1, coreSizePct);
        const satW = Math.max(s(170), coreW * satScale * 0.68);
        const satH = satW / aspect;
        const gap = s(18);

        if (layoutMode === "stage") {
            const cardW = Math.min(s(360), Math.max(s(220), (aw - gap * (Math.min(total, maxVisibleWs) + 1)) / Math.min(total, maxVisibleWs)));
            const cardH = Math.min(ah * 0.58, cardW / aspect);
            const vis = absRel <= maxSide ? 1.0 : 0.0;
            return {
                x: cx + rel * (cardW + gap) - cardW / 2,
                y: cy - cardH / 2,
                w: cardW,
                h: cardH,
                z: rel === 0 ? 20 : 10 - absRel,
                opacity: vis
            };
        }

        if (layoutMode === "orbit") {
            if (rel === 0) {
                return { x: cx - coreW / 2, y: cy - coreH / 2, w: coreW, h: coreH, z: 20, opacity: 1.0 };
            }
            const stepW = satW * Math.pow(0.88, Math.max(0, absRel - 1));
            const stepH = stepW / aspect;
            const sign = rel < 0 ? -1 : 1;
            let offsetX = sign * (coreW / 2 + gap + stepW / 2);
            if (absRel > 1) {
                offsetX += sign * (absRel - 1) * (stepW + gap * 0.8);
            }
            return {
                x: cx + offsetX - stepW / 2,
                y: cy - stepH / 2,
                w: stepW,
                h: stepH,
                z: 15 - absRel,
                opacity: absRel <= maxSide ? Math.max(0.5, 1.0 - absRel * 0.16) : 0.0
            };
        }

        if (layoutMode === "horizon") {
            if (rel === 0) {
                const topY = Math.max(s(12), cy - (coreH + satH * 0.85 + gap) / 2);
                return { x: cx - coreW / 2, y: topY, w: coreW, h: coreH, z: 20, opacity: 1.0 };
            }
            const others = [];
            for (let i = 0; i < total; i++) if (i !== selectedWsIndex) others.push(i);
            const pos = others.indexOf(idx);
            const rowW = Math.min(s(240), satW * 0.92);
            const rowH = rowW / aspect;
            const totalRowW = others.length * rowW + Math.max(0, others.length - 1) * gap;
            const startX = cx - totalRowW / 2;
            const topY = Math.max(s(12), cy - (coreH + rowH + gap) / 2);
            return {
                x: startX + pos * (rowW + gap),
                y: topY + coreH + gap,
                w: rowW,
                h: rowH,
                z: 10,
                opacity: pos < maxVisibleWs ? 1.0 : 0.0
            };
        }

        if (layoutMode === "gallery") {
            if (rel === 0) {
                return { x: cx - coreW / 2, y: cy - coreH / 2, w: coreW, h: coreH, z: 20, opacity: 1.0 };
            }
            if (rel < 0) {
                const leftW = satW * 0.9;
                const leftH = leftW / aspect;
                return {
                    x: cx - coreW / 2 - gap - leftW - (absRel - 1) * (leftW + gap),
                    y: cy - leftH / 2,
                    w: leftW,
                    h: leftH,
                    z: 12 - absRel,
                    opacity: absRel <= 2 ? 0.92 : 0.0
                };
            }
            // Right-side vertical stack of upcoming workspaces
            const stackW = satW * 0.92;
            const stackH = stackW / aspect;
            const stackX = cx + coreW / 2 + gap;
            const stackSlot = rel - 1;
            const totalStackH = Math.min(2, total - selectedWsIndex - 1) * stackH + gap;
            const stackTop = cy - totalStackH / 2;
            return {
                x: stackX + Math.floor(stackSlot / 2) * (stackW + gap),
                y: stackTop + (stackSlot % 2) * (stackH + gap),
                w: stackW,
                h: stackH,
                z: 12 - stackSlot,
                opacity: stackSlot < 4 ? 0.96 : 0.0
            };
        }

        if (layoutMode === "deck") {
            if (rel === 0) {
                return { x: cx - coreW / 2, y: cy - coreH / 2, w: coreW, h: coreH, z: 25, opacity: 1.0 };
            }
            const deckW = satW * Math.pow(0.86, Math.max(0, absRel - 1));
            const deckH = deckW / aspect;
            const sign = rel < 0 ? -1 : 1;
            const peek = coreW * 0.44 + (absRel - 1) * (deckW * 0.48);
            return {
                x: cx + sign * peek - deckW / 2,
                y: cy - deckH / 2 - absRel * s(8),
                w: deckW,
                h: deckH,
                z: 20 - absRel * 4,
                opacity: absRel <= maxSide ? Math.max(0.55, 1.0 - absRel * 0.16) : 0.0
            };
        }

        // atlas (3-column grid)
        const cols = 3;
        const rows = Math.ceil(total / cols);
        const gridW = Math.min(s(320), (aw - gap * (cols + 1)) / cols);
        const gridH = Math.min((ah - gap * (rows + 1)) / Math.max(1, rows), gridW / aspect);
        const r = Math.floor(idx / cols);
        const c = idx % cols;
        const rowCount = Math.min(cols, total - r * cols);
        const rowTotalW = rowCount * gridW + (rowCount - 1) * gap;
        const totalGridH = rows * gridH + (rows - 1) * gap;
        const startX = cx - rowTotalW / 2;
        const startY = cy - totalGridH / 2;
        return {
            x: startX + c * (gridW + gap),
            y: startY + r * (gridH + gap),
            w: gridW,
            h: gridH,
            z: rel === 0 ? 15 : 10,
            opacity: 1.0
        };
    }

    function workspaceLabelText(wsData) {
        if (labelMode === "number") return String(wsData.idx);
        if (labelMode === "name") return wsData.name ? String(wsData.name) : ("WS " + wsData.idx);
        if (labelMode === "workspace") return "Workspace " + wsData.idx;
        return "";
    }

    // ── Phase 1: Instant (<30ms) read of Niri workspaces, windows, and cached PNG previews ──
    Process {
        id: instantProc
        command: [
            "python3", "-c",
            "import json, os, glob, subprocess\n" +
            "pdir = os.path.expanduser('~/.cache/inir/window-previews')\n" +
            "ws = json.loads(subprocess.check_output(['niri', 'msg', '-j', 'workspaces'], text=True))\n" +
            "wins = json.loads(subprocess.check_output(['niri', 'msg', '-j', 'windows'], text=True))\n" +
            "ws.sort(key=lambda w: w.get('idx', 0))\n" +
            "wp = ''\n" +
            "for f in sorted(glob.glob(os.path.expanduser('~/.cache/serpantinum/wallpaper/current_*'))):\n" +
            "    if f.endswith(('_name', '.png', '.jpg', '.json')) or 'search_session' in f:\n" +
            "        continue\n" +
            "    try:\n" +
            "        val = open(f, 'r', errors='ignore').read().strip()\n" +
            "        if val and os.path.isfile(val) and not val.lower().endswith(('.mp4', '.webm', '.mkv', '.mov')):\n" +
            "            wp = val\n" +
            "            break\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "if not wp:\n" +
            "    for f in sorted(glob.glob(os.path.expanduser('~/.cache/serpantinum/wallpaper/*'))):\n" +
            "        if f.lower().endswith(('.jpg', '.jpeg', '.png')) and os.path.isfile(f):\n" +
            "            wp = f\n" +
            "            break\n" +
            "by_ws = {w['id']: [] for w in ws}\n" +
            "for w in wins:\n" +
            "    wid_ws = w.get('workspace_id')\n" +
            "    pfile = os.path.join(pdir, f\"window-{w['id']}.png\")\n" +
            "    if wid_ws in by_ws:\n" +
            "        by_ws[wid_ws].append({\n" +
            "            'id': w['id'],\n" +
            "            'title': w.get('title') or w.get('app_id') or 'Window',\n" +
            "            'app_id': w.get('app_id') or '',\n" +
            "            'is_focused': bool(w.get('is_focused', False)),\n" +
            "            'preview': pfile if os.path.exists(pfile) else ''\n" +
            "        })\n" +
            "out_ws = []\n" +
            "for w in ws:\n" +
            "    wlist = by_ws.get(w['id'], [])\n" +
            "    out_ws.append({\n" +
            "        'id': w['id'],\n" +
            "        'idx': w.get('idx', 1),\n" +
            "        'name': w.get('name') or '',\n" +
            "        'is_active': bool(w.get('is_active') or w.get('is_focused')),\n" +
            "        'windows': wlist\n" +
            "    })\n" +
            "print(json.dumps({'wallpaper': wp, 'workspaces': out_ws}))"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    orbitWin.wallpaperPath = data.wallpaper || "";
                    orbitWin.workspacesList = data.workspaces || [];
                    orbitWin.previewRev += 1;
                    let activeIdx = 0;
                    for (let i = 0; i < orbitWin.workspacesList.length; i++) {
                        if (orbitWin.workspacesList[i].is_active) {
                            activeIdx = i;
                            break;
                        }
                    }
                    orbitWin.selectedWsIndex = activeIdx;
                } catch (e) {}
            }
        }
    }

    // Phase 2: Async background refresh of window PNG previews (zero open delay)
    Process {
        id: refreshProc
        command: ["bash", Quickshell.env("HOME") + "/.config/quickshell/inir/scripts/capture-windows.sh", "--all"]
        onExited: {
            NotificationManager.suppressScreenshots = false;
            NotificationManager.suppressScreenshotsUntilMs = Date.now() + 2500;
            if (orbitWin.isOpen) {
                instantProc.running = false;
                instantProc.running = true;
            }
        }
    }

    Rectangle {
        id: rootContainer
        anchors.fill: parent
        color: Qt.rgba(0.03, 0.03, 0.05, orbitWin.profile === "Cinematic" ? 0.54 : 0.40)
        opacity: orbitWin.isOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        MouseArea {
            anchors.fill: parent
            onClicked: OrbitOverviewController.hide()
        }

        FocusScope {
            id: keyScope
            anchors.fill: parent
            focus: orbitWin.isOpen

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) {
                    if (orbitWin.searchQuery !== "") {
                        orbitWin.searchQuery = "";
                    } else if (orbitWin.studioOpen) {
                        orbitWin.studioOpen = false;
                    } else {
                        OrbitOverviewController.hide();
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Left) {
                    if (orbitWin.workspacesList.length > 0) {
                        orbitWin.selectedWsIndex = (orbitWin.selectedWsIndex + orbitWin.workspacesList.length - 1) % orbitWin.workspacesList.length;
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                    if (orbitWin.workspacesList.length > 0) {
                        orbitWin.selectedWsIndex = (orbitWin.selectedWsIndex + 1) % orbitWin.workspacesList.length;
                    }
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    const matched = orbitWin.firstMatchedWindow();
                    if (matched) {
                        Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(matched.id)]);
                    } else if (orbitWin.currentWs) {
                        Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(orbitWin.currentWs.idx)]);
                    }
                    OrbitOverviewController.hide();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Backspace) {
                    if (orbitWin.searchQuery.length > 0) {
                        orbitWin.searchQuery = orbitWin.searchQuery.slice(0, -1);
                    }
                    event.accepted = true;
                } else if (event.text && event.text.length > 0 && event.text >= " " && !(event.modifiers & Qt.ControlModifier) && !(event.modifiers & Qt.AltModifier)) {
                    orbitWin.searchQuery += event.text;
                    event.accepted = true;
                }
            }
        }

        // ── Top "Orbit Studio" Pill Bar ──
        Rectangle {
            id: studioTopBar
            visible: orbitWin.studioOpen
            anchors.top: parent.top
            anchors.topMargin: orbitWin.s(18)
            anchors.horizontalCenter: parent.horizontalCenter
            z: 50
            height: orbitWin.s(46)
            width: studioTopRow.implicitWidth + orbitWin.s(22)
            radius: orbitWin.s(23)
            color: Qt.rgba(0.09, 0.10, 0.12, 0.92)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            MouseArea { anchors.fill: parent }

            RowLayout {
                id: studioTopRow
                anchors.centerIn: parent
                spacing: orbitWin.s(10)

                // Title badge
                RowLayout {
                    spacing: orbitWin.s(8)
                    Rectangle {
                        width: orbitWin.s(26)
                        height: orbitWin.s(26)
                        radius: orbitWin.s(13)
                        color: Qt.rgba(orbitWin.blueAccent.r, orbitWin.blueAccent.g, orbitWin.blueAccent.b, 0.22)
                        Text {
                            anchors.centerIn: parent
                            text: "󰖯"
                            color: orbitWin.blueAccent
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: orbitWin.s(13)
                        }
                    }
                    Column {
                        spacing: -1
                        Text {
                            text: "Orbit Studio"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: orbitWin.s(11.5)
                            font.bold: true
                        }
                        Text {
                            text: orbitWin.unsavedChanges ? "Unsaved · Live preview" : "Saved · Live"
                            color: orbitWin.unsavedChanges ? orbitWin.blueAccent : ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: orbitWin.s(9)
                        }
                    }
                }

                Rectangle { width: 1; height: orbitWin.s(22); color: Qt.rgba(1, 1, 1, 0.12) }

                // 6 Layout Mode Pills
                RowLayout {
                    spacing: orbitWin.s(4)
                    Repeater {
                        model: [
                            { id: "stage",   label: "Stage" },
                            { id: "orbit",   label: "Orbit" },
                            { id: "horizon", label: "Horizon" },
                            { id: "gallery", label: "Gallery" },
                            { id: "deck",    label: "Deck" },
                            { id: "atlas",   label: "Atlas" }
                        ]
                        Rectangle {
                            id: layoutPill
                            required property var modelData
                            readonly property bool active: orbitWin.layoutMode === modelData.id
                            height: orbitWin.s(28)
                            width: layoutLbl.implicitWidth + orbitWin.s(18)
                            radius: orbitWin.s(14)
                            color: active ? orbitWin.blueAccent : (layoutHover.containsMouse ? Qt.rgba(1, 1, 1, 0.10) : "transparent")
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Text {
                                id: layoutLbl
                                anchors.centerIn: parent
                                text: layoutPill.modelData.label
                                color: layoutPill.active ? "#0b111a" : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: orbitWin.s(11)
                                font.bold: layoutPill.active
                            }
                            MouseArea {
                                id: layoutHover
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    orbitWin.layoutMode = layoutPill.modelData.id;
                                    orbitWin.unsavedChanges = true;
                                }
                            }
                        }
                    }
                }

                Rectangle { width: 1; height: orbitWin.s(22); color: Qt.rgba(1, 1, 1, 0.12) }

                // Reset, Inspector Toggle, Done/Save
                RowLayout {
                    spacing: orbitWin.s(6)

                    Rectangle {
                        width: orbitWin.s(28); height: orbitWin.s(28); radius: orbitWin.s(14)
                        color: resetMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
                        Text { anchors.centerIn: parent; text: "󰑐"; color: ThemeBackend.text; font.family: ThemeBackend.iconFont; font.pixelSize: orbitWin.s(14) }
                        MouseArea { id: resetMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: orbitWin.resetStudioDefaults() }
                    }

                    Rectangle {
                        width: orbitWin.s(28); height: orbitWin.s(28); radius: orbitWin.s(14)
                        color: orbitWin.inspectorOpen ? Qt.rgba(orbitWin.blueAccent.r, orbitWin.blueAccent.g, orbitWin.blueAccent.b, 0.25) : "transparent"
                        Text { anchors.centerIn: parent; text: "󰒓"; color: orbitWin.inspectorOpen ? orbitWin.blueAccent : ThemeBackend.text; font.family: ThemeBackend.iconFont; font.pixelSize: orbitWin.s(14) }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: orbitWin.inspectorOpen = !orbitWin.inspectorOpen }
                    }

                    Rectangle {
                        width: orbitWin.s(28); height: orbitWin.s(28); radius: orbitWin.s(14)
                        color: Qt.rgba(orbitWin.blueAccent.r, orbitWin.blueAccent.g, orbitWin.blueAccent.b, 0.85)
                        Text { anchors.centerIn: parent; text: "✓"; color: "#0b111a"; font.pixelSize: orbitWin.s(13); font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                orbitWin.saveStudioConfig();
                                orbitWin.studioOpen = false;
                            }
                        }
                    }
                }
            }
        }

        // ── Live Type-to-Search Pill ──
        Rectangle {
            visible: orbitWin.searchQuery !== ""
            anchors.top: parent.top
            anchors.topMargin: orbitWin.studioOpen ? orbitWin.s(74) : orbitWin.s(28)
            anchors.horizontalCenter: parent.horizontalCenter
            z: 50
            height: orbitWin.s(36)
            width: Math.max(orbitWin.s(180), searchRow.implicitWidth + orbitWin.s(24))
            radius: orbitWin.s(18)
            color: Qt.rgba(0.11, 0.11, 0.14, 0.92)
            border.width: 1
            border.color: orbitWin.blueAccent

            RowLayout {
                id: searchRow
                anchors.centerIn: parent
                spacing: orbitWin.s(8)
                Text { text: "󰍉"; color: orbitWin.blueAccent; font.family: ThemeBackend.iconFont; font.pixelSize: orbitWin.s(14) }
                Text { text: orbitWin.searchQuery; color: ThemeBackend.text; font.family: ThemeBackend.fontFamily; font.pixelSize: orbitWin.s(12.5); font.bold: true }
            }
        }

        // ── Spatial Workspace Stage ──
        Item {
            id: stageArea
            anchors.left: parent.left
            anchors.leftMargin: orbitWin.s(24)
            anchors.right: (orbitWin.studioOpen && orbitWin.inspectorOpen) ? inspectorPanel.left : parent.right
            anchors.rightMargin: orbitWin.s(20)
            anchors.top: parent.top
            anchors.topMargin: orbitWin.studioOpen ? orbitWin.s(76) : orbitWin.s(36)
            anchors.bottom: bottomToolbar.top
            anchors.bottomMargin: orbitWin.s(18)

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (event) => {
                    if (orbitWin.workspacesList.length === 0) return;
                    const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                    if (delta < 0) {
                        orbitWin.selectedWsIndex = Math.min(orbitWin.workspacesList.length - 1, orbitWin.selectedWsIndex + 1);
                    } else if (delta > 0) {
                        orbitWin.selectedWsIndex = Math.max(0, orbitWin.selectedWsIndex - 1);
                    }
                }
            }

            Repeater {
                model: orbitWin.workspacesList

                Rectangle {
                    id: wsCard
                    required property var modelData
                    required property int index

                    readonly property var geo: orbitWin.cardGeometry(index)
                    readonly property bool isSelected: index === orbitWin.selectedWsIndex
                    readonly property var wins: modelData.windows || []

                    x: geo.x
                    y: geo.y
                    width: geo.w
                    height: geo.h
                    z: geo.z
                    opacity: geo.opacity
                    visible: opacity > 0.02

                    radius: orbitWin.profile === "Minimal" ? orbitWin.s(10) : orbitWin.s(16)
                    color: Qt.rgba(0.11, 0.12, 0.15, 0.94)
                    border.width: isSelected ? 2 : 1
                    border.color: isSelected ? orbitWin.blueAccent : Qt.rgba(1, 1, 1, 0.16)
                    clip: true

                    scale: orbitWin.isOpen ? 1.0 : 0.92
                    Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                    Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                    Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                    Behavior on height { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                    Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: 280; easing.type: Easing.OutExpo } }
                    Behavior on border.color { ColorAnimation { duration: 180 } }

                    Image {
                        anchors.fill: parent
                        source: orbitWin.wallpaperPath ? ("file://" + orbitWin.wallpaperPath) : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: orbitWin.wallpaperPath !== ""
                        opacity: 0.72
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Qt.rgba(0.05, 0.06, 0.09, 0.24)
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!wsCard.isSelected) {
                                orbitWin.selectedWsIndex = wsCard.index;
                            } else {
                                Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(wsCard.modelData.idx)]);
                                OrbitOverviewController.hide();
                            }
                        }
                    }

                    // Windows side-by-side inside the workspace card
                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: orbitWin.s(8)
                        spacing: orbitWin.s(6)
                        visible: wsCard.wins.length > 0

                        Repeater {
                            model: wsCard.wins.slice(0, 4)

                            Rectangle {
                                id: winTile
                                required property var modelData
                                readonly property bool matched: orbitWin.windowMatches(modelData)

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: orbitWin.s(10)
                                color: Qt.rgba(0.08, 0.09, 0.11, 0.78)
                                border.width: (orbitWin.searchQuery !== "" && matched) || modelData.is_focused ? 1.5 : 1
                                border.color: (orbitWin.searchQuery !== "" && matched) || modelData.is_focused
                                    ? orbitWin.blueAccent
                                    : Qt.rgba(1, 1, 1, 0.14)
                                opacity: matched ? 1.0 : 0.25
                                scale: winMouse.containsMouse ? 1.02 : 1.0
                                clip: true

                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 160 } }

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: orbitWin.s(2)
                                    source: winTile.modelData.preview ? ("file://" + winTile.modelData.preview + "?v=" + orbitWin.previewRev) : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    cache: false
                                }

                                MouseArea {
                                    id: winMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (mouse) => {
                                        if (mouse.button === Qt.MiddleButton) {
                                            orbitWin.closeWindowById(winTile.modelData.id);
                                        } else {
                                            Quickshell.execDetached(["niri", "msg", "action", "focus-window", "--id", String(winTile.modelData.id)]);
                                            OrbitOverviewController.hide();
                                        }
                                    }
                                }

                                // Hover window title badge (bottom)
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.margins: orbitWin.s(6)
                                    height: orbitWin.s(22)
                                    radius: orbitWin.s(8)
                                    color: Qt.rgba(0.04, 0.04, 0.06, 0.85)
                                    opacity: winMouse.containsMouse ? 1.0 : 0.0
                                    visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: 130 } }

                                    Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: orbitWin.s(8)
                                        anchors.rightMargin: orbitWin.s(8)
                                        verticalAlignment: Text.AlignVCenter
                                        text: winTile.modelData.title
                                        color: ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: orbitWin.s(10)
                                        elide: Text.ElideRight
                                    }
                                }

                                // Hover close button (top-right)
                                Rectangle {
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.margins: orbitWin.s(6)
                                    width: orbitWin.s(22)
                                    height: orbitWin.s(22)
                                    radius: orbitWin.s(11)
                                    color: winCloseMouse.containsMouse ? ThemeBackend.red : Qt.rgba(0.06, 0.06, 0.08, 0.85)
                                    opacity: (winMouse.containsMouse || winCloseMouse.containsMouse) ? 1.0 : 0.0
                                    visible: opacity > 0.01
                                    Behavior on opacity { NumberAnimation { duration: 130 } }

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✕"
                                        color: winCloseMouse.containsMouse ? ThemeBackend.crust : ThemeBackend.text
                                        font.pixelSize: orbitWin.s(10)
                                        font.bold: true
                                    }

                                    MouseArea {
                                        id: winCloseMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: orbitWin.closeWindowById(winTile.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // Top-left Workspace Corner Label Pill (matching screenshots)
                    Rectangle {
                        visible: orbitWin.labelMode !== "off"
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: orbitWin.s(10)
                        height: orbitWin.s(22)
                        width: wsCornerRow.implicitWidth + orbitWin.s(12)
                        radius: orbitWin.s(11)
                        color: Qt.rgba(0.05, 0.06, 0.08, 0.82)
                        border.width: 1
                        border.color: wsCard.isSelected ? Qt.rgba(orbitWin.blueAccent.r, orbitWin.blueAccent.g, orbitWin.blueAccent.b, 0.6) : Qt.rgba(1, 1, 1, 0.14)

                        RowLayout {
                            id: wsCornerRow
                            anchors.centerIn: parent
                            spacing: orbitWin.s(5)
                            Rectangle {
                                visible: wsCard.isSelected
                                width: orbitWin.s(6); height: orbitWin.s(6); radius: orbitWin.s(3)
                                color: orbitWin.blueAccent
                            }
                            Text {
                                text: orbitWin.workspaceLabelText(wsCard.modelData)
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: orbitWin.s(10)
                                font.bold: true
                            }
                        }
                    }
                }
            }
        }

        // ── Right "Scene" Inspector Panel ──
        Rectangle {
            id: inspectorPanel
            visible: orbitWin.studioOpen && orbitWin.inspectorOpen
            anchors.top: parent.top
            anchors.topMargin: orbitWin.s(74)
            anchors.right: parent.right
            anchors.rightMargin: orbitWin.s(20)
            z: 50
            width: orbitWin.s(296)
            height: inspectorCol.implicitHeight + orbitWin.s(28)
            radius: orbitWin.s(18)
            color: Qt.rgba(0.09, 0.10, 0.12, 0.94)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: inspectorCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: orbitWin.s(14)
                spacing: orbitWin.s(12)

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Scene"
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: orbitWin.s(14)
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    Text {
                        text: "LIVE"
                        color: orbitWin.blueAccent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: orbitWin.s(10)
                        font.bold: true
                    }
                }

                // Orbit Profile
                Text {
                    text: "Orbit profile"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: orbitWin.s(10.5)
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: orbitWin.s(6)
                    rowSpacing: orbitWin.s(6)

                    Repeater {
                        model: ["Balanced", "Classic", "Spatial", "Minimal", "Cinematic"]
                        Rectangle {
                            id: profBtn
                            required property string modelData
                            readonly property bool active: orbitWin.profile === modelData
                            Layout.fillWidth: true
                            height: orbitWin.s(28)
                            radius: orbitWin.s(14)
                            color: active ? orbitWin.blueAccent : Qt.rgba(1, 1, 1, 0.08)

                            Text {
                                anchors.centerIn: parent
                                text: profBtn.modelData
                                color: profBtn.active ? "#0b111a" : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: orbitWin.s(10.5)
                                font.bold: profBtn.active
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: orbitWin.applyProfile(profBtn.modelData)
                            }
                        }
                    }
                }

                // Workspaces count (3 / 5 / 7)
                Text {
                    text: "Workspaces"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: orbitWin.s(10.5)
                    font.bold: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: orbitWin.s(6)
                    Repeater {
                        model: [3, 5, 7]
                        Rectangle {
                            id: wsCountBtn
                            required property int modelData
                            readonly property bool active: orbitWin.maxVisibleWs === modelData
                            Layout.fillWidth: true
                            height: orbitWin.s(28)
                            radius: orbitWin.s(14)
                            color: active ? orbitWin.blueAccent : Qt.rgba(1, 1, 1, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: String(wsCountBtn.modelData)
                                color: wsCountBtn.active ? "#0b111a" : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: orbitWin.s(11)
                                font.bold: wsCountBtn.active
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    orbitWin.maxVisibleWs = wsCountBtn.modelData;
                                    orbitWin.unsavedChanges = true;
                                }
                            }
                        }
                    }
                }

                // Core size & Satellite size sliders
                RowLayout {
                    Layout.fillWidth: true
                    spacing: orbitWin.s(10)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: orbitWin.s(4)
                        Text {
                            text: "Core size " + orbitWin.coreSizePct + "%"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: orbitWin.s(10)
                        }
                        Rectangle {
                            id: coreTrack
                            Layout.fillWidth: true
                            height: orbitWin.s(8)
                            radius: orbitWin.s(4)
                            color: Qt.rgba(1, 1, 1, 0.14)
                            Rectangle {
                                width: parent.width * ((orbitWin.coreSizePct - 32) / 30.0)
                                height: parent.height
                                radius: parent.radius
                                color: orbitWin.blueAccent
                            }
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -orbitWin.s(6)
                                cursorShape: Qt.PointingHandCursor
                                function setVal(mx) {
                                    const f = Math.max(0, Math.min(1, mx / coreTrack.width));
                                    orbitWin.coreSizePct = Math.round(32 + f * 30);
                                    orbitWin.unsavedChanges = true;
                                }
                                onPressed: (m) => setVal(m.x)
                                onPositionChanged: (m) => { if (pressed) setVal(m.x); }
                            }
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: orbitWin.s(4)
                        Text {
                            text: "Satellite size " + orbitWin.satSizePct + "%"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: orbitWin.s(10)
                        }
                        Rectangle {
                            id: satTrack
                            Layout.fillWidth: true
                            height: orbitWin.s(8)
                            radius: orbitWin.s(4)
                            color: Qt.rgba(1, 1, 1, 0.14)
                            Rectangle {
                                width: parent.width * ((orbitWin.satSizePct - 24) / 31.0)
                                height: parent.height
                                radius: parent.radius
                                color: orbitWin.blueAccent
                            }
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -orbitWin.s(6)
                                cursorShape: Qt.PointingHandCursor
                                function setVal(mx) {
                                    const f = Math.max(0, Math.min(1, mx / satTrack.width));
                                    orbitWin.satSizePct = Math.round(24 + f * 31);
                                    orbitWin.unsavedChanges = true;
                                }
                                onPressed: (m) => setVal(m.x)
                                onPositionChanged: (m) => { if (pressed) setVal(m.x); }
                            }
                        }
                    }
                }

                // Workspace label (Number / Name / Workspace / Off)
                Text {
                    text: "Workspace label"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: orbitWin.s(10.5)
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: orbitWin.s(6)
                    rowSpacing: orbitWin.s(6)

                    Repeater {
                        model: [
                            { id: "number",    label: "Number" },
                            { id: "name",      label: "Name" },
                            { id: "workspace", label: "Workspace" },
                            { id: "off",       label: "Off" }
                        ]
                        Rectangle {
                            id: lblBtn
                            required property var modelData
                            readonly property bool active: orbitWin.labelMode === modelData.id
                            Layout.fillWidth: true
                            height: orbitWin.s(28)
                            radius: orbitWin.s(14)
                            color: active ? orbitWin.blueAccent : Qt.rgba(1, 1, 1, 0.08)
                            Text {
                                anchors.centerIn: parent
                                text: lblBtn.modelData.label
                                color: lblBtn.active ? "#0b111a" : ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: orbitWin.s(10.5)
                                font.bold: lblBtn.active
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    orbitWin.labelMode = lblBtn.modelData.id;
                                    orbitWin.unsavedChanges = true;
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Bottom Floating Toolbar Pills ──
        RowLayout {
            id: bottomToolbar
            anchors.bottom: parent.bottom
            anchors.bottomMargin: orbitWin.s(22)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: orbitWin.s(10)
            z: 50

            transform: Translate {
                y: orbitWin.isOpen ? 0 : orbitWin.s(14)
                Behavior on y { NumberAnimation { duration: 300; easing.type: Easing.OutExpo } }
            }

            // Pill 1: Workspace Info + Orbit Studio Toggle
            Rectangle {
                height: orbitWin.s(42)
                implicitWidth: wsInfoRow.implicitWidth + orbitWin.s(20)
                radius: orbitWin.s(16)
                color: Qt.rgba(0.11, 0.11, 0.14, 0.90)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)

                MouseArea { anchors.fill: parent }

                RowLayout {
                    id: wsInfoRow
                    anchors.centerIn: parent
                    spacing: orbitWin.s(10)

                    Rectangle {
                        width: orbitWin.s(24); height: orbitWin.s(24); radius: orbitWin.s(12)
                        color: Qt.rgba(orbitWin.blueAccent.r, orbitWin.blueAccent.g, orbitWin.blueAccent.b, 0.25)
                        Text { anchors.centerIn: parent; text: "󰖯"; color: orbitWin.blueAccent; font.family: ThemeBackend.iconFont; font.pixelSize: orbitWin.s(12) }
                    }

                    Column {
                        spacing: -1
                        Text {
                            text: orbitWin.currentWs ? ("Workspace " + orbitWin.currentWs.idx) : "Workspace"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: orbitWin.s(11.5)
                            font.bold: true
                        }
                        Text {
                            text: "Core · " + (orbitWin.currentWs ? orbitWin.currentWs.windows.length : 0) + " windows"
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: orbitWin.s(9.5)
                        }
                    }

                    Rectangle {
                        width: orbitWin.s(28); height: orbitWin.s(28); radius: orbitWin.s(14)
                        color: orbitWin.studioOpen
                            ? Qt.rgba(orbitWin.blueAccent.r, orbitWin.blueAccent.g, orbitWin.blueAccent.b, 0.28)
                            : (studioBtnMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                        Text {
                            anchors.centerIn: parent
                            text: "󰒓"
                            color: orbitWin.studioOpen ? orbitWin.blueAccent : ThemeBackend.subtext0
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: orbitWin.s(14)
                        }
                        MouseArea {
                            id: studioBtnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                orbitWin.studioOpen = !orbitWin.studioOpen;
                                if (orbitWin.studioOpen) orbitWin.inspectorOpen = true;
                            }
                        }
                    }
                }
            }

            // Pill 2: Workspace & Window Actions
            Rectangle {
                height: orbitWin.s(42)
                implicitWidth: actionPillRow.implicitWidth + orbitWin.s(12)
                radius: orbitWin.s(16)
                color: Qt.rgba(0.11, 0.11, 0.14, 0.90)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)

                MouseArea { anchors.fill: parent }

                RowLayout {
                    id: actionPillRow
                    anchors.centerIn: parent
                    spacing: orbitWin.s(4)

                    Repeater {
                        model: [
                            { id: "prev",  icon: "󰅁", danger: false },
                            { id: "next",  icon: "󰅂", danger: false },
                            { id: "max",   icon: "󰊓", danger: false },
                            { id: "close", icon: "󰅖", danger: true }
                        ]

                        Rectangle {
                            id: actBtn
                            required property var modelData
                            width: orbitWin.s(30); height: orbitWin.s(30); radius: orbitWin.s(10)
                            color: actMouse.containsMouse
                                ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.75)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: actBtn.modelData.icon
                                color: actMouse.containsMouse ? (actBtn.modelData.danger ? ThemeBackend.red : ThemeBackend.text) : ThemeBackend.subtext0
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: orbitWin.s(15)
                            }

                            MouseArea {
                                id: actMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const k = actBtn.modelData.id;
                                    if (k === "prev" && orbitWin.workspacesList.length > 0) {
                                        orbitWin.selectedWsIndex = (orbitWin.selectedWsIndex + orbitWin.workspacesList.length - 1) % orbitWin.workspacesList.length;
                                        if (orbitWin.currentWs) Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(orbitWin.currentWs.idx)]);
                                    } else if (k === "next" && orbitWin.workspacesList.length > 0) {
                                        orbitWin.selectedWsIndex = (orbitWin.selectedWsIndex + 1) % orbitWin.workspacesList.length;
                                        if (orbitWin.currentWs) Quickshell.execDetached(["niri", "msg", "action", "focus-workspace", String(orbitWin.currentWs.idx)]);
                                    } else if (k === "max") {
                                        const w = orbitWin.targetWindowInCurrentWs();
                                        OrbitOverviewController.hide();
                                        if (w) Quickshell.execDetached(["bash", "-c", "niri msg action focus-window --id " + w.id + " && niri msg action maximize-column"]);
                                        else Quickshell.execDetached(["niri", "msg", "action", "maximize-column"]);
                                    } else if (k === "close") {
                                        const w = orbitWin.targetWindowInCurrentWs();
                                        if (w) orbitWin.closeWindowById(w.id);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Pill 3: Quick Tools
            Rectangle {
                height: orbitWin.s(42)
                implicitWidth: toolsRow.implicitWidth + orbitWin.s(12)
                radius: orbitWin.s(16)
                color: Qt.rgba(0.11, 0.11, 0.14, 0.90)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.12)

                MouseArea { anchors.fill: parent }

                RowLayout {
                    id: toolsRow
                    anchors.centerIn: parent
                    spacing: orbitWin.s(4)

                    Repeater {
                        model: [
                            { id: "clipboard", icon: "󰅌", accent: false },
                            { id: "launcher",  icon: "󰀻", accent: false },
                            { id: "dashboard", icon: "󰃭", accent: false }
                        ]

                        Rectangle {
                            id: toolBtn
                            required property var modelData
                            width: orbitWin.s(30); height: orbitWin.s(30); radius: orbitWin.s(10)
                            color: toolMouse.containsMouse
                                ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.75)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: toolBtn.modelData.icon
                                color: toolMouse.containsMouse ? (toolBtn.modelData.accent ? orbitWin.blueAccent : ThemeBackend.text) : ThemeBackend.subtext0
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: orbitWin.s(15)
                            }

                            MouseArea {
                                id: toolMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: orbitWin.launchPanelAfterHide(toolBtn.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
