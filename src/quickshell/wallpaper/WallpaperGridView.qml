import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Item {
    id: root
    required property var pickerRoot
    required property var wallModel
    property int currentIndex: 0
    property int scrollOffset: 0
    property string localQuery: ""

    function s(val) { return pickerRoot ? pickerRoot.s(val) : val; }

    property string sourceTab: "local" // "local" | "online"
    property string onlineCat: "4k"    // "4k" | "1080p" | "live" | "anime" | "aesthetic"
    property bool nsfwMode: false
    property int onlinePage: 1
    property bool onlineLoading: false
    property string onlineStatus: ""
    property var onlineItems: []
    property var fullPreviewItem: null

    readonly property string whCacheDir: (Quickshell.env("XDG_CACHE_HOME")
        || (Quickshell.env("HOME") + "/.cache")) + "/serpantinum/wallhaven"
    readonly property string whThumbDir: whCacheDir + "/thumbs"
    readonly property string whScript: (Quickshell.env("QS_WALLHAVEN_SCRIPT")
        || (Caching.serpantinumDir + "/../scripts/wallhaven_fetch"))

    property var filteredItems: []
    readonly property var activeItems: sourceTab === "online" ? onlineItems : filteredItems
    readonly property int cols: 5
    readonly property int rows: 4
    readonly property int pageSize: cols * rows
    readonly property int maxScrollOffset: Math.max(0, activeItems.length - pageSize)

    property bool imagesReady: false
    property bool preloadNear: false
    property bool animReady: false
    Timer {
        id: imageRenderDelay
        interval: 30
        running: true
        repeat: false
        onTriggered: {
            root.imagesReady = true;
            preloadNearTimer.restart();
            animReadyTimer.restart();
        }
    }
    Timer {
        id: preloadNearTimer
        interval: 220
        repeat: false
        onTriggered: root.preloadNear = true
    }
    Timer {
        id: animReadyTimer
        interval: 90
        repeat: false
        onTriggered: root.animReady = true
    }

    onVisibleChanged: {
        if (visible) {
            if (!imagesReady) {
                imageRenderDelay.restart();
            } else {
                preloadNearTimer.restart();
                animReadyTimer.restart();
            }
        }
    }

    property int animIndex: 0
    readonly property var animStyles: [
        { id: "snake", label: "Snake", icon: "󰓡" },
        { id: "normal_v", label: "Normal V", icon: "󰁅" },
        { id: "normal_h", label: "Normal H", icon: "󰁔" },
        { id: "zflow", label: "Z-Flow", icon: "󰁃" },
        { id: "spiral", label: "Spiral", icon: "󰑙" },
        { id: "vertical", label: "Columns", icon: "󰕮" },
        { id: "diagonal", label: "Diagonal", icon: "󰁌" },
        { id: "cascade", label: "Cascade", icon: "󰐊" },
        { id: "wave", label: "Bounce", icon: "󰕰" },
        { id: "zoom", label: "Zoom Pop", icon: "󰍉" }
    ]
    readonly property string currentAnimId: animStyles[animIndex].id

    // Clockwise 5x4 spiral order (20 cells)
    readonly property var spiralCoords: [
        [0,0],[0,1],[0,2],[0,3],[0,4],
        [1,4],[2,4],[3,4],
        [3,3],[3,2],[3,1],[3,0],
        [2,0],[1,0],
        [1,1],[1,2],[1,3],
        [2,3],[2,2],[2,1]
    ]
    // Anti-diagonal 5x4 order (20 cells)
    readonly property var diagCoords: [
        [0,0],
        [0,1],[1,0],
        [0,2],[1,1],[2,0],
        [0,3],[1,2],[2,1],[3,0],
        [0,4],[1,3],[2,2],[3,1],
        [1,4],[2,3],[3,2],
        [2,4],[3,3],
        [3,4]
    ]

    FileView {
        id: gridAnimStore
        path: Caching.getCacheDir("wallpaper") + "/grid_anim.txt"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            let raw = (typeof text === "function" ? text() : text) || "";
            let v = raw.trim();
            for (let i = 0; i < root.animStyles.length; i++) {
                if (root.animStyles[i].id === v) {
                    root.animIndex = i;
                    break;
                }
            }
        }
    }

    property bool _restoringState: false
    function saveGridState() {
        if (_restoringState) return;
        gridStateStore.setText(JSON.stringify({
            sourceTab: root.sourceTab,
            onlineCat: root.onlineCat,
            nsfwMode: root.nsfwMode
        }) + "\n");
    }

    FileView {
        id: gridStateStore
        path: Caching.getCacheDir("wallpaper") + "/grid_state.json"
        onLoaded: {
            let raw = (typeof text === "function" ? text() : text) || "";
            if (!raw.trim()) return;
            try {
                let d = JSON.parse(raw);
                root._restoringState = true;
                if (d.onlineCat) root.onlineCat = String(d.onlineCat);
                if (d.nsfwMode !== undefined) root.nsfwMode = !!d.nsfwMode;
                if (d.sourceTab === "online" || d.sourceTab === "local") root.sourceTab = d.sourceTab;
                root._restoringState = false;
                if (root.sourceTab === "online" && root.onlineItems.length === 0) {
                    root.fetchOnline(1, false);
                }
            } catch (e) {
                root._restoringState = false;
            }
        }
    }

    onSourceTabChanged: saveGridState()
    onOnlineCatChanged: saveGridState()
    onNsfwModeChanged: saveGridState()

    function slotToRow(slot) {
        if (slot < 0) return -0.35;
        if (slot >= pageSize) return rows - 0.65;
        let id = currentAnimId;
        if (id === "spiral") return spiralCoords[slot][0];
        if (id === "diagonal") return diagCoords[slot][0];
        if (id === "normal_h") {
            let c = Math.floor(slot / rows);
            return slot - c * rows;
        }
        if (id === "vertical") {
            let c = Math.floor(slot / rows);
            let p = slot - c * rows;
            return (c % 2 === 1) ? (rows - 1 - p) : p;
        }
        return Math.floor(slot / cols);
    }

    function slotToCol(slot) {
        if (slot < 0) return slotToCol(0);
        if (slot >= pageSize) return slotToCol(pageSize - 1);
        let id = currentAnimId;
        if (id === "spiral") return spiralCoords[slot][1];
        if (id === "diagonal") return diagCoords[slot][1];
        if (id === "vertical" || id === "normal_h") return Math.floor(slot / rows);
        let r = Math.floor(slot / cols);
        let p = slot - r * cols;
        if (id === "snake" || id === "wave") {
            return (r % 2 === 1) ? (cols - 1 - p) : p;
        }
        return p;
    }

    function gridToSlot(r, c) {
        let id = currentAnimId;
        if (id === "spiral") {
            for (let i = 0; i < spiralCoords.length; i++) {
                if (spiralCoords[i][0] === r && spiralCoords[i][1] === c) return i;
            }
            return -1;
        }
        if (id === "diagonal") {
            for (let i = 0; i < diagCoords.length; i++) {
                if (diagCoords[i][0] === r && diagCoords[i][1] === c) return i;
            }
            return -1;
        }
        if (id === "normal_h") {
            return c * rows + r;
        }
        if (id === "vertical") {
            let p = (c % 2 === 1) ? (rows - 1 - r) : r;
            return c * rows + p;
        }
        if (id === "snake" || id === "wave") {
            let p = (r % 2 === 1) ? (cols - 1 - c) : c;
            return r * cols + p;
        }
        return r * cols + c;
    }

    function cycleAnimStyle(delta) {
        animIndex = (animIndex + delta + animStyles.length) % animStyles.length;
        gridAnimStore.setText(currentAnimId + "\n");
    }

    function rebuildFiltered() {
        root.animReady = false;
        let out = [];
        if (!wallModel) {
            filteredItems = out;
            scrollOffset = 0;
            animReadyTimer.restart();
            return;
        }
        let q = (localQuery || "").trim().toLowerCase();
        for (let i = 0; i < wallModel.count; i++) {
            let item = wallModel.get(i);
            let fn = String(item.fileName || "");
            if (q !== "" && fn.toLowerCase().indexOf(q) === -1) continue;
            let isVid = (item.isVideo !== undefined && item.isVideo !== null)
                ? !!item.isVideo
                : (fn.toLowerCase().match(/\.(mp4|mkv|mov|webm)$/) !== null || fn.startsWith("000_"));
            out.push({
                fileName: fn,
                fileUrl: String(item.fileUrl || ""),
                posterUrl: String(item.posterUrl || ""),
                isVideo: isVid,
                sourceIndex: i
            });
        }
        filteredItems = out;
        if (currentIndex >= out.length) currentIndex = Math.max(0, out.length - 1);
        if (scrollOffset > Math.max(0, out.length - pageSize)) {
            scrollOffset = Math.max(0, out.length - pageSize);
        }
        animReadyTimer.restart();
    }

    onLocalQueryChanged: rebuildFiltered()
    Component.onCompleted: rebuildFiltered()

    Connections {
        target: root.wallModel
        function onCountChanged() { root.rebuildFiltered(); }
    }

    function ensureVisible(idx) {
        if (idx < scrollOffset) {
            scrollOffset = idx;
        } else if (idx >= scrollOffset + pageSize) {
            scrollOffset = Math.min(maxScrollOffset, idx - pageSize + 1);
        }
    }

    function step(delta) {
        if (activeItems.length === 0) return;
        currentIndex = Math.max(0, Math.min(activeItems.length - 1, currentIndex + delta));
        ensureVisible(currentIndex);
    }

    function stepRow(deltaRows) {
        step(deltaRows * cols);
    }

    function scrollBy(delta) {
        if (activeItems.length === 0) return;
        let stepMult = currentAnimId === "normal_v" ? cols : (currentAnimId === "normal_h" ? rows : 1);
        scrollOffset = Math.max(0, Math.min(maxScrollOffset, scrollOffset + delta * stepMult));
        if (sourceTab === "online" && !onlineLoading && delta > 0 && scrollOffset >= maxScrollOffset - cols) {
            fetchOnline(onlinePage + 1, true);
        }
    }

    function applyItem(item) {
        if (!item || !pickerRoot || pickerRoot.isApplying) return;
        if (item.isOnline) {
            downloadAndApplyOnline(item);
        } else {
            pickerRoot.applyWallpaper(item.fileName, item.isVideo);
        }
    }

    function applyCurrent() {
        if (currentIndex < 0 || currentIndex >= activeItems.length) return;
        applyItem(activeItems[currentIndex]);
    }

    property string onlineQuery: ""
    property string onlineSort: "date_added"

    function searchOnline(q) {
        onlineQuery = String(q || "").trim();
        fetchOnline(1, false);
    }

    property int _fetchSeq: 0

    function fetchOnline(pageNum, append) {
        let pg = pageNum || 1;
        onlinePage = pg;
        onlineLoading = true;
        onlineStatus = "Loading " + (onlineQuery !== "" ? onlineQuery : onlineCat) + "...";
        let prov = "wh_4k";
        let q = onlineQuery;
        let isLive = false;
        if (q === "") {
            if (onlineCat === "4k") { prov = "wh_4k"; q = ""; }
            else if (onlineCat === "1080p") { prov = "wh_1080"; q = ""; }
            else if (onlineCat === "live") { prov = "motionbgs"; isLive = true; if (root.nsfwMode) q = "anime girl"; }
            else if (onlineCat === "anime") { prov = "anime"; }
            else if (onlineCat === "aesthetic") { prov = "wallhaven"; q = root.nsfwMode ? "ecchi" : "aesthetic"; }
        } else if (onlineCat === "live") {
            prov = "motionbgs";
            isLive = true;
        } else if (onlineCat === "anime") {
            prov = "anime";
        } else {
            prov = "wallhaven";
        }

        root._fetchSeq += 1;
        const seq = root._fetchSeq;
        const cmd = [
            root.whScript,
            "--provider", prov,
            "--page", String(pg),
            "--query", q,
            "--sort", root.onlineSort,
            "--nsfw", root.nsfwMode ? "1" : "0",
            "--live", isLive ? "1" : "0",
            "--max-age", "600",
            "--cache-dir", root.whCacheDir,
            "--thumb-dir", root.whThumbDir
        ];

        if (whProc.running) {
            whProc.pendingCmd = cmd;
            whProc.pendingAppend = !!append;
            whProc.pendingSeq = seq;
            whProc.signal(15);
            return;
        }
        whProc.pendingCmd = null;
        whProc.appendMode = !!append;
        whProc.activeSeq = seq;
        whProc.command = cmd;
        whProc.running = true;
    }

    function downloadAndApplyOnline(item) {
        if (!item) return;
        let destDir = (pickerRoot && pickerRoot.srcDir)
            ? pickerRoot.srcDir
            : (Quickshell.env("HOME") + "/Pictures/Wallpapers");
        let safeId = String(item.id || "wp").replace(/[^a-zA-Z0-9_-]/g, "");
        let prefix = item.isVideo ? "live_" : "wh_";
        let isVid = item.isVideo ? "1" : "0";
        let primaryUrl = String(item.fileUrl || "");
        let ext = "jpg";
        let lowerUrl = primaryUrl.toLowerCase();
        if (lowerUrl.indexOf(".png") !== -1) ext = "png";
        else if (lowerUrl.indexOf(".webp") !== -1) ext = "webp";

        onlineStatus = "Downloading " + safeId + "...";
        const cmd = [
            "sh", "-c",
            "mkdir -p \"$1\"; " +
            "destv=\"$1/$2.mp4\"; desti=\"$1/$2.$7\"; " +
            "if [ \"$3\" = \"1\" ] && [ -s \"$destv\" ] && [ $(stat -c%s \"$destv\" 2>/dev/null || echo 0) -gt 45000 ]; then echo \"$destv\"; exit 0; fi; " +
            "if [ \"$3\" != \"1\" ] && [ -s \"$desti\" ] && [ $(stat -c%s \"$desti\" 2>/dev/null || echo 0) -gt 20000 ]; then echo \"$desti\"; exit 0; fi; " +
            "tmp=\"$1/$2.tmp\"; rm -f \"$tmp\"; " +
            "ua='Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0'; " +
            "fetch() { curl -fsSL -4 --http1.1 -A \"$ua\" --max-time 90 -o \"$tmp\" \"$1\" 2>/dev/null || curl -fsSL -A \"$ua\" --max-time 90 -o \"$tmp\" \"$1\" 2>/dev/null; }; " +
            "if [ \"$3\" = \"1\" ]; then " +
            "  for u in \"$4\" \"$5\"; do " +
            "    [ -n \"$u\" ] || continue; fetch \"$u\"; " +
            "    if [ -s \"$tmp\" ] && [ $(stat -c%s \"$tmp\" 2>/dev/null || echo 0) -gt 45000 ]; then mv -f \"$tmp\" \"$destv\"; echo \"$destv\"; exit 0; fi; " +
            "  done; " +
            "fi; " +
            "for u in \"$4\" \"$5\" \"$6\"; do " +
            "  [ -n \"$u\" ] || continue; fetch \"$u\"; " +
            "  if [ -s \"$tmp\" ] && [ $(stat -c%s \"$tmp\" 2>/dev/null || echo 0) -gt 20000 ]; then mv -f \"$tmp\" \"$desti\"; echo \"$desti\"; exit 0; fi; " +
            "done; " +
            "rm -f \"$tmp\"; exit 1",
            "sh", destDir, prefix + safeId, isVid, primaryUrl, String(item.fallbackUrl || ""), String(item.posterUrl || ""), ext
        ];

        if (dlProc.running) {
            dlProc.pendingCmd = cmd;
            dlProc.pendingIsVid = !!item.isVideo;
            dlProc.signal(15);
            return;
        }
        dlProc.pendingCmd = null;
        dlProc.isVid = !!item.isVideo;
        dlProc.destPath = "";
        dlProc.hasExited = false;
        dlProc.streamDone = false;
        dlProc.exitCode = -1;
        dlProc.command = cmd;
        dlProc.running = true;
    }

    Process {
        id: whProc
        property bool appendMode: false
        property int activeSeq: 0
        property var pendingCmd: null
        property bool pendingAppend: false
        property int pendingSeq: 0
        stdout: StdioCollector {
            onStreamFinished: {
                if (whProc.activeSeq !== root._fetchSeq) return;
                root.onlineLoading = false;
                root.onlineStatus = "";
                let raw = (text || "").trim();
                if (!raw) {
                    if (!whProc.appendMode && root.onlineItems.length === 0) {
                        root.onlineStatus = "No results";
                    }
                    return;
                }
                try {
                    let arr = JSON.parse(raw);
                    if (!Array.isArray(arr)) return;
                    let mapped = [];
                    for (let i = 0; i < arr.length; i++) {
                        let r = arr[i];
                        let vidUrl = String(r.video || "");
                        let vidPrev = String(r.videoPreview || vidUrl || "");
                        let vid = vidUrl !== "" || !!r.isVideo || String(r.path || "").toLowerCase().endsWith(".mp4");
                        mapped.push({
                            id: String(r.id || i),
                            fileName: String((r.id || "wall") + (r.res ? (" · " + r.res) : "")),
                            fileUrl: vid ? vidUrl : String(r.path || r.thumb || ""),
                            previewUrl: vid ? vidPrev : String(r.path || r.thumb || ""),
                            fallbackUrl: vid ? String(r.videoFallback || r.fallbackPath || "") : String(r.fallbackPath || r.thumb || ""),
                            // Image-only fallback (motion thumbs); fallbackUrl
                            // above may be a full video download URL and must
                            // never be handed to an Image element.
                            imgFallbackUrl: String(r.source || "") === "motionbgs" ? String(r.fallbackPath || "") : "",
                            posterUrl: String(r.smallThumb || r.thumb || ""),
                            isVideo: vid,
                            isOnline: true
                        });
                    }
                    if (whProc.appendMode) {
                        let seen = {};
                        for (let j = 0; j < root.onlineItems.length; j++) {
                            seen[root.onlineItems[j].id] = true;
                        }
                        let fresh = [];
                        for (let j = 0; j < mapped.length; j++) {
                            if (!seen[mapped[j].id]) {
                                seen[mapped[j].id] = true;
                                fresh.push(mapped[j]);
                            }
                        }
                        if (fresh.length > 0) {
                            root.onlineItems = root.onlineItems.concat(fresh);
                        }
                    } else {
                        root.onlineItems = mapped;
                        root.scrollOffset = 0;
                        root.currentIndex = 0;
                    }
                } catch (e) {
                    root.onlineStatus = "Fetch error";
                }
            }
        }
        onExited: {
            if (whProc.pendingCmd !== null) {
                const cmd = whProc.pendingCmd;
                const app = whProc.pendingAppend;
                const seq = whProc.pendingSeq;
                whProc.pendingCmd = null;
                whProc.appendMode = app;
                whProc.activeSeq = seq;
                whProc.command = cmd;
                whProc.running = true;
                return;
            }
            if (!whProc.running) root.onlineLoading = false;
        }
    }

    Process {
        id: dlProc
        property string destPath: ""
        property bool isVid: false
        property bool hasExited: false
        property bool streamDone: false
        property int exitCode: -1
        property var pendingCmd: null
        property bool pendingIsVid: false

        function tryFinish() {
            if (!hasExited || !streamDone) return;
            if (pendingCmd !== null) {
                const cmd = pendingCmd;
                const vid = pendingIsVid;
                pendingCmd = null;
                isVid = vid;
                destPath = "";
                hasExited = false;
                streamDone = false;
                exitCode = -1;
                command = cmd;
                running = true;
                return;
            }
            if (exitCode === 0 && destPath !== "") {
                root.onlineStatus = "Applied!";
                if (typeof Wallpaper !== "undefined") Wallpaper.setWallpaper("all", destPath, "fade");
                if (pickerRoot && typeof pickerRoot.triggerIndexer === "function") pickerRoot.triggerIndexer();
            } else {
                root.onlineStatus = "Download failed";
            }
        }

        stdout: StdioCollector {
            onStreamFinished: {
                let p = (text || "").trim().split("\n").pop().trim();
                if (p !== "") dlProc.destPath = p;
                dlProc.streamDone = true;
                dlProc.tryFinish();
            }
        }
        onExited: code => {
            dlProc.exitCode = code;
            dlProc.hasExited = true;
            dlProc.tryFinish();
        }
    }

    function focusSearch() {}

    property real _scrollAccum: 0
    readonly property real _scrollThreshold: root.s(40)
    Timer { id: scrollThrottle; interval: 80 }

    function handleWheel(wheel) {
        if (scrollThrottle.running) { wheel.accepted = true; return; }
        let dx = wheel.angleDelta.x;
        let dy = wheel.angleDelta.y;
        let delta = Math.abs(dx) > Math.abs(dy) ? dx : dy;
        root._scrollAccum += delta;
        if (Math.abs(root._scrollAccum) >= root._scrollThreshold) {
            root.scrollBy(root._scrollAccum > 0 ? -1 : 1);
            root._scrollAccum = 0;
            scrollThrottle.start();
        }
        wheel.accepted = true;
    }

    // Background wheel to browse; a click above the full-width guard
    // band closes the picker (see WallpaperPicker.backdropReleased)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onWheel: (wheel) => root.handleWheel(wheel)
        onPressed: (mouse) => { if (root.pickerRoot) root.pickerRoot.backdropPressed(mouse.x, mouse.y); }
        onClicked: (mouse) => {
            if (root.pickerRoot) root.pickerRoot.backdropReleased(mouse.x, mouse.y);
        }
    }

    // Main Borderless Grid Container (no background, full width with 36px side margins)
    Item {
        id: gridWindow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.s(72)
        anchors.rightMargin: root.s(72)
        height: Math.min(parent.height - root.s(160), root.s(640))
        anchors.top: parent.top
        anchors.topMargin: (pickerRoot && pickerRoot.barPosition === "bottom")
            ? Math.max(root.s(42), parent.height - height - root.s(92))
            : root.s(118)
        Behavior on anchors.topMargin { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

        scale: pickerRoot && pickerRoot.isReady ? 1.0 : 0.96
        opacity: pickerRoot && pickerRoot.isReady ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

        RowLayout {
            anchors.fill: parent
            spacing: root.s(26)

            // Left Sidebar (no background, skewed sharp items + live preview)
            Item {
                Layout.preferredWidth: root.s(360)
                Layout.fillHeight: true

                readonly property int previewIdx: (gridDragArea.hoveredIndex >= 0 && gridDragArea.hoveredIndex < root.activeItems.length)
                    ? gridDragArea.hoveredIndex
                    : root.currentIndex
                readonly property var previewData: (previewIdx >= 0 && previewIdx < root.activeItems.length)
                    ? root.activeItems[previewIdx] : null
                readonly property string previewSrc: {
                    if (!previewData) return "";
                    if (previewData.isVideo || previewData.isOnline) {
                        if (previewData.posterUrl) return previewData.posterUrl;
                        if (previewData.isOnline && !previewData.isVideo && previewData.fileUrl) return previewData.fileUrl;
                        let pp = previewData.posterPath || "";
                        if (pp === "") return "";
                        return String(pp).indexOf("://") !== -1 ? pp : "file://" + pp;
                    }
                    return previewData.fileUrl || "";
                }
                readonly property bool isPreviewVideo: !!(previewData && previewData.isVideo)
                readonly property string previewVideoUrl: {
                    if (!previewData || !previewData.isVideo) return "";
                    if (previewData.previewUrl && previewData.previewUrl !== "") return previewData.previewUrl;
                    if (previewData.fileUrl && previewData.fileUrl !== "") return previewData.fileUrl;
                    if (pickerRoot && pickerRoot.srcDir) {
                        return "file://" + pickerRoot.srcDir + "/" + pickerRoot.getOriginalFileName(previewData.fileName);
                    }
                    return "";
                }

                onPreviewVideoUrlChanged: livePreviewDebounce.restart()

                Timer {
                    id: livePreviewDebounce
                    interval: 80
                    onTriggered: {
                        if (!sidebarItem.isPreviewVideo || sidebarItem.previewVideoUrl === "" || !pickerRoot || !pickerRoot.visible) {
                            livePreviewPlayer.stop();
                            livePreviewPlayer.source = "";
                            return;
                        }
                        let u = sidebarItem.previewVideoUrl;
                        if (u.indexOf("http://") === 0 || u.indexOf("https://") === 0) {
                            let safeId = String((sidebarItem.previewData && sidebarItem.previewData.id) || "prev").replace(/[^a-zA-Z0-9_-]/g, "");
                            let dest = root.whThumbDir + "/prev_" + safeId + ".mp4";
                            // Drop the previous item's video at once so its
                            // frame cannot linger over the new poster while
                            // this preview downloads on a slow link.
                            livePreviewPlayer.stop();
                            if (livePreviewPlayer.source.toString() !== "file://" + dest) {
                                livePreviewPlayer.source = "";
                            }
                            if (previewFetchProc.running) previewFetchProc.signal(15);
                            previewFetchProc.targetUrl = u;
                            previewFetchProc.targetDest = dest;
                            previewFetchProc.forFull = false;
                            previewFetchProc.command = [
                                "sh", "-c",
                                "mkdir -p \"$1\"; if [ -s \"$2\" ] && [ $(stat -c%s \"$2\" 2>/dev/null || echo 0) -gt 10000 ]; then exit 0; fi; " +
                                "curl -fsSL -A 'Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0' --max-time 20 -o \"$2.tmp\" \"$3\" && mv -f \"$2.tmp\" \"$2\"",
                                "sh", root.whThumbDir, dest, u
                            ];
                            previewFetchProc.running = true;
                        } else {
                            if (livePreviewPlayer.source.toString() !== u) {
                                livePreviewPlayer.source = u;
                            }
                            livePreviewPlayer.play();
                        }
                    }
                }

                Process {
                    id: previewFetchProc
                    property string targetUrl: ""
                    property string targetDest: ""
                    property bool forFull: false
                    onExited: code => {
                        if (code !== 0 || targetDest === "") return;
                        let localUrl = "file://" + targetDest;
                        if (forFull && fullPreviewOverlay.visible) {
                            fullPreviewPlayer.source = localUrl;
                            fullPreviewPlayer.play();
                        } else if (!forFull && pickerRoot && pickerRoot.visible && sidebarItem.isPreviewVideo) {
                            // A fast hover swipe may have moved to another
                            // item while this download ran; ignore stale
                            // results so the wrong preview cannot stick.
                            let curId = String((sidebarItem.previewData && sidebarItem.previewData.id) || "prev").replace(/[^a-zA-Z0-9_-]/g, "");
                            if (root.whThumbDir + "/prev_" + curId + ".mp4" === targetDest) {
                                livePreviewPlayer.source = localUrl;
                                livePreviewPlayer.play();
                            }
                        }
                    }
                }

                Connections {
                    target: pickerRoot
                    function onVisibleChanged() {
                        if (!pickerRoot || !pickerRoot.visible) {
                            livePreviewDebounce.stop();
                            livePreviewPlayer.stop();
                            livePreviewPlayer.source = "";
                        } else if (sidebarItem.isPreviewVideo) {
                            livePreviewDebounce.restart();
                        }
                    }
                }

                Component.onDestruction: {
                    livePreviewPlayer.stop();
                    livePreviewPlayer.source = "";
                }

                MediaPlayer {
                    id: livePreviewPlayer
                    audioOutput: AudioOutput { muted: true }
                    loops: MediaPlayer.Infinite
                    videoOutput: livePreviewOutput
                }

                id: sidebarItem

                ColumnLayout {
                    anchors.fill: parent
                    anchors.topMargin: root.s(6)
                    anchors.bottomMargin: root.s(6)
                    spacing: root.s(8)

                    // Top 2 skewed tabs: Local | Online
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.s(8)
                        Layout.bottomMargin: root.s(2)

                        Repeater {
                            model: [
                                { id: "local", label: "Local", icon: "󰋜" },
                                { id: "online", label: "Online", icon: "󰇚" }
                            ]
                            delegate: Rectangle {
                                id: tabBtn
                                required property var modelData
                                readonly property bool active: root.sourceTab === modelData.id
                                Layout.fillWidth: true
                                height: root.s(32)
                                radius: 0
                                border.width: 1
                                border.color: active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.18)
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                color: active
                                    ? ThemeBackend.mauve
                                    : Qt.alpha(tabMouse.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface0, Math.max(0.84, ThemeBackend.elementOpacity))
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: root.s(6)
                                    transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                                    Text {
                                        text: tabBtn.modelData.icon
                                        color: tabBtn.active ? ThemeBackend.crust : ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(13)
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        text: tabBtn.modelData.label
                                        color: tabBtn.active ? ThemeBackend.crust : ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        font.bold: tabBtn.active
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: tabMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.sourceTab = tabBtn.modelData.id;
                                        root.scrollOffset = 0;
                                        root.currentIndex = 0;
                                        if (root.sourceTab === "online" && root.onlineItems.length === 0) {
                                            root.fetchOnline(1, false);
                                        }
                                    }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.sourceTab === "online" ? "Download wallpapers" : "Pick a wallpaper"
                            color: "#ffffff"
                            style: Text.Outline
                            styleColor: Qt.alpha("#000000", 0.65)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(14)
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        // Small 18+ toggle button (Online only)
                        Rectangle {
                            visible: root.sourceTab === "online"
                            width: root.s(38)
                            height: root.s(22)
                            radius: 0
                            border.width: 1
                            border.color: root.nsfwMode ? ThemeBackend.red : Qt.alpha(ThemeBackend.text, 0.22)
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            color: root.nsfwMode
                                ? ThemeBackend.red
                                : Qt.alpha(nsfwMouse.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface0, 0.88)
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                anchors.centerIn: parent
                                text: "18+"
                                color: root.nsfwMode ? ThemeBackend.crust : ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                font.bold: true
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            }

                            MouseArea {
                                id: nsfwMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.nsfwMode = !root.nsfwMode;
                                    root.fetchOnline(1, false);
                                }
                            }
                        }
                    }

                    // Local filter buttons
                    Repeater {
                        model: root.sourceTab === "local" ? [
                            { filter: "All", label: "All Wallpapers", icon: "󰕰" },
                            { filter: "Favorites", label: "Favorites", icon: "󰓎" },
                            { filter: "History", label: "Recent", icon: "󰦛" },
                            { filter: "Video", label: "Animated", icon: "󰐊" }
                        ] : []
                        delegate: Rectangle {
                            id: navItem
                            required property var modelData
                            readonly property bool active: pickerRoot && pickerRoot.currentFilter === modelData.filter
                            Layout.fillWidth: true
                            height: root.s(34)
                            radius: 0
                            border.width: 1
                            border.color: active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.16)
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            color: active
                                ? ThemeBackend.mauve
                                : Qt.alpha(navMouse.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface0, Math.max(0.82, ThemeBackend.elementOpacity))
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: root.s(14)
                                spacing: root.s(10)
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

                                Text {
                                    text: navItem.modelData.icon
                                    color: navItem.active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(14)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: navItem.modelData.label
                                    color: navItem.active ? ThemeBackend.crust : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12)
                                    font.bold: navItem.active
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: navMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (pickerRoot) pickerRoot.setFilter(navItem.modelData.filter)
                            }
                        }
                    }

                    // Online category buttons (SFW 4K / 1080p / Live / Anime / Aesthetic)
                    Repeater {
                        model: root.sourceTab === "online" ? [
                            { id: "4k", label: "4K Ultra HD", icon: "󰍹" },
                            { id: "1080p", label: "1080p Full HD", icon: "󰋩" },
                            { id: "live", label: "Live Videos", icon: "󰐊" },
                            { id: "anime", label: "Anime", icon: "󰓎" },
                            { id: "aesthetic", label: "Aesthetic", icon: "󰋑" }
                        ] : []
                        delegate: Rectangle {
                            id: onlineItem
                            required property var modelData
                            readonly property bool active: root.onlineCat === modelData.id
                            Layout.fillWidth: true
                            height: root.s(32)
                            radius: 0
                            border.width: 1
                            border.color: active ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.text, 0.16)
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            color: active
                                ? ThemeBackend.mauve
                                : Qt.alpha(onlineMouse.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface0, Math.max(0.82, ThemeBackend.elementOpacity))
                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: root.s(14)
                                spacing: root.s(10)
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

                                Text {
                                    text: onlineItem.modelData.icon
                                    color: onlineItem.active ? ThemeBackend.crust : ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(13)
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: onlineItem.modelData.label
                                    color: onlineItem.active ? ThemeBackend.crust : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(12)
                                    font.bold: onlineItem.active
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: onlineMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.onlineQuery = "";
                                    root.onlineCat = onlineItem.modelData.id;
                                    root.fetchOnline(1, false);
                                }
                            }
                        }
                    }

                    // Animation style switcher (cycles 10 styles)
                    Rectangle {
                        id: animBtn
                        Layout.fillWidth: true
                        height: root.s(32)
                        radius: 0
                        border.width: 1
                        border.color: animMouse.containsMouse ? ThemeBackend.mauve : Qt.alpha(ThemeBackend.mauve, 0.45)
                        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                        color: Qt.alpha(animMouse.containsMouse ? ThemeBackend.surface2 : ThemeBackend.surface0, Math.max(0.84, ThemeBackend.elementOpacity))
                        Behavior on color { ColorAnimation { duration: 150 } }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: root.s(14)
                            anchors.rightMargin: root.s(12)
                            spacing: root.s(8)
                            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

                            Text {
                                text: root.animStyles[root.animIndex].icon
                                color: ThemeBackend.mauve
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(14)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: root.animStyles[root.animIndex].label
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                                font.bold: true
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Item { width: 1; height: 1 }
                            Text {
                                text: (root.animIndex + 1) + "/" + root.animStyles.length
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: animMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: (mouse) => root.cycleAnimStyle(mouse.button === Qt.RightButton ? -1 : 1)
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Live Wallpaper Preview
                    Rectangle {
                        id: previewCard
                        visible: sidebarItem.previewData !== null
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(235)
                        radius: 0
                        color: ThemeBackend.surface0
                        border.width: 1
                        border.color: ThemeBackend.mauve
                        clip: true

                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: sidebarItem.previewSrc
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 360
                            sourceSize.height: 203
                        }

                        VideoOutput {
                            id: livePreviewOutput
                            anchors.fill: parent
                            anchors.margins: 1
                            fillMode: VideoOutput.PreserveAspectCrop
                            visible: sidebarItem.isPreviewVideo && livePreviewPlayer.hasVideo
                        }

                        Rectangle {
                            visible: sidebarItem.previewData && sidebarItem.previewData.isVideo
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: root.s(6)
                            width: root.s(22)
                            height: root.s(22)
                            radius: width / 2
                            color: Qt.alpha(ThemeBackend.base, 0.78)
                            Text {
                                anchors.centerIn: parent
                                text: "󰐊"
                                color: ThemeBackend.mauve
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyItem(sidebarItem.previewData)
                        }
                    }

                    Text {
                        visible: sidebarItem.previewData !== null
                        Layout.fillWidth: true
                        text: sidebarItem.previewData
                            ? (sidebarItem.previewData.isOnline
                                ? sidebarItem.previewData.fileName
                                : (pickerRoot ? pickerRoot.getCleanName(sidebarItem.previewData.fileName) : sidebarItem.previewData.fileName))
                            : ""
                        color: "#ffffff"
                        style: Text.Outline
                        styleColor: Qt.alpha("#000000", 0.65)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: root.sourceTab === "online"
                                ? (root.onlineStatus !== "" ? root.onlineStatus : (root.activeItems.length + " online"))
                                : (root.activeItems.length + " wallpapers")
                            color: Qt.alpha("#ffffff", 0.85)
                            style: Text.Outline
                            styleColor: Qt.alpha("#000000", 0.65)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            Layout.fillWidth: true
                        }
                        Text {
                            visible: root.sourceTab === "online" && !root.onlineLoading
                            text: "󰒟 Shuffle"
                            color: ThemeBackend.subtext0
                            style: Text.Outline
                            styleColor: Qt.alpha("#000000", 0.65)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.onlineSort = "random";
                                    root.fetchOnline(1, false);
                                }
                            }
                        }
                        Text {
                            visible: root.sourceTab === "online" && !root.onlineLoading
                            text: "Next 󰁔"
                            color: ThemeBackend.mauve
                            style: Text.Outline
                            styleColor: Qt.alpha("#000000", 0.65)
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            font.bold: true
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.fetchOnline(root.onlinePage + 1, true)
                            }
                        }
                    }
                }
            }

            // Right Main 5x4 Z-Flow Grid Area (no background)
            Item {
                id: gridStage
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                readonly property real cellWidth: width / root.cols
                readonly property real cellHeight: height / root.rows

                // Drag & wheel handler across the grid for Z-pattern scrolling
                MouseArea {
                    id: gridDragArea
                    anchors.fill: parent
                    z: 100
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                    property real lastStepX: 0
                    property real lastStepY: 0
                    property bool dragged: false
                    property int hoveredIndex: -1

                    function itemIndexAt(px, py) {
                        let col = Math.floor(px / gridStage.cellWidth);
                        let row = Math.floor(py / gridStage.cellHeight);
                        if (col < 0 || col >= root.cols || row < 0 || row >= root.rows) return -1;
                        let s = root.gridToSlot(row, col);
                        if (s < 0) return -1;
                        let idx = root.scrollOffset + s;
                        return (idx >= 0 && idx < root.activeItems.length) ? idx : -1;
                    }

                    onPressed: (mouse) => {
                        lastStepX = mouse.x;
                        lastStepY = mouse.y;
                        dragged = false;
                    }

                    onPositionChanged: (mouse) => {
                        if (!pressed) {
                            hoveredIndex = itemIndexAt(mouse.x, mouse.y);
                            return;
                        }
                        let dx = mouse.x - lastStepX;
                        let dy = mouse.y - lastStepY;
                        let stepDist = root.s(64);
                        // Dragging left or up advances forward (Z-flow); right or down goes back
                        let primary = Math.abs(dx) > Math.abs(dy) ? dx : dy;
                        if (Math.abs(primary) > root.s(8)) dragged = true;
                        if (Math.abs(primary) >= stepDist) {
                            let steps = Math.trunc(primary / stepDist);
                            root.scrollBy(-steps);
                            lastStepX = mouse.x;
                            lastStepY = mouse.y;
                        }
                    }

                    onExited: hoveredIndex = -1

                    onReleased: (mouse) => {
                        if (!dragged) {
                            let idx = itemIndexAt(mouse.x, mouse.y);
                            if (idx >= 0) {
                                let item = root.activeItems[idx];
                                if (mouse.button === Qt.RightButton) {
                                    root.currentIndex = idx;
                                    root.fullPreviewItem = item;
                                    return;
                                }
                                let col = Math.floor(mouse.x / gridStage.cellWidth);
                                let row = Math.floor(mouse.y / gridStage.cellHeight);
                                let localX = mouse.x - col * gridStage.cellWidth;
                                let localY = mouse.y - row * gridStage.cellHeight;
                                if (item.isOnline) {
                                    // Any left click on an online card downloads & applies it (like local cards)
                                    root.currentIndex = idx;
                                    root.downloadAndApplyOnline(item);
                                    return;
                                }
                                if (localX >= gridStage.cellWidth - root.s(44) && localY <= root.s(44)) {
                                    if (pickerRoot) pickerRoot.toggleFavorite(item.fileName);
                                    return;
                                }
                                root.currentIndex = idx;
                                root.applyItem(item);
                            }
                        }
                    }

                    onWheel: (wheel) => root.handleWheel(wheel)
                }

                Component {
                    id: cardComponent
                    Item {
                        id: cardInner
                        anchors.fill: parent
                        anchors.margins: root.s(7)
                        readonly property var cell: cardInner.parent ? cardInner.parent.cell : null

                        Rectangle {
                            id: cardFrame
                            anchors.fill: parent
                            radius: 0
                            color: ThemeBackend.surface0
                            border.width: (cell && cell.isSelected) ? root.s(2.5) : 1
                            border.color: (cell && cell.isSelected)
                                ? ThemeBackend.mauve
                                : ((cell && cell.isHovered) ? Qt.alpha(ThemeBackend.text, 0.55) : Qt.alpha(ThemeBackend.text, 0.16))
                            scale: (cell && cell.isHovered) ? 1.03 : 1.0
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            Image {
                                anchors.fill: parent
                                anchors.margins: cardFrame.border.width
                                source: (cell && (cell.inWindow || (root.preloadNear && cell.isNear)) && root.imagesReady) ? (cell.imgFailed ? cell.fallbackSrc : cell.imgSrc) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 360
                                sourceSize.height: 220
                                onStatusChanged: {
                                    if (status === Image.Error && cell && !cell.imgFailed && cell.fallbackSrc !== "" && cell.fallbackSrc !== cell.imgSrc) {
                                        cell.imgFailed = true;
                                    }
                                }
                            }

                            // Video pill
                            Rectangle {
                                visible: !!(cell && cell.modelData && cell.modelData.isVideo)
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: root.s(7)
                                width: root.s(22)
                                height: root.s(22)
                                radius: width / 2
                                color: Qt.alpha(ThemeBackend.base, 0.78)
                                Text {
                                    anchors.centerIn: parent
                                    text: "󰐊"
                                    color: ThemeBackend.mauve
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11)
                                }
                            }

                            // Favorite star (Local, top-right)
                            Rectangle {
                                visible: !!(cell && cell.modelData && !cell.modelData.isOnline && (cell.isFav || cell.isHovered))
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: root.s(7)
                                width: root.s(26)
                                height: root.s(26)
                                radius: width / 2
                                color: Qt.alpha(ThemeBackend.base, 0.78)
                                z: 110
                                Text {
                                    anchors.centerIn: parent
                                    text: (cell && cell.isFav) ? "󰓎" : "󰓒"
                                    color: (cell && cell.isFav) ? ThemeBackend.yellow : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(13)
                                }
                            }

                            // Download icon (Online, bottom-right, no circle background/border)
                            Text {
                                visible: !!(cell && cell.modelData && cell.modelData.isOnline)
                                anchors.bottom: parent.bottom
                                anchors.right: parent.right
                                anchors.margins: root.s(8)
                                z: 110
                                text: "󰇚"
                                color: (cell && cell.isHovered) ? ThemeBackend.mauve : Qt.alpha("#ffffff", 0.9)
                                style: Text.Outline
                                styleColor: Qt.alpha("#000000", 0.75)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(17)
                                scale: (cell && cell.isHovered) ? 1.15 : 1.0
                                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 150 } }
                            }
                        }
                    }
                }

                Repeater {
                    model: root.activeItems
                    delegate: Item {
                        id: cellDelegate
                        required property var modelData
                        required property int index

                        readonly property int slot: index - root.scrollOffset
                        readonly property bool inWindow: slot >= 0 && slot < root.pageSize
                        readonly property bool isNear: slot >= -root.cols && slot < root.pageSize + root.cols
                        readonly property real row: root.slotToRow(slot)
                        readonly property real col: root.slotToCol(slot)
                        readonly property int animDuration: root.currentAnimId === "cascade" ? (260 + Math.max(0, Math.round(col)) * 45) : 380
                        readonly property int animEasing: (root.currentAnimId === "wave" || root.currentAnimId === "zoom") ? Easing.OutBack : Easing.OutQuint

                        readonly property bool isSelected: index === root.currentIndex
                        readonly property bool isHovered: gridDragArea.hoveredIndex === index
                        readonly property bool isFav: !modelData.isOnline && pickerRoot
                            && !!pickerRoot.favoriteKeys[pickerRoot.getCleanBaseName(modelData.fileName)]
                        // Preview source: online/video items must never fall
                        // back to fileUrl (a full-size mp4) as an Image source;
                        // that downloads the whole video to decode one frame
                        // and stalls the cell (and bandwidth) on slow links.
                        readonly property string imgSrc: {
                            let p = modelData.posterUrl || "";
                            if (p !== "") return p;
                            if (modelData.isOnline) return modelData.isVideo ? "" : (modelData.fileUrl || "");
                            if (modelData.isVideo) {
                                let pp = modelData.posterPath || "";
                                if (pp === "") return "";
                                return String(pp).indexOf("://") !== -1 ? pp : "file://" + pp;
                            }
                            return modelData.fileUrl || "";
                        }
                        readonly property string fallbackSrc: modelData.isOnline ? (modelData.imgFallbackUrl || "") : ""
                        property bool imgFailed: false
                        onImgSrcChanged: imgFailed = false

                        x: col * gridStage.cellWidth
                        y: row * gridStage.cellHeight
                        width: gridStage.cellWidth
                        height: gridStage.cellHeight
                        visible: opacity > 0.01
                        opacity: inWindow ? 1.0 : 0.0
                        scale: inWindow ? 1.0 : (root.currentAnimId === "zoom" ? 0.68 : 0.84)
                        z: !inWindow ? 0 : (isSelected ? 20 : (isHovered ? 15 : 1))

                        Behavior on x { enabled: root.animReady; NumberAnimation { duration: cellDelegate.animDuration; easing.type: cellDelegate.animEasing } }
                        Behavior on y { enabled: root.animReady; NumberAnimation { duration: cellDelegate.animDuration; easing.type: cellDelegate.animEasing } }
                        Behavior on opacity { enabled: root.animReady; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                        Behavior on scale { enabled: root.animReady; NumberAnimation { duration: 320; easing.type: cellDelegate.animEasing } }

                        Loader {
                            id: cardLoader
                            anchors.fill: parent
                            active: cellDelegate.inWindow || (root.preloadNear && cellDelegate.isNear)
                            property var cell: cellDelegate
                            sourceComponent: cardComponent
                        }
                    }
                }
            }
        }
    }

    // Full-screen test preview overlay (Right-click any wallpaper)
    Rectangle {
        id: fullPreviewOverlay
        anchors.fill: parent
        z: 500
        color: "#000000"
        visible: root.fullPreviewItem !== null
        opacity: visible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        readonly property var item: root.fullPreviewItem
        readonly property bool isVid: !!(item && item.isVideo)
        readonly property string thumbUrl: item ? (item.isVideo ? (item.posterUrl || "") : (item.posterUrl || item.fileUrl || "")) : ""
        readonly property string fullImgUrl: item ? (item.isOnline ? (item.fileUrl || item.posterUrl || "") : (item.isVideo ? (item.posterUrl || "") : (item.fileUrl || ""))) : ""
        readonly property string videoUrl: {
            if (!item || !item.isVideo) return "";
            if (item.previewUrl && item.previewUrl !== "") return item.previewUrl;
            if (item.fileUrl && item.fileUrl !== "") return item.fileUrl;
            if (pickerRoot && pickerRoot.srcDir) {
                return "file://" + pickerRoot.srcDir + "/" + pickerRoot.getOriginalFileName(item.fileName);
            }
            return "";
        }

        function startFullVideo() {
            if (!visible || !isVid || videoUrl === "") {
                fullPreviewPlayer.stop();
                fullPreviewPlayer.source = "";
                return;
            }
            if (videoUrl.indexOf("http://") === 0 || videoUrl.indexOf("https://") === 0) {
                let safeId = String((item && item.id) || "prev").replace(/[^a-zA-Z0-9_-]/g, "");
                let dest = root.whThumbDir + "/prev_" + safeId + ".mp4";
                if (previewFetchProc.running) previewFetchProc.signal(15);
                previewFetchProc.targetUrl = videoUrl;
                previewFetchProc.targetDest = dest;
                previewFetchProc.forFull = true;
                previewFetchProc.command = [
                    "sh", "-c",
                    "mkdir -p \"$1\"; if [ -s \"$2\" ] && [ $(stat -c%s \"$2\" 2>/dev/null || echo 0) -gt 10000 ]; then exit 0; fi; " +
                    "curl -fsSL -A 'Mozilla/5.0 (X11; Linux x86_64; rv:130.0) Gecko/20100101 Firefox/130.0' --max-time 20 -o \"$2.tmp\" \"$3\" && mv -f \"$2.tmp\" \"$2\"",
                    "sh", root.whThumbDir, dest, videoUrl
                ];
                previewFetchProc.running = true;
            } else {
                fullPreviewPlayer.source = videoUrl;
                fullPreviewPlayer.play();
            }
        }

        onVideoUrlChanged: startFullVideo()
        onVisibleChanged: startFullVideo()

        MediaPlayer {
            id: fullPreviewPlayer
            audioOutput: AudioOutput { muted: true }
            loops: MediaPlayer.Infinite
            videoOutput: fullPreviewVideoOut
        }

        // Low-res poster shown immediately while full-res loads
        Image {
            anchors.fill: parent
            source: fullPreviewOverlay.visible ? fullPreviewOverlay.thumbUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }

        // High-res image
        Image {
            anchors.fill: parent
            visible: !fullPreviewOverlay.isVid
            source: (fullPreviewOverlay.visible && !fullPreviewOverlay.isVid) ? fullPreviewOverlay.fullImgUrl : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            smooth: true
            sourceSize.width: width > 0 ? Math.ceil(width) : 1280
            sourceSize.height: height > 0 ? Math.ceil(height) : 720
        }

        VideoOutput {
            id: fullPreviewVideoOut
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            visible: fullPreviewOverlay.isVid && fullPreviewPlayer.hasVideo
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: root.fullPreviewItem = null
        }

        // Bottom floating pill: filename + Apply/Download + Close
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottomMargin: (pickerRoot && pickerRoot.barPosition === "bottom") ? root.s(98) : root.s(36)
            height: root.s(42)
            width: previewBarRow.implicitWidth + root.s(28)
            radius: 0
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.mauve, 0.7)
            transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
            color: Qt.alpha(ThemeBackend.base, 0.86)

            Row {
                id: previewBarRow
                anchors.centerIn: parent
                spacing: root.s(14)
                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, 0.22, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }

                Text {
                    text: fullPreviewOverlay.item
                        ? (fullPreviewOverlay.item.isOnline
                            ? fullPreviewOverlay.item.fileName
                            : (pickerRoot ? pickerRoot.getCleanName(fullPreviewOverlay.item.fileName) : fullPreviewOverlay.item.fileName))
                        : ""
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    font.bold: true
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, root.s(380))
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    height: root.s(28)
                    width: applyFullTxt.implicitWidth + root.s(20)
                    radius: 0
                    color: ThemeBackend.mauve
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        id: applyFullTxt
                        anchors.centerIn: parent
                        text: (fullPreviewOverlay.item && fullPreviewOverlay.item.isOnline) ? "󰇚 Download & Apply" : "󰄬 Apply"
                        color: ThemeBackend.crust
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            let targetItem = root.fullPreviewItem;
                            root.fullPreviewItem = null;
                            if (targetItem) root.applyItem(targetItem);
                        }
                    }
                }

                Text {
                    text: "Click anywhere to close"
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }
}
