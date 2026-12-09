import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"

Rectangle {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    // ── Antique Natural History Archive Palette (1898) ──
    readonly property color parchBg:      "#DFCFAF"
    readonly property color parchSheet:   "#EFE3C8"
    readonly property color parchUnder:   "#E6D7B8"
    readonly property color parchCard:    "#EADCC0"
    readonly property color parchSoft:    "#D5C19E"
    readonly property color parchShadow:  "#9F8967"
    readonly property color parchBorder:  "#AE9672"
    readonly property color frameDark:    "#5A4834"

    readonly property color espressoBg:   "#2E241B"
    readonly property color espressoText: "#EFE3C8"
    readonly property color inkPrimary:   "#231B13"
    readonly property color inkSecondary: "#5A4938"
    readonly property color inkMuted:     "#87735C"

    readonly property color swCharcoal:   "#231B13"
    readonly property color swRust:       "#8E3B25"
    readonly property color swOchre:      "#B07E35"
    readonly property color swSage:       "#52684B"
    readonly property color swTeal:       "#446B67"

    readonly property color ruleLine:     "#D2C09E"
    readonly property color marginLine:   "#B67160"

    color: parchBg
    radius: s(14)
    border.width: 1.5
    border.color: frameDark
    clip: true

    property string activeSection: "notes" // "tasks" | "notes"
    property string taskFilter: "all"      // "all" | "active" | "done"
    property int newPriority: 0            // 0 = normal, 1 = medium, 2 = high
    property var todos: []
    property string editingId: ""

    // Multi-Notes state
    property var notes: []
    property string activeNoteId: ""
    property bool noteDirty: false
    property bool _loadingNote: false

    // ── 3D Book Spine Flip State ──
    property string flipMode: ""
    property real nextFlipProgress: 0.0
    property real prevFlipProgress: 1.0
    property bool isDraggingPage: false
    property string toastMsg: ""

    // Confirmation Dialog state
    property bool confirmOpen: false
    property string confirmTitle: ""
    property string confirmBody: ""
    property var confirmCallback: null

    readonly property int activeNoteIndex: {
        for (let i = 0; i < notes.length; i++) {
            if (notes[i].id === activeNoteId) return i;
        }
        return 0;
    }

    readonly property var nextPeekNote: {
        if (notes.length === 0) return null;
        if (activeNoteIndex + 1 < notes.length) return notes[activeNoteIndex + 1];
        return { title: "New Blank Sheet", content: "Release to open a fresh parchment page…", isFresh: true };
    }

    readonly property var prevPeekNote: {
        if (activeNoteIndex > 0 && activeNoteIndex - 1 < notes.length) {
            return notes[activeNoteIndex - 1];
        }
        return null;
    }

    readonly property int totalCount: todos.length
    readonly property int doneCount: {
        let c = 0;
        for (let i = 0; i < todos.length; i++) if (todos[i].done) c++;
        return c;
    }
    readonly property int activeCount: totalCount - doneCount
    readonly property real progressRatio: totalCount > 0 ? (doneCount / totalCount) : 0

    readonly property var filteredTodos: {
        let list = todos.slice();
        if (taskFilter === "active") list = list.filter(t => !t.done);
        else if (taskFilter === "done") list = list.filter(t => t.done);

        list.sort((a, b) => {
            if (Boolean(a.done) !== Boolean(b.done)) return a.done ? 1 : -1;
            if (Boolean(a.pinned) !== Boolean(b.pinned)) return a.pinned ? -1 : 1;
            let pa = Number(a.priority || 0);
            let pb = Number(b.priority || 0);
            if (pa !== pb) return pb - pa;
            return Number(b.createdAt || 0) - Number(a.createdAt || 0);
        });
        return list;
    }

    function toRoman(num) {
        let n = Math.max(1, Number(num) || 1);
        const vals = [100, 90, 50, 40, 10, 9, 5, 4, 1];
        const syms = ["C", "XC", "L", "XL", "X", "IX", "V", "IV", "I"];
        let out = "";
        for (let i = 0; i < vals.length; i++) {
            while (n >= vals[i]) { out += syms[i]; n -= vals[i]; }
        }
        return out;
    }

    function priorityColor(p) {
        if (p === 2) return swRust;
        if (p === 1) return swOchre;
        return swTeal;
    }

    function priorityLabel(p) {
        if (p === 2) return "High";
        if (p === 1) return "Med";
        return "Normal";
    }

    function showToast(msg) {
        root.toastMsg = msg;
        toastTimer.restart();
    }

    function askConfirm(title, body, onAccept) {
        root.confirmTitle = title;
        root.confirmBody = body;
        root.confirmCallback = onAccept;
        root.confirmOpen = true;
    }

    function closeConfirm() {
        root.confirmOpen = false;
        root.confirmCallback = null;
    }

    function makeId(prefix) {
        return (prefix || "id") + "_" + String(Date.now()) + "_" + Math.floor(Math.random() * 100000);
    }

    function nextAvailablePageTitle(list) {
        let used = {};
        for (let i = 0; i < list.length; i++) used[String(list[i].title || "").trim().toLowerCase()] = true;
        let num = 1;
        while (used["page " + num]) num++;
        return "Page " + num;
    }

    function paintRuledPreview(ctx, w, h) {
        ctx.clearRect(0, 0, w, h);
        let step = noteFm.lineSpacing > 8 ? noteFm.lineSpacing : root.s(19);
        let firstY = noteArea.topPadding + (noteFm.ascent > 0 ? noteFm.ascent : root.s(13)) + 2.5;
        ctx.strokeStyle = root.ruleLine.toString();
        ctx.lineWidth = 1;
        ctx.beginPath();
        for (let y = firstY; y < h - 4; y += step) {
            let py = Math.floor(y) + 0.5;
            ctx.moveTo(0, py);
            ctx.lineTo(w, py);
        }
        ctx.stroke();

        let mx = Math.floor(root.s(25)) + 0.5;
        ctx.strokeStyle = root.marginLine.toString();
        ctx.globalAlpha = 0.55;
        ctx.beginPath();
        ctx.moveTo(mx, 0); ctx.lineTo(mx, h);
        ctx.moveTo(mx - 2.5, 0); ctx.lineTo(mx - 2.5, h);
        ctx.stroke();
        ctx.globalAlpha = 1.0;
    }

    // ── Load Data ──
    function loadData() {
        let cfg = (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};

        let raw = Array.isArray(cfg.todos) ? cfg.todos : [];
        let normalized = [];
        for (let i = 0; i < raw.length; i++) {
            let it = raw[i];
            if (!it || typeof it.text !== "string") continue;
            normalized.push({
                id: it.id || ("legacy_" + i + "_" + it.text.slice(0, 8)),
                text: it.text,
                done: Boolean(it.done),
                priority: Number(it.priority || 0),
                pinned: Boolean(it.pinned),
                createdAt: Number(it.createdAt || (Date.now() - i * 1000))
            });
        }
        root.todos = normalized;

        let rawNotes = Array.isArray(cfg.notes) ? cfg.notes : [];
        let loadedNotes = [];
        for (let j = 0; j < rawNotes.length; j++) {
            let n = rawNotes[j];
            if (!n) continue;
            loadedNotes.push({
                id: n.id || makeId("note"),
                title: String(n.title || ("Page " + (j + 1))),
                content: String(n.content || ""),
                updatedAt: Number(n.updatedAt || Date.now())
            });
        }

        if (loadedNotes.length === 0) {
            let legacyText = typeof cfg.quickNote === "string" ? cfg.quickNote : "";
            loadedNotes.push({
                id: makeId("note"),
                title: "Page 1",
                content: legacyText,
                updatedAt: Date.now()
            });
        }

        root.notes = loadedNotes;
        let savedActive = typeof cfg.activeNoteId === "string" ? cfg.activeNoteId : "";
        let found = loadedNotes.some(n => n.id === savedActive);
        root.selectNote(found ? savedActive : loadedNotes[0].id, false);
    }

    // ── Multi-Notes Operations ──
    function persistNotes(list, activeId) {
        root.notes = list;
        if (typeof Config === "undefined") return;
        let cfg = Object.assign({}, Config.getSetting("sidebar", {}));
        cfg.notes = list;
        cfg.activeNoteId = activeId !== undefined ? activeId : root.activeNoteId;
        Config.setSetting("sidebar", cfg);
    }

    function findNoteIndex(id) {
        for (let i = 0; i < root.notes.length; i++) {
            if (root.notes[i].id === id) return i;
        }
        return -1;
    }

    function saveCurrentNote(showFeedback) {
        noteSaveTimer.stop();
        let idx = findNoteIndex(root.activeNoteId);
        if (idx < 0) return;
        let titleClean = noteTitleIn.text.trim();
        let next = root.notes.slice();
        next[idx] = {
            id: next[idx].id,
            title: titleClean !== "" ? titleClean : ("Page " + (idx + 1)),
            content: noteArea.text,
            updatedAt: Date.now()
        };
        root.noteDirty = false;
        persistNotes(next, root.activeNoteId);
        if (showFeedback) root.showToast("Saved \"" + next[idx].title + "\"");
    }

    function selectNote(id, flushFirst) {
        if (flushFirst !== false && root.activeNoteId !== "" && root.noteDirty) {
            saveCurrentNote(false);
        }
        let idx = findNoteIndex(id);
        if (idx < 0) {
            if (root.notes.length === 0) return;
            idx = 0;
        }
        let target = root.notes[idx];
        root.activeNoteId = target.id;
        root._loadingNote = true;
        noteTitleIn.text = target.title || ("Page " + (idx + 1));
        noteArea.text = target.content || "";
        root.noteDirty = false;
        root._loadingNote = false;
        noteFlick.contentY = 0;

        if (typeof Config !== "undefined") {
            let cfg = Object.assign({}, Config.getSetting("sidebar", {}));
            cfg.activeNoteId = target.id;
            Config.setSetting("sidebar", cfg);
        }
    }

    function addNote(focusTitle) {
        if (root.noteDirty) saveCurrentNote(false);
        let title = nextAvailablePageTitle(root.notes);
        let item = {
            id: makeId("note"),
            title: title,
            content: "",
            updatedAt: Date.now()
        };
        let next = root.notes.slice();
        next.push(item);
        persistNotes(next, item.id);
        selectNote(item.id, false);
        if (focusTitle !== false) {
            noteTitleIn.forceActiveFocus();
            noteTitleIn.selectAll();
        }
        root.showToast("Opened " + title);
    }

    function requestDeleteNote(id) {
        let idx = findNoteIndex(id);
        if (idx < 0) return;
        let targetTitle = root.notes[idx].title || ("Page " + (idx + 1));
        let isOnly = root.notes.length <= 1;
        askConfirm(
            isOnly ? "Clear this page?" : "Tear out page?",
            isOnly
                ? ("Clear all text inside \"" + targetTitle + "\"? This cannot be undone.")
                : ("Permanently delete \"" + targetTitle + "\" from your journal?"),
            function() { root.deleteNoteConfirmed(id); }
        );
    }

    function deleteNoteConfirmed(id) {
        noteSaveTimer.stop();
        let idx = findNoteIndex(id);
        if (idx < 0) return;
        let removedTitle = root.notes[idx].title;
        let next = root.notes.slice();
        next.splice(idx, 1);

        if (next.length === 0) {
            let fresh = {
                id: makeId("note"),
                title: "Page 1",
                content: "",
                updatedAt: Date.now()
            };
            next.push(fresh);
            persistNotes(next, fresh.id);
            selectNote(fresh.id, false);
        } else {
            let nextActive = root.activeNoteId;
            if (id === root.activeNoteId) {
                let nextIdx = Math.min(idx, next.length - 1);
                nextActive = next[nextIdx].id;
            }
            persistNotes(next, nextActive);
            if (id === root.activeNoteId) selectNote(nextActive, false);
        }
        root.showToast("Removed \"" + removedTitle + "\"");
    }

    // ── 3D Book Spine Flip Controllers ──
    function stopFlipAnims() {
        nextFinishAnim.stop();
        nextCancelAnim.stop();
        prevFinishAnim.stop();
        prevCancelAnim.stop();
    }

    function triggerNextFlip() {
        if (nextFinishAnim.running || prevFinishAnim.running) return;
        stopFlipAnims();
        root.flipMode = "next";
        nextFinishAnim.duration = Math.max(160, Math.round(360 * (1.0 - root.nextFlipProgress)));
        nextFinishAnim.restart();
    }

    function cancelNextFlip() {
        stopFlipAnims();
        nextCancelAnim.duration = Math.max(140, Math.round(280 * root.nextFlipProgress));
        nextCancelAnim.restart();
    }

    function triggerPrevFlip() {
        if (root.activeNoteIndex <= 0) return;
        if (nextFinishAnim.running || prevFinishAnim.running) return;
        stopFlipAnims();
        if (root.flipMode !== "prev") {
            root.flipMode = "prev";
            root.prevFlipProgress = 0.85;
        }
        prevFinishAnim.duration = Math.max(160, Math.round(360 * root.prevFlipProgress));
        prevFinishAnim.restart();
    }

    function cancelPrevFlip() {
        stopFlipAnims();
        prevCancelAnim.duration = Math.max(140, Math.round(240 * (1.0 - root.prevFlipProgress)));
        prevCancelAnim.restart();
    }

    NumberAnimation {
        id: nextFinishAnim
        target: root
        property: "nextFlipProgress"
        to: 1.0
        duration: 340
        easing.type: Easing.InOutCubic
        onFinished: {
            if (root.activeNoteIndex + 1 < root.notes.length) {
                root.selectNote(root.notes[root.activeNoteIndex + 1].id, true);
            } else {
                root.addNote(false);
            }
            root.nextFlipProgress = 0.0;
            root.flipMode = "";
        }
    }

    NumberAnimation {
        id: nextCancelAnim
        target: root
        property: "nextFlipProgress"
        to: 0.0
        duration: 240
        easing.type: Easing.OutCubic
        onFinished: {
            if (!root.isDraggingPage) root.flipMode = "";
        }
    }

    NumberAnimation {
        id: prevFinishAnim
        target: root
        property: "prevFlipProgress"
        to: 0.0
        duration: 340
        easing.type: Easing.InOutCubic
        onFinished: {
            if (root.activeNoteIndex > 0) {
                root.selectNote(root.notes[root.activeNoteIndex - 1].id, true);
            }
            root.prevFlipProgress = 1.0;
            root.flipMode = "";
        }
    }

    NumberAnimation {
        id: prevCancelAnim
        target: root
        property: "prevFlipProgress"
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
        onFinished: {
            if (!root.isDraggingPage) root.flipMode = "";
        }
    }

    // ── Tasks Operations ──
    function saveTodos(list) {
        root.todos = list;
        if (typeof Config === "undefined") return;
        let cfg = Object.assign({}, Config.getSetting("sidebar", {}));
        cfg.todos = list;
        Config.setSetting("sidebar", cfg);
    }

    function findIndexById(id) {
        for (let i = 0; i < root.todos.length; i++) {
            if (root.todos[i].id === id) return i;
        }
        return -1;
    }

    function addTodo() {
        let txt = todoIn.text.trim();
        if (txt === "") return;
        todoIn.text = "";
        let next = root.todos.slice();
        next.unshift({
            id: makeId("todo"),
            text: txt,
            done: false,
            priority: root.newPriority,
            pinned: false,
            createdAt: Date.now()
        });
        saveTodos(next);
        if (root.taskFilter === "done") root.taskFilter = "all";
    }

    function toggleTodo(id) {
        let idx = findIndexById(id);
        if (idx < 0) return;
        let next = root.todos.slice();
        next[idx] = Object.assign({}, next[idx], { done: !next[idx].done });
        saveTodos(next);
    }

    function togglePin(id) {
        let idx = findIndexById(id);
        if (idx < 0) return;
        let next = root.todos.slice();
        next[idx] = Object.assign({}, next[idx], { pinned: !next[idx].pinned });
        saveTodos(next);
    }

    function updateTodoText(id, newText) {
        let trimmed = String(newText || "").trim();
        root.editingId = "";
        if (trimmed === "") return;
        let idx = findIndexById(id);
        if (idx < 0) return;
        let next = root.todos.slice();
        next[idx] = Object.assign({}, next[idx], { text: trimmed });
        saveTodos(next);
    }

    function requestRemoveTodo(id) {
        let idx = findIndexById(id);
        if (idx < 0) return;
        let preview = root.todos[idx].text;
        if (preview.length > 42) preview = preview.slice(0, 42) + "…";
        askConfirm(
            "Delete task?",
            "Remove \"" + preview + "\" from your field log?",
            function() {
                let i = root.findIndexById(id);
                if (i < 0) return;
                let next = root.todos.slice();
                next.splice(i, 1);
                if (root.editingId === id) root.editingId = "";
                root.saveTodos(next);
                root.showToast("Task removed");
            }
        );
    }

    function requestClearCompleted() {
        askConfirm(
            "Clear completed tasks?",
            "Remove all " + root.doneCount + " completed tasks from the journal?",
            function() {
                root.saveTodos(root.todos.filter(t => !t.done));
                root.showToast("Cleared completed");
            }
        );
    }

    function copyText(txt, msg) {
        if (!txt) return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        root.showToast(msg || "Copied");
    }

    Timer { id: toastTimer; interval: 1800; onTriggered: root.toastMsg = "" }

    Timer {
        id: noteSaveTimer
        interval: 600
        repeat: false
        onTriggered: root.saveCurrentNote(false)
    }

    Component.onCompleted: loadData()

    // ── Antique Weathered Parchment Backdrop (1898 Natural History Archive) ──
    Canvas {
        id: parchmentCanvas
        anchors.fill: parent
        z: 0
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        function hash(n) {
            let x = Math.sin(n * 127.1 + 311.7) * 43758.5453;
            return x - Math.floor(x);
        }

        onPaint: {
            let ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            let vig = ctx.createRadialGradient(width * 0.5, height * 0.48, Math.min(width, height) * 0.25, width * 0.5, height * 0.5, Math.max(width, height) * 0.72);
            vig.addColorStop(0.0, "rgba(239, 227, 200, 0.25)");
            vig.addColorStop(0.7, "rgba(170, 140, 96, 0.14)");
            vig.addColorStop(1.0, "rgba(82, 58, 32, 0.42)");
            ctx.fillStyle = vig;
            ctx.fillRect(0, 0, width, height);

            let stains = [
                { x: 0.08, y: 0.09, r: 0.28, a: 0.16 },
                { x: 0.92, y: 0.15, r: 0.24, a: 0.14 },
                { x: 0.88, y: 0.88, r: 0.34, a: 0.20 },
                { x: 0.12, y: 0.82, r: 0.26, a: 0.15 }
            ];
            for (let sIdx = 0; sIdx < stains.length; sIdx++) {
                let st = stains[sIdx];
                let gx = width * st.x, gy = height * st.y, gr = width * st.r;
                let sg = ctx.createRadialGradient(gx, gy, 4, gx, gy, gr);
                sg.addColorStop(0, "rgba(118, 82, 42, " + st.a + ")");
                sg.addColorStop(1, "rgba(118, 82, 42, 0.0)");
                ctx.fillStyle = sg;
                ctx.fillRect(0, 0, width, height);
            }

            for (let i = 1; i <= 55; i++) {
                let px = hash(i * 3.1) * width;
                let py = hash(i * 7.7) * height;
                let pr = 0.6 + hash(i * 11.3) * 1.9;
                let alpha = 0.08 + hash(i * 5.3) * 0.18;
                ctx.fillStyle = (i % 4 === 0)
                    ? ("rgba(35, 25, 16, " + (alpha * 1.2) + ")")
                    : ("rgba(120, 82, 40, " + alpha + ")");
                ctx.beginPath();
                ctx.arc(px, py, pr, 0, Math.PI * 2);
                ctx.fill();
            }

            let p1 = root.s(5);
            let p2 = root.s(8);
            ctx.strokeStyle = "rgba(90, 72, 52, 0.55)";
            ctx.lineWidth = 1.2;
            ctx.strokeRect(p1 + 0.5, p1 + 0.5, width - p1 * 2 - 1, height - p1 * 2 - 1);

            ctx.strokeStyle = "rgba(90, 72, 52, 0.25)";
            ctx.lineWidth = 1;
            ctx.strokeRect(p2 + 0.5, p2 + 0.5, width - p2 * 2 - 1, height - p2 * 2 - 1);

            let cLen = root.s(12);
            ctx.strokeStyle = "rgba(142, 59, 37, 0.55)";
            ctx.lineWidth = 1.5;
            let corners = [
                [p1, p1, 1, 1],
                [width - p1, p1, -1, 1],
                [p1, height - p1, 1, -1],
                [width - p1, height - p1, -1, -1]
            ];
            for (let c = 0; c < corners.length; c++) {
                let cx = corners[c][0], cy = corners[c][1], dx = corners[c][2], dy = corners[c][3];
                ctx.beginPath();
                ctx.moveTo(cx + dx * cLen, cy);
                ctx.lineTo(cx, cy);
                ctx.lineTo(cx, cy + dy * cLen);
                ctx.stroke();
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.s(12)
        spacing: root.s(8)
        z: 1

        // ── 1. Antique Archive Header ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(9)

            Rectangle {
                Layout.preferredWidth: root.s(36)
                Layout.preferredHeight: root.s(36)
                radius: root.s(18)
                color: root.parchSheet
                border.width: 1.5
                border.color: root.frameDark

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: root.s(3)
                    radius: width / 2
                    color: Qt.alpha(root.swRust, 0.12)
                    border.width: 1
                    border.color: Qt.alpha(root.swRust, 0.55)
                }

                Text {
                    anchors.centerIn: parent
                    text: root.activeSection === "tasks" ? "󰄲" : "󰆋"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(15.5)
                    color: root.swRust
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: root.s(1)

                Text {
                    Layout.fillWidth: true
                    text: root.activeSection === "tasks" ? "FIELD ARCHIVE" : "JOURNAL ARCHIVE"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12.5)
                    font.bold: true
                    font.letterSpacing: 1.4
                    color: root.inkPrimary
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    Text {
                        text: root.activeSection === "notes"
                            ? ("NO. " + root.toRoman(root.activeNoteIndex + 1) + " · " + root.notes.length + (root.notes.length === 1 ? " SHEET" : " SHEETS"))
                            : ("LOG · " + Qt.formatDate(new Date(), "dd MMM yyyy").toUpperCase())
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8.5)
                        font.bold: true
                        font.letterSpacing: 0.8
                        color: root.swRust
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: root.toastMsg !== ""
                        text: "· ✓ " + root.toastMsg
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8.5)
                        font.bold: true
                        color: root.swSage
                        elide: Text.ElideRight
                    }
                }
            }

            Rectangle {
                implicitWidth: tabRow.implicitWidth + root.s(6)
                implicitHeight: root.s(28)
                radius: root.s(7)
                color: root.parchSoft
                border.width: 1
                border.color: root.frameDark

                RowLayout {
                    id: tabRow
                    anchors.centerIn: parent
                    spacing: root.s(2)

                    Repeater {
                        model: [
                            { id: "tasks", icon: "󰄲", label: "Tasks" },
                            { id: "notes", icon: "󰎞", label: "Notes" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool act: root.activeSection === modelData.id
                            implicitWidth: tIn.implicitWidth + root.s(10)
                            implicitHeight: root.s(22)
                            radius: root.s(5)
                            color: act ? root.espressoBg : "transparent"
                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                id: tIn
                                anchors.centerIn: parent
                                spacing: root.s(4)
                                Text {
                                    text: modelData.icon
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(10)
                                    color: act ? root.swOchre : root.inkSecondary
                                }
                                Text {
                                    text: modelData.label
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9.5)
                                    font.bold: act
                                    color: act ? root.espressoText : root.inkPrimary
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeSection = modelData.id
                            }
                        }
                    }
                }
            }
        }

        // Ornamental Archive Flourish Divider (— ❖ —)
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(root.frameDark, 0.4) }
            Text { text: "❖"; font.pixelSize: root.s(9); color: root.swRust }
            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.alpha(root.frameDark, 0.4) }
        }

        // ══════════════════════════════════════════════
        // SECTION A: FIELD TASKS
        // ══════════════════════════════════════════════
        ColumnLayout {
            visible: root.activeSection === "tasks"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.s(8)

            RowLayout {
                visible: root.totalCount > 0
                Layout.fillWidth: true
                spacing: root.s(8)

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(7)
                    radius: root.s(3.5)
                    color: root.parchSoft
                    border.width: 1
                    border.color: root.parchBorder
                    clip: true

                    Rectangle {
                        height: parent.height
                        width: Math.round(parent.width * root.progressRatio)
                        radius: parent.radius
                        color: root.progressRatio >= 1.0 ? root.swSage : root.swRust
                        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
                    }
                }

                Text {
                    text: Math.round(root.progressRatio * 100) + "%"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    font.bold: true
                    color: root.inkSecondary
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(42)

                Rectangle {
                    anchors.fill: parent; anchors.topMargin: root.s(2); anchors.leftMargin: root.s(1)
                    radius: root.s(8); color: root.parchShadow; opacity: 0.65
                }

                Rectangle {
                    anchors.fill: parent; anchors.bottomMargin: root.s(2)
                    radius: root.s(8); color: root.parchSheet
                    border.width: 1
                    border.color: todoIn.activeFocus ? root.swRust : root.parchBorder

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.s(9); anchors.rightMargin: root.s(6)
                        spacing: root.s(7)

                        Rectangle {
                            Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22); radius: root.s(6)
                            color: Qt.alpha(root.priorityColor(root.newPriority), 0.16)
                            border.width: 1; border.color: Qt.alpha(root.priorityColor(root.newPriority), 0.55)
                            Rectangle { anchors.centerIn: parent; width: root.s(8); height: root.s(8); radius: root.s(4); color: root.priorityColor(root.newPriority) }
                            MouseArea {
                                anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.newPriority = (root.newPriority + 1) % 3;
                                    root.showToast("Priority: " + root.priorityLabel(root.newPriority));
                                }
                            }
                        }

                        TextInput {
                            id: todoIn
                            Layout.fillWidth: true; Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: root.inkPrimary
                            font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(12)
                            selectionColor: Qt.alpha(root.swOchre, 0.35); selectedTextColor: root.inkPrimary
                            selectByMouse: true; clip: true
                            onAccepted: root.addTodo()
                            Text {
                                anchors.fill: parent; verticalAlignment: Text.AlignVCenter
                                visible: parent.text === ""; text: "Record a new task…"
                                color: root.inkMuted; font: parent.font
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: root.s(28); Layout.preferredHeight: root.s(28); radius: root.s(6)
                            color: todoIn.text.trim() !== "" ? (addMa.containsMouse ? root.swRust : root.espressoBg) : root.parchSoft
                            Text { anchors.centerIn: parent; text: "󰐕"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(14); color: todoIn.text.trim() !== "" ? root.espressoText : root.inkSecondary }
                            MouseArea { id: addMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.addTodo() }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(5)

                Repeater {
                    model: [
                        { id: "all",    label: "All",  cnt: root.totalCount },
                        { id: "active", label: "Open", cnt: root.activeCount },
                        { id: "done",   label: "Done", cnt: root.doneCount }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool sel: root.taskFilter === modelData.id
                        implicitWidth: fRow.implicitWidth + root.s(14); implicitHeight: root.s(24); radius: root.s(6)
                        color: sel ? root.espressoBg : root.parchCard
                        border.width: 1; border.color: sel ? root.espressoBg : root.parchBorder
                        RowLayout {
                            id: fRow; anchors.centerIn: parent; spacing: root.s(4)
                            Text { text: modelData.label; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: sel; color: sel ? root.espressoText : root.inkPrimary }
                            Text { text: modelData.cnt; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(8.5); color: sel ? root.swOchre : root.inkMuted }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.taskFilter = modelData.id }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: root.doneCount > 0
                    implicitWidth: clrRow.implicitWidth + root.s(12); implicitHeight: root.s(24); radius: root.s(6)
                    color: clrDoneMa.containsMouse ? Qt.alpha(root.swRust, 0.18) : "transparent"
                    border.width: 1; border.color: clrDoneMa.containsMouse ? root.swRust : root.parchBorder
                    RowLayout {
                        id: clrRow; anchors.centerIn: parent; spacing: root.s(4)
                        Text { text: "󰃢"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.swRust }
                        Text { text: "Clear"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: true; color: root.swRust }
                    }
                    MouseArea { id: clrDoneMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.requestClearCompleted() }
                }
            }

            ListView {
                Layout.fillWidth: true; Layout.fillHeight: true; clip: true
                spacing: root.s(7); model: root.filteredTodos; boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    anchors.centerIn: parent; visible: root.filteredTodos.length === 0; spacing: root.s(6)
                    Text { Layout.alignment: Qt.AlignHCenter; text: "󰆋"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(26); color: root.inkMuted }
                    Text { Layout.alignment: Qt.AlignHCenter; text: root.totalCount === 0 ? "Blank field log — add your first task" : "No entries in this filter"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10.5); color: root.inkSecondary }
                }

                delegate: Item {
                    id: taskWrap
                    required property var modelData
                    readonly property bool isEditing: root.editingId === modelData.id
                    readonly property color priCol: root.priorityColor(Number(modelData.priority || 0))

                    width: ListView.view.width
                    height: Math.max(root.s(46), tdRow.implicitHeight + root.s(18))

                    Rectangle { anchors.fill: parent; anchors.topMargin: root.s(2); anchors.leftMargin: root.s(1); radius: root.s(8); color: root.parchShadow; opacity: taskWrap.modelData.done ? 0.35 : 0.7 }

                    Rectangle {
                        anchors.fill: parent; anchors.bottomMargin: root.s(2); radius: root.s(8)
                        color: taskWrap.modelData.done ? root.parchSoft : root.parchSheet
                        border.width: 1; border.color: taskWrap.isEditing ? root.swRust : (cardMa.containsMouse ? root.frameDark : root.parchBorder)

                        Rectangle {
                            anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: root.s(6)
                            width: root.s(3); radius: root.s(1.5); color: taskWrap.modelData.done ? root.swSage : taskWrap.priCol
                        }

                        MouseArea { id: cardMa; anchors.fill: parent; hoverEnabled: true; z: -1 }

                        RowLayout {
                            id: tdRow
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: root.s(8); anchors.leftMargin: root.s(14); spacing: root.s(8)

                            Rectangle {
                                Layout.preferredWidth: root.s(19); Layout.preferredHeight: root.s(19); Layout.alignment: Qt.AlignTop; Layout.topMargin: root.s(1); radius: root.s(5)
                                color: taskWrap.modelData.done ? root.swSage : root.parchBg
                                border.width: 1.5; border.color: taskWrap.modelData.done ? root.swSage : root.frameDark
                                Text { anchors.centerIn: parent; visible: taskWrap.modelData.done; text: "󰄬"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11.5); color: root.parchSheet }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTodo(taskWrap.modelData.id) }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true; spacing: root.s(2)
                                Text {
                                    visible: !taskWrap.isEditing; Layout.fillWidth: true; text: taskWrap.modelData.text
                                    font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(11.5); font.strikeout: taskWrap.modelData.done
                                    color: taskWrap.modelData.done ? root.inkMuted : root.inkPrimary; wrapMode: Text.Wrap
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleTodo(taskWrap.modelData.id)
                                        onDoubleClicked: { root.editingId = taskWrap.modelData.id; editIn.text = taskWrap.modelData.text; editIn.forceActiveFocus(); editIn.selectAll(); }
                                    }
                                }
                                TextInput {
                                    id: editIn; visible: taskWrap.isEditing; Layout.fillWidth: true
                                    color: root.inkPrimary; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(11.5)
                                    selectionColor: Qt.alpha(root.swOchre, 0.35); selectByMouse: true; clip: true
                                    onAccepted: root.updateTodoText(taskWrap.modelData.id, text)
                                    Keys.onEscapePressed: root.editingId = ""
                                    onActiveFocusChanged: { if (!activeFocus && taskWrap.isEditing) root.updateTodoText(taskWrap.modelData.id, text); }
                                }
                                RowLayout {
                                    visible: !taskWrap.isEditing && (taskWrap.modelData.pinned || Number(taskWrap.modelData.priority || 0) > 0)
                                    spacing: root.s(6)
                                    Text { visible: Number(taskWrap.modelData.priority || 0) > 0 && !taskWrap.modelData.done; text: root.priorityLabel(Number(taskWrap.modelData.priority || 0)).toUpperCase(); font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(7.5); font.bold: true; color: taskWrap.priCol }
                                    Text { visible: taskWrap.modelData.pinned && !taskWrap.modelData.done; text: "󰐃 PINNED"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(7.5); font.bold: true; color: root.swRust }
                                }
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignTop; spacing: root.s(2)
                                Rectangle {
                                    visible: !taskWrap.isEditing && (cardMa.containsMouse || taskWrap.modelData.pinned)
                                    Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22); radius: root.s(5)
                                    color: pinMa.containsMouse ? root.parchSoft : "transparent"
                                    Text { anchors.centerIn: parent; text: "󰐃"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: taskWrap.modelData.pinned ? root.swRust : root.inkSecondary }
                                    MouseArea { id: pinMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.togglePin(taskWrap.modelData.id) }
                                }
                                Rectangle {
                                    visible: !taskWrap.isEditing && cardMa.containsMouse
                                    Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22); radius: root.s(5)
                                    color: cpMa.containsMouse ? root.parchSoft : "transparent"
                                    Text { anchors.centerIn: parent; text: "󰆏"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: root.inkSecondary }
                                    MouseArea { id: cpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyText(taskWrap.modelData.text, "Copied") }
                                }
                                Rectangle {
                                    Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22); radius: root.s(5)
                                    color: rmMa.containsMouse ? Qt.alpha(root.swRust, 0.16) : "transparent"
                                    Text { anchors.centerIn: parent; text: "󰅖"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: rmMa.containsMouse ? root.swRust : root.inkMuted }
                                    MouseArea { id: rmMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.requestRemoveTodo(taskWrap.modelData.id) }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ══════════════════════════════════════════════
        // SECTION B: 3D BOOK SPINE FLIP PARCHMENT JOURNAL
        // ══════════════════════════════════════════════
        ColumnLayout {
            visible: root.activeSection === "notes"
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: root.s(7)

            // ── Bookmark Tabs Strip ──
            RowLayout {
                Layout.fillWidth: true
                spacing: root.s(5)

                Flickable {
                    id: noteTabsFlick
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(28)
                    contentWidth: noteTabsRow.implicitWidth
                    contentHeight: height
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.HorizontalFlick

                    Row {
                        id: noteTabsRow
                        height: parent.height
                        spacing: root.s(4)

                        Repeater {
                            model: root.notes
                            delegate: Rectangle {
                                id: nTab
                                required property var modelData
                                required property int index
                                readonly property bool isAct: modelData.id === root.activeNoteId
                                readonly property var tabPalette: [root.swRust, root.swSage, root.swOchre, root.swTeal]
                                readonly property color stripCol: tabPalette[index % tabPalette.length]

                                height: root.s(26)
                                width: Math.min(root.s(132), nTabRow.implicitWidth + root.s(14))
                                anchors.verticalCenter: parent.verticalCenter
                                radius: root.s(6)
                                color: isAct ? root.parchSheet : (nTabMa.containsMouse ? root.parchCard : root.parchSoft)
                                border.width: 1
                                border.color: isAct ? root.frameDark : root.parchBorder
                                Behavior on color { ColorAnimation { duration: 120 } }

                                RowLayout {
                                    id: nTabRow
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, parent.width - root.s(10))
                                    spacing: root.s(5)

                                    Rectangle { width: root.s(6); height: root.s(6); radius: root.s(3); color: nTab.stripCol }

                                    Text {
                                        Layout.fillWidth: true
                                        text: nTab.modelData.title || ("Page " + (nTab.index + 1))
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(9.5)
                                        font.bold: nTab.isAct
                                        color: nTab.isAct ? root.inkPrimary : root.inkSecondary
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: root.notes.length > 1 && (nTab.isAct || nTabMa.containsMouse)
                                        text: "󰅖"
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: root.s(9)
                                        color: tabDelMa.containsMouse ? root.swRust : root.inkMuted
                                        MouseArea {
                                            id: tabDelMa
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.requestDeleteNote(nTab.modelData.id)
                                        }
                                    }
                                }

                                MouseArea {
                                    id: nTabMa
                                    anchors.fill: parent
                                    z: -1
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectNote(nTab.modelData.id, true)
                                }
                            }
                        }
                    }
                }

                // + New Page Button
                Rectangle {
                    Layout.preferredHeight: root.s(26)
                    implicitWidth: newBtnRow.implicitWidth + root.s(12)
                    radius: root.s(6)
                    color: newNoteMa.containsMouse ? root.swRust : root.espressoBg
                    Behavior on color { ColorAnimation { duration: 120 } }
                    RowLayout {
                        id: newBtnRow; anchors.centerIn: parent; spacing: root.s(3)
                        Text { text: "󰐕"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: root.espressoText }
                        Text { text: "New"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: true; color: root.espressoText }
                    }
                    MouseArea {
                        id: newNoteMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: root.addNote(true)
                    }
                }
            }

            // ── Fixed Book Frame (Header & Footer stay STILL; ONLY inner paper rotates in 3D!) ──
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: root.s(4)
                    anchors.leftMargin: root.s(4)
                    radius: root.s(8)
                    color: root.parchShadow
                    opacity: 0.65
                }

                Rectangle {
                    id: bookFrame
                    anchors.fill: parent
                    anchors.bottomMargin: root.s(3)
                    anchors.rightMargin: root.s(3)
                    radius: root.s(8)
                    color: root.parchUnder
                    border.width: 1.2
                    border.color: (noteArea.activeFocus || noteTitleIn.activeFocus) ? root.swRust : root.frameDark
                    clip: true

                    FontMetrics {
                        id: noteFm
                        font: noteArea.font
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        // ── FIXED Top Title & Actions Bar ──
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(36)
                            color: Qt.alpha(root.parchSoft, 0.72)

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(10)
                                anchors.rightMargin: root.s(8)
                                spacing: root.s(6)

                                Text { text: "󰏫"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10.5); color: root.swRust }

                                TextInput {
                                    id: noteTitleIn
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: root.inkPrimary
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(11.5)
                                    font.bold: true
                                    selectionColor: Qt.alpha(root.swOchre, 0.35)
                                    selectedTextColor: root.inkPrimary
                                    selectByMouse: true
                                    clip: true
                                    onTextChanged: {
                                        if (!root._loadingNote) {
                                            root.noteDirty = true;
                                            noteSaveTimer.restart();
                                        }
                                    }
                                    onAccepted: {
                                        root.saveCurrentNote(true);
                                        noteArea.forceActiveFocus();
                                    }
                                    Text {
                                        anchors.fill: parent
                                        verticalAlignment: Text.AlignVCenter
                                        visible: parent.text === ""
                                        text: "Entry title…"
                                        color: root.inkMuted
                                        font: parent.font
                                    }
                                }

                                // Manual Save Stamp
                                Rectangle {
                                    implicitWidth: svRow.implicitWidth + root.s(10)
                                    implicitHeight: root.s(22)
                                    radius: root.s(5)
                                    color: root.noteDirty
                                        ? (svMa.containsMouse ? Qt.darker(root.swSage, 1.1) : root.swSage)
                                        : (svMa.containsMouse ? Qt.alpha(root.swSage, 0.2) : "transparent")
                                    border.width: 1
                                    border.color: root.noteDirty ? root.swSage : Qt.alpha(root.swSage, 0.55)
                                    Behavior on color { ColorAnimation { duration: 120 } }

                                    RowLayout {
                                        id: svRow; anchors.centerIn: parent; spacing: root.s(3)
                                        Text { text: "󰆓"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.noteDirty ? root.parchSheet : root.swSage }
                                        Text { text: "SAVE"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(8); font.bold: true; color: root.noteDirty ? root.parchSheet : root.swSage }
                                    }
                                    MouseArea { id: svMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.saveCurrentNote(true) }
                                }

                                // Copy Button
                                Rectangle {
                                    visible: noteArea.text.trim() !== ""
                                    Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22); radius: root.s(5)
                                    color: nCpMa.containsMouse ? Qt.alpha(root.swTeal, 0.22) : "transparent"
                                    border.width: 1; border.color: Qt.alpha(root.swTeal, 0.5)
                                    Text { anchors.centerIn: parent; text: "󰆏"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.swTeal }
                                    MouseArea { id: nCpMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.copyText(noteArea.text, "Note copied") }
                                }

                                // Delete Page Button (opens confirmation)
                                Rectangle {
                                    Layout.preferredWidth: root.s(22); Layout.preferredHeight: root.s(22); radius: root.s(5)
                                    color: nDelMa.containsMouse ? Qt.alpha(root.swRust, 0.22) : "transparent"
                                    border.width: 1; border.color: Qt.alpha(root.swRust, 0.5)
                                    Text { anchors.centerIn: parent; text: "󰆴"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.swRust }
                                    MouseArea { id: nDelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.requestDeleteNote(root.activeNoteId) }
                                }
                            }

                            Rectangle { anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom; height: 1; color: root.parchBorder }
                        }

                        // ── 3D BOOK SPINE VIEWPORT ──
                        Item {
                            id: pageViewport
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true

                            // ── LAYER 1: Underneath Next-Page Preview ──
                            Rectangle {
                                id: nextUnderSheet
                                anchors.fill: parent
                                color: root.parchUnder
                                visible: root.flipMode === "next" && root.nextFlipProgress > 0.001
                                z: 1

                                Canvas {
                                    anchors.fill: parent
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onPaint: root.paintRuledPreview(getContext("2d"), width, height)
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.topMargin: root.s(8)
                                    anchors.leftMargin: root.s(34)
                                    anchors.rightMargin: root.s(14)
                                    anchors.bottomMargin: root.s(12)
                                    spacing: root.s(6)

                                    Text {
                                        text: root.nextPeekNote
                                            ? (root.nextPeekNote.isFresh ? "✦ NEW BLANK SHEET" : ("↳ " + root.nextPeekNote.title))
                                            : ""
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(10.5)
                                        font.bold: true
                                        color: root.swRust
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        text: root.nextPeekNote ? (root.nextPeekNote.content || "(Empty parchment sheet)") : ""
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        color: root.inkSecondary
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideRight
                                    }
                                }

                                // Dynamic Cast Shadow projected onto underneath page
                                Rectangle {
                                    readonly property real foldEdgeX: pageViewport.width * Math.cos(root.nextFlipProgress * Math.PI * 0.5)
                                    x: 0
                                    y: 0
                                    height: parent.height
                                    width: Math.min(parent.width, foldEdgeX + root.s(42))
                                    opacity: Math.max(0, (1.0 - root.nextFlipProgress) * 0.55)
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0;  color: Qt.rgba(0.125, 0.086, 0.047, 0.55) }
                                        GradientStop { position: 0.72; color: Qt.rgba(0.125, 0.086, 0.047, 0.28) }
                                        GradientStop { position: 1.0;  color: Qt.rgba(0.125, 0.086, 0.047, 0.0) }
                                    }
                                }
                            }

                            // ── LAYER 2: Active Live Paper Sheet (3D Spine Rotation 0° -> -90°) ──
                            Rectangle {
                                id: activeSheet
                                width: pageViewport.width
                                height: pageViewport.height
                                color: root.parchSheet
                                clip: true
                                z: 2

                                readonly property real flipP: root.flipMode === "next" ? root.nextFlipProgress : 0.0

                                transform: Rotation {
                                    origin.x: 0
                                    origin.y: activeSheet.height * 0.5
                                    axis { x: 0; y: 1; z: 0 }
                                    angle: -90 * activeSheet.flipP
                                }

                                // Permanent book-binding crease shadow along left spine
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: root.s(14)
                                    z: 4
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Qt.rgba(0.180, 0.133, 0.086, 0.22) }
                                        GradientStop { position: 0.4; color: Qt.rgba(0.180, 0.133, 0.086, 0.07) }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }

                                Flickable {
                                    id: noteFlick
                                    anchors.fill: parent
                                    clip: true
                                    boundsBehavior: Flickable.StopAtBounds

                                    ScrollBar.vertical: ScrollBar {
                                        policy: ScrollBar.AsNeeded
                                        width: root.s(4)
                                        contentItem: Rectangle { implicitWidth: root.s(4); radius: root.s(2); color: root.frameDark; opacity: 0.5 }
                                    }

                                    TextArea.flickable: TextArea {
                                        id: noteArea
                                        placeholderText: "Write your observations here…\n(Drag right edge or folded corner to flip in 3D)"
                                        placeholderTextColor: root.inkMuted
                                        color: root.inkPrimary
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12.5)
                                        selectionColor: Qt.alpha(root.swOchre, 0.38)
                                        selectedTextColor: root.inkPrimary
                                        wrapMode: TextArea.Wrap
                                        selectByMouse: true

                                        topPadding: root.s(8)
                                        bottomPadding: root.s(44)
                                        leftPadding: root.s(34)
                                        rightPadding: root.s(14)

                                        onTextChanged: {
                                            if (!root._loadingNote) {
                                                root.noteDirty = true;
                                                noteSaveTimer.restart();
                                            }
                                        }

                                        background: Canvas {
                                            id: ruledCanvas
                                            implicitHeight: Math.max(noteFlick.height, noteArea.contentHeight + noteArea.topPadding + noteArea.bottomPadding)
                                            property real lh: noteFm.lineSpacing > 0 ? noteFm.lineSpacing : root.s(19)
                                            property real asc: noteFm.ascent > 0 ? noteFm.ascent : root.s(13)

                                            onWidthChanged: requestPaint()
                                            onHeightChanged: requestPaint()
                                            onLhChanged: requestPaint()
                                            onAscChanged: requestPaint()

                                            onPaint: {
                                                let ctx = getContext("2d");
                                                ctx.clearRect(0, 0, width, height);

                                                let drawH = Math.max(height, noteFlick.height);
                                                let step = lh;
                                                if (step < 8) step = 18;

                                                let firstY = noteArea.topPadding + asc + 2.5;

                                                ctx.strokeStyle = root.ruleLine.toString();
                                                ctx.lineWidth = 1;
                                                ctx.beginPath();
                                                for (let y = firstY; y < drawH - 4; y += step) {
                                                    let py = Math.floor(y) + 0.5;
                                                    ctx.moveTo(0, py);
                                                    ctx.lineTo(width, py);
                                                }
                                                ctx.stroke();

                                                let mx = Math.floor(root.s(25)) + 0.5;
                                                ctx.strokeStyle = root.marginLine.toString();
                                                ctx.globalAlpha = 0.65;
                                                ctx.beginPath();
                                                ctx.moveTo(mx, 0);
                                                ctx.lineTo(mx, drawH);
                                                ctx.moveTo(mx - 2.5, 0);
                                                ctx.lineTo(mx - 2.5, drawH);
                                                ctx.stroke();
                                                ctx.globalAlpha = 1.0;
                                            }
                                        }
                                    }
                                }

                                // Dynamic 3D Lighting & Shading across the turning sheet
                                Rectangle {
                                    anchors.fill: parent
                                    visible: activeSheet.flipP > 0.002
                                    z: 7
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0;  color: Qt.rgba(0.14, 0.09, 0.05, activeSheet.flipP * 0.42) }
                                        GradientStop { position: 0.55; color: Qt.rgba(0.18, 0.12, 0.06, activeSheet.flipP * 0.16) }
                                        GradientStop { position: 0.88; color: Qt.rgba(1.0,  0.96, 0.86, Math.sin(activeSheet.flipP * Math.PI) * 0.24) }
                                        GradientStop { position: 1.0;  color: Qt.rgba(0.22, 0.15, 0.08, activeSheet.flipP * 0.35) }
                                    }
                                }

                                // Paper edge thickness rim on right border while flipping
                                Rectangle {
                                    visible: activeSheet.flipP > 0.002
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: root.s(2)
                                    color: "#CBB58D"
                                    z: 8
                                }

                                // Visual Folded Corner Hint (Bottom-Right)
                                Item {
                                    id: curlVisual
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    width: root.s(54)
                                    height: root.s(54)
                                    z: 6
                                    opacity: Math.max(0, 1.0 - activeSheet.flipP * 2.5)

                                    property real curlSize: (curlHitMa.containsMouse || rightEdgeMa.containsMouse) ? root.s(34) : root.s(24)
                                    Behavior on curlSize { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                                    Canvas {
                                        anchors.fill: parent
                                        property real cs: curlVisual.curlSize
                                        onCsChanged: requestPaint()
                                        onPaint: {
                                            let ctx = getContext("2d");
                                            ctx.clearRect(0, 0, width, height);
                                            let w = width, h = height, c = cs;

                                            ctx.beginPath();
                                            ctx.moveTo(w, h); ctx.lineTo(w - c, h); ctx.lineTo(w, h - c);
                                            ctx.closePath();
                                            let underGrad = ctx.createLinearGradient(w - c, h - c, w, h);
                                            underGrad.addColorStop(0, "#7A6548");
                                            underGrad.addColorStop(1, "#C9B48F");
                                            ctx.fillStyle = underGrad;
                                            ctx.fill();

                                            ctx.beginPath();
                                            ctx.moveTo(w - c - 4, h); ctx.lineTo(w - c, h - c); ctx.lineTo(w, h - c - 4); ctx.lineTo(w - c, h);
                                            ctx.closePath();
                                            ctx.fillStyle = "rgba(46, 36, 27, 0.16)";
                                            ctx.fill();

                                            ctx.beginPath();
                                            ctx.moveTo(w - c, h);
                                            ctx.quadraticCurveTo(w - c * 0.92, h - c * 0.92, w, h - c);
                                            ctx.lineTo(w - c, h - c);
                                            ctx.closePath();
                                            let flapGrad = ctx.createLinearGradient(w - c, h - c, w - c * 0.3, h - c * 0.3);
                                            flapGrad.addColorStop(0, "#F5EBD4");
                                            flapGrad.addColorStop(0.65, "#DECBA7");
                                            flapGrad.addColorStop(1, "#BFA77F");
                                            ctx.fillStyle = flapGrad;
                                            ctx.fill();
                                            ctx.strokeStyle = "rgba(90, 72, 52, 0.42)";
                                            ctx.lineWidth = 1;
                                            ctx.stroke();
                                        }
                                    }
                                }

                                // Cast shadow on activeSheet when previous page swings in over it
                                Rectangle {
                                    visible: root.flipMode === "prev" && root.prevFlipProgress < 0.999
                                    readonly property real edgeX: pageViewport.width * Math.cos(root.prevFlipProgress * Math.PI * 0.5)
                                    x: 0
                                    y: 0
                                    height: parent.height
                                    width: Math.min(parent.width, edgeX + root.s(44))
                                    opacity: Math.max(0, root.prevFlipProgress * 0.55)
                                    z: 9
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0;  color: Qt.rgba(0.125, 0.086, 0.047, 0.52) }
                                        GradientStop { position: 0.72; color: Qt.rgba(0.125, 0.086, 0.047, 0.26) }
                                        GradientStop { position: 1.0;  color: Qt.rgba(0.125, 0.086, 0.047, 0.0) }
                                    }
                                }
                            }

                            // ── LAYER 3: Previous Page Swinging Back In from Left Spine ──
                            Rectangle {
                                id: prevOverlaySheet
                                width: pageViewport.width
                                height: pageViewport.height
                                color: root.parchSheet
                                clip: true
                                visible: root.flipMode === "prev" && root.prevFlipProgress < 0.999
                                z: 5

                                transform: Rotation {
                                    origin.x: 0
                                    origin.y: prevOverlaySheet.height * 0.5
                                    axis { x: 0; y: 1; z: 0 }
                                    angle: -90 * root.prevFlipProgress
                                }

                                Canvas {
                                    anchors.fill: parent
                                    onWidthChanged: requestPaint()
                                    onHeightChanged: requestPaint()
                                    onPaint: root.paintRuledPreview(getContext("2d"), width, height)
                                }

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.topMargin: root.s(8)
                                    anchors.leftMargin: root.s(34)
                                    anchors.rightMargin: root.s(14)
                                    anchors.bottomMargin: root.s(12)
                                    spacing: root.s(6)

                                    Text {
                                        text: root.prevPeekNote ? ("↲ " + root.prevPeekNote.title) : ""
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(10.5)
                                        font.bold: true
                                        color: root.swRust
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        text: root.prevPeekNote ? (root.prevPeekNote.content || "(Empty parchment sheet)") : ""
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: root.s(12)
                                        color: root.inkPrimary
                                        wrapMode: Text.Wrap
                                        elide: Text.ElideRight
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0;  color: Qt.rgba(0.14, 0.09, 0.05, root.prevFlipProgress * 0.42) }
                                        GradientStop { position: 0.55; color: Qt.rgba(0.18, 0.12, 0.06, root.prevFlipProgress * 0.16) }
                                        GradientStop { position: 0.88; color: Qt.rgba(1.0,  0.96, 0.86, Math.sin(root.prevFlipProgress * Math.PI) * 0.24) }
                                        GradientStop { position: 1.0;  color: Qt.rgba(0.22, 0.15, 0.08, root.prevFlipProgress * 0.35) }
                                    }
                                }

                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: root.s(2)
                                    color: "#CBB58D"
                                }
                            }

                            // ── STATIONARY 3D DRAG ZONES (Zero Jitter!) ──
                            MouseArea {
                                id: leftPullMa
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: root.s(24)
                                z: 12
                                enabled: root.activeNoteIndex > 0
                                cursorShape: enabled ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.ArrowCursor
                                property real startX: 0

                                onPressed: mouse => {
                                    root.stopFlipAnims();
                                    startX = mouse.x;
                                    root.isDraggingPage = true;
                                    root.flipMode = "prev";
                                    root.prevFlipProgress = 0.96;
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return;
                                    let dx = Math.max(0, mouse.x - startX);
                                    let p = 0.96 - Math.min(0.96, dx / Math.max(1, pageViewport.width * 0.72));
                                    root.prevFlipProgress = p;
                                }
                                onReleased: {
                                    root.isDraggingPage = false;
                                    if (root.prevFlipProgress < 0.74) root.triggerPrevFlip();
                                    else root.cancelPrevFlip();
                                }
                                onCanceled: {
                                    root.isDraggingPage = false;
                                    root.cancelPrevFlip();
                                }
                            }

                            MouseArea {
                                id: rightEdgeMa
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: root.s(54)
                                width: root.s(20)
                                z: 12
                                hoverEnabled: true
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                property real startX: 0

                                onPressed: mouse => {
                                    root.stopFlipAnims();
                                    startX = mouse.x;
                                    root.isDraggingPage = true;
                                    root.flipMode = "next";
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return;
                                    let dx = Math.max(0, startX - mouse.x);
                                    root.nextFlipProgress = Math.min(1.0, dx / Math.max(1, pageViewport.width * 0.78));
                                }
                                onReleased: {
                                    root.isDraggingPage = false;
                                    if (root.nextFlipProgress > 0.24) root.triggerNextFlip();
                                    else root.cancelNextFlip();
                                }
                                onCanceled: {
                                    root.isDraggingPage = false;
                                    root.cancelNextFlip();
                                }
                            }

                            MouseArea {
                                id: curlHitMa
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                width: root.s(54)
                                height: root.s(54)
                                z: 13
                                hoverEnabled: true
                                cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                property real startX: 0
                                property bool movedEnough: false

                                onPressed: mouse => {
                                    root.stopFlipAnims();
                                    startX = mouse.x;
                                    movedEnough = false;
                                    root.isDraggingPage = true;
                                    root.flipMode = "next";
                                }
                                onPositionChanged: mouse => {
                                    if (!pressed) return;
                                    let dx = Math.max(0, startX - mouse.x);
                                    if (dx > 6) movedEnough = true;
                                    root.nextFlipProgress = Math.min(1.0, dx / Math.max(1, pageViewport.width * 0.78));
                                }
                                onReleased: {
                                    root.isDraggingPage = false;
                                    if (!movedEnough || root.nextFlipProgress > 0.22) {
                                        root.triggerNextFlip();
                                    } else {
                                        root.cancelNextFlip();
                                    }
                                }
                                onCanceled: {
                                    root.isDraggingPage = false;
                                    root.cancelNextFlip();
                                }
                            }
                        }

                        // ── FIXED Dark Espresso Archive Footer ──
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(30)
                            color: root.espressoBg

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(10)
                                anchors.rightMargin: root.s(10)
                                spacing: root.s(6)

                                Rectangle {
                                    width: root.s(6); height: root.s(6); radius: root.s(3)
                                    color: (noteSaveTimer.running || root.noteDirty) ? root.swOchre : root.swSage
                                }

                                Text {
                                    text: noteSaveTimer.running
                                        ? "Saving…"
                                        : (root.noteDirty ? "Unsaved" : "Saved")
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(9)
                                    color: root.espressoText
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    readonly property int words: noteArea.text.trim() === "" ? 0 : noteArea.text.trim().split(/\s+/).length
                                    text: words + "w · " + noteArea.lineCount + "L"
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8.5)
                                    color: Qt.alpha(root.espressoText, 0.72)
                                }

                                Rectangle {
                                    width: root.s(20); height: root.s(20); radius: root.s(5)
                                    color: prevPgMa.containsMouse && root.activeNoteIndex > 0 ? Qt.alpha(root.swOchre, 0.28) : "transparent"
                                    opacity: root.activeNoteIndex > 0 ? 1.0 : 0.35
                                    Text { anchors.centerIn: parent; text: "‹"; font.pixelSize: root.s(14); font.bold: true; color: root.espressoText }
                                    MouseArea {
                                        id: prevPgMa; anchors.fill: parent; hoverEnabled: true
                                        enabled: root.activeNoteIndex > 0
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: root.triggerPrevFlip()
                                    }
                                }

                                Text {
                                    text: (root.activeNoteIndex + 1) + "/" + Math.max(1, root.notes.length)
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8.5)
                                    font.bold: true
                                    color: root.swOchre
                                }

                                Rectangle {
                                    width: root.s(20); height: root.s(20); radius: root.s(5)
                                    color: nextPgMa.containsMouse ? Qt.alpha(root.swOchre, 0.28) : "transparent"
                                    Text { anchors.centerIn: parent; text: "›"; font.pixelSize: root.s(14); font.bold: true; color: root.espressoText }
                                    MouseArea {
                                        id: nextPgMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                        onClicked: root.triggerNextFlip()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ══════════════════════════════════════════════
    // VINTAGE CONFIRMATION DIALOG (ANTI-ACCIDENT DELETE)
    // ══════════════════════════════════════════════
    Rectangle {
        id: confirmOverlay
        anchors.fill: parent
        z: 100
        radius: root.radius
        visible: opacity > 0.01
        opacity: root.confirmOpen ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        color: Qt.rgba(0.10, 0.07, 0.04, 0.68)

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeConfirm()
        }

        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width - root.s(36), root.s(280))
            implicitHeight: cfmCol.implicitHeight + root.s(28)
            radius: root.s(11)
            color: root.parchSheet
            border.width: 1.5
            border.color: root.frameDark
            scale: root.confirmOpen ? 1.0 : 0.94
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: root.s(4)
                radius: root.s(8)
                color: "transparent"
                border.width: 1
                border.color: Qt.alpha(root.swRust, 0.35)
            }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: cfmCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(14)
                spacing: root.s(10)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(8)

                    Rectangle {
                        width: root.s(30); height: root.s(30); radius: root.s(15)
                        color: Qt.alpha(root.swRust, 0.16)
                        border.width: 1; border.color: Qt.alpha(root.swRust, 0.5)
                        Text {
                            anchors.centerIn: parent
                            text: "󰀪"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(15)
                            color: root.swRust
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.confirmTitle
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(12.5)
                        font.bold: true
                        color: root.inkPrimary
                        elide: Text.ElideRight
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.confirmBody
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10.5)
                    color: root.inkSecondary
                    wrapMode: Text.Wrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: root.s(4)
                    spacing: root.s(8)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(32)
                        radius: root.s(7)
                        color: cancelMa.containsMouse ? root.parchSoft : root.parchCard
                        border.width: 1; border.color: root.parchBorder
                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10.5)
                            font.bold: true
                            color: root.inkPrimary
                        }
                        MouseArea {
                            id: cancelMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeConfirm()
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(32)
                        radius: root.s(7)
                        color: delOkMa.containsMouse ? Qt.darker(root.swRust, 1.12) : root.swRust
                        Text {
                            anchors.centerIn: parent
                            text: "Delete"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10.5)
                            font.bold: true
                            color: root.parchSheet
                        }
                        MouseArea {
                            id: delOkMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                let fn = root.confirmCallback;
                                root.closeConfirm();
                                if (typeof fn === "function") fn();
                            }
                        }
                    }
                }
            }
        }
    }
}