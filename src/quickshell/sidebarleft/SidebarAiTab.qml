import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Item {
    id: root
    property var sidebarRoot: null
    readonly property bool isBrutal: ThemeBackend.brutalUi
    function s(val) { return Scaler.s(val); }
    function shq(v) { return "'" + String(v).replace(/'/g, "'\\''") + "'"; }

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() {
            root.cfgRev++;
            if (root.sessions.length === 0) Qt.callLater(() => root.loadSessions());
        }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var cfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
    }

    readonly property var presetModels: [
        { id: "gemini-2.5-flash",         name: "Gemini 2.5 Flash",  provider: "gemini",   endpoint: "" },
        { id: "gemini-3-flash-preview",   name: "Gemini 3 Flash",    provider: "gemini",   endpoint: "" },
        { id: "mistral-medium-2505",      name: "Mistral Medium 3",  provider: "openai",   endpoint: "https://api.mistral.ai/v1/chat/completions" },
        { id: "gpt-4o-mini",              name: "GPT-4o Mini",       provider: "openai",   endpoint: "https://api.openai.com/v1/chat/completions" },
        { id: "gpt-4o",                   name: "GPT-4o",            provider: "openai",   endpoint: "https://api.openai.com/v1/chat/completions" },
        { id: "deepseek-chat",            name: "DeepSeek Chat",     provider: "openai",   endpoint: "https://api.deepseek.com/v1/chat/completions" },
        { id: "llama3.2",                 name: "Ollama · llama3.2", provider: "ollama",   endpoint: "http://localhost:11434/api/chat" },
        { id: "opencode",                 name: "OpenCode (local)",  provider: "opencode", endpoint: "" }
    ]

    readonly property var personas: [
        { id: "default", label: "Default",  icon: "󰧑", prompt: "" },
        { id: "khmer",   label: "Khmer",    icon: "󰗊", prompt: "Always reply clearly and concisely in Khmer (ភាសាខ្មែរ) with technical terms in English." },
        { id: "coder",   label: "Coder",    icon: "󰅩", prompt: "You are an expert programmer. Give clean, working code with minimal fluff." },
        { id: "linux",   label: "Hyprland", icon: "󱂬", prompt: "You are a CachyOS / Arch Linux / Hyprland / Quickshell QML expert." },
        { id: "concise", label: "Short",    icon: "󰉸", prompt: "Be ultra-concise. Answer in short bullet points." }
    ]
    property string activePersonaId: cfg.aiPersona || "default"
    readonly property var activePersonaObj: {
        for (let i = 0; i < personas.length; i++) {
            if (personas[i].id === activePersonaId) return personas[i];
        }
        return personas[0];
    }

    function setPersona(id) {
        activePersonaId = id;
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.aiPersona = id;
        Config.setSetting("sidebar", next);
    }

    property var ollamaModels: []
    readonly property var allModels: presetModels.concat(ollamaModels)

    readonly property string provider: cfg.aiProvider || "gemini"
    readonly property string modelName: cfg.aiModel || (provider === "gemini" ? "gemini-2.5-flash" : (provider === "openai" ? "gpt-4o-mini" : (provider === "opencode" ? "opencode" : "llama3.2")))
    readonly property string endpoint: cfg.aiEndpoint || (provider === "openai" ? "https://api.openai.com/v1/chat/completions" : "http://localhost:11434/api/chat")
    readonly property string apiKey: {
        let keys = cfg.aiKeys || {};
        return keys[provider] || cfg.aiApiKey || "";
    }

    property bool showModelPicker: false
    property bool showSessionManager: false
    property bool renamingSession: false
    property bool showMsgMenu: false
    property int msgMenuIndex: -1
    property string msgMenuContent: ""
    property string msgMenuRole: "user"
    property real msgMenuX: 0
    property real msgMenuY: 0
    property bool busy: false
    property bool wasStopped: false
    property string statusToast: ""

    // Edit & Undo/Redo state
    property int editingIndex: -1
    property var editingBackup: []
    property var redoStack: []

    // OpenCode keeps its own session so the chat continues across messages.
    property string ocSessionId: ""
    property var sessions: []
    property int currentSession: 0
    property int sessionsRev: 0
    property string attachedFile: ""
    property int ocLevel: cfg.aiOcLevel !== undefined ? Number(cfg.aiOcLevel) : 0
    ListModel { id: msgModel }
    readonly property int msgCount: msgModel.count

    readonly property var currentSessionObj: {
        let _r = root.sessionsRev;
        return (root.sessions.length > 0 && root.currentSession >= 0 && root.currentSession < root.sessions.length)
            ? root.sessions[root.currentSession] : null;
    }
    readonly property var currentMessages: root.currentSessionObj ? (root.currentSessionObj.messages || []) : []

    function flashToast(txt) {
        root.statusToast = txt;
        toastTimer.restart();
    }

    Timer {
        id: toastTimer
        interval: 1800
        onTriggered: root.statusToast = ""
    }

    Timer {
        id: saveSessionsTimer
        interval: 500
        repeat: false
        onTriggered: {
            let next = Object.assign({}, Config.getSetting("sidebar", {}));
            next.aiSessions = JSON.parse(JSON.stringify(root.sessions));
            Config.setSetting("sidebar", next);
        }
    }

    function saveSessions() {
        root.sessionsRev++;
        saveSessionsTimer.restart();
    }

    function loadSessions() {
        let stored = cfg.aiSessions;
        let rawList = (Array.isArray(stored) && stored.length > 0)
            ? JSON.parse(JSON.stringify(stored))
            : [{ title: "New chat", messages: [], ocSessionId: "" }];
        for (let s = 0; s < rawList.length; s++) {
            let msgs = Array.isArray(rawList[s].messages) ? rawList[s].messages : [];
            rawList[s].messages = msgs.filter(m => m && typeof m.content === "string" && m.content.trim() !== "").map(m => ({
                role: (m.role === "assistant" || m.role === "user") ? m.role : "user",
                content: String(m.content)
            }));
        }
        root.sessions = rawList;
        root.currentSession = Math.max(0, Math.min(root.currentSession, root.sessions.length - 1));
        root.sessionsRev++;
        root.rebuildMessages();
    }

    function rebuildMessages() {
        msgModel.clear();
        let msgs = root.currentMessages;
        for (let i = 0; i < msgs.length; i++) {
            let m = msgs[i];
            if (m && typeof m.content === "string" && m.content.trim() !== "") {
                msgModel.append({
                    role: (m.role === "assistant" || m.role === "user") ? m.role : "user",
                    content: String(m.content)
                });
            }
        }
        root.ocSessionId = root.currentSessionObj ? (root.currentSessionObj.ocSessionId || "") : "";
        if (msgList) msgList.positionViewAtEnd();
    }

    function syncCurrentSession() {
        if (!root.currentSessionObj) return;
        root.currentSessionObj.messages = [];
        for (let i = 0; i < msgModel.count; i++) {
            let it = msgModel.get(i);
            root.currentSessionObj.messages.push({ role: it.role, content: it.content });
        }
        root.currentSessionObj.ocSessionId = root.ocSessionId;
        root.saveSessions();
    }

    function newSession() {
        cancelEdit();
        root.redoStack = [];
        root.sessions.push({ title: "New chat", messages: [], ocSessionId: "" });
        root.currentSession = root.sessions.length - 1;
        root.rebuildMessages();
        root.saveSessions();
        inputBox.forceActiveFocus();
    }

    function selectSession(idx) {
        if (idx < 0 || idx >= root.sessions.length || idx === root.currentSession) return;
        cancelEdit();
        root.redoStack = [];
        root.currentSession = idx;
        root.renamingSession = false;
        root.rebuildMessages();
    }

    function switchSession(delta) {
        selectSession(root.currentSession + delta);
    }

    function deleteSession(idx) {
        if (idx < 0 || idx >= root.sessions.length) return;
        cancelEdit();
        root.redoStack = [];
        if (root.sessions.length <= 1) {
            root.sessions = [{ title: "New chat", messages: [], ocSessionId: "" }];
            root.currentSession = 0;
        } else {
            root.sessions.splice(idx, 1);
            if (root.currentSession >= root.sessions.length) {
                root.currentSession = root.sessions.length - 1;
            } else if (idx < root.currentSession) {
                root.currentSession--;
            }
        }
        root.rebuildMessages();
        root.saveSessions();
        flashToast("Tab closed");
    }

    function closeOtherSessions() {
        if (!root.currentSessionObj || root.sessions.length <= 1) return;
        let keep = JSON.parse(JSON.stringify(root.currentSessionObj));
        root.sessions = [keep];
        root.currentSession = 0;
        root.rebuildMessages();
        root.saveSessions();
        flashToast("Closed other tabs");
    }

    function closeEmptySessions() {
        let filtered = root.sessions.filter((s, idx) => (s.messages && s.messages.length > 0) || idx === root.currentSession);
        if (filtered.length === 0) filtered = [{ title: "New chat", messages: [], ocSessionId: "" }];
        root.sessions = filtered;
        root.currentSession = Math.min(root.currentSession, root.sessions.length - 1);
        root.rebuildMessages();
        root.saveSessions();
        flashToast("Cleaned empty tabs");
    }

    function renameCurrentSession(newTitle) {
        let t = (newTitle || "").trim();
        if (t !== "" && root.currentSessionObj) {
            root.currentSessionObj.title = t;
            root.saveSessions();
        }
        root.renamingSession = false;
    }

    // Smart Undo: pops last turn, saves it to redoStack, and restores user prompt into composer!
    function undoLast() {
        if (root.busy || !root.currentSessionObj) return;
        let msgs = root.currentMessages;
        if (msgs.length === 0) return;
        let removed = [];
        if (msgs.length > 0 && msgs[msgs.length - 1].role === "assistant") {
            removed.unshift(msgs.pop());
        }
        if (msgs.length > 0 && msgs[msgs.length - 1].role === "user") {
            let u = msgs.pop();
            removed.unshift(u);
            if (inputBox.text.trim() === "") {
                inputBox.text = u.content;
                inputBox.cursorPosition = inputBox.text.length;
                inputBox.forceActiveFocus();
            }
        }
        if (removed.length > 0) {
            root.redoStack.push(removed);
            root.rebuildMessages();
            root.saveSessions();
            flashToast("Undone · text restored to editor");
        }
    }

    function redoLast() {
        if (root.busy || !root.currentSessionObj || root.redoStack.length === 0) return;
        let turn = root.redoStack.pop();
        let msgs = root.currentMessages;
        for (let i = 0; i < turn.length; i++) {
            msgs.push(turn[i]);
        }
        if (turn.length > 0 && turn[0].role === "user" && inputBox.text === turn[0].content) {
            inputBox.text = "";
        }
        root.rebuildMessages();
        root.saveSessions();
        flashToast("Redone");
    }

    // Start editing any user message in place
    function startEditMessage(index) {
        if (root.busy || !root.currentSessionObj) return;
        let msgs = root.currentMessages;
        if (index < 0 || index >= msgs.length) return;
        root.editingBackup = JSON.parse(JSON.stringify(msgs));
        root.editingIndex = index;
        let targetText = msgs[index].content;
        while (msgs.length > index) msgs.pop();
        root.rebuildMessages();
        inputBox.text = targetText;
        inputBox.cursorPosition = inputBox.text.length;
        inputBox.forceActiveFocus();
        root.showMsgMenu = false;
    }

    function cancelEdit() {
        if (root.editingIndex < 0) return;
        if (root.currentSessionObj && root.editingBackup.length > 0) {
            root.currentSessionObj.messages = JSON.parse(JSON.stringify(root.editingBackup));
            root.rebuildMessages();
            root.saveSessions();
        }
        root.editingIndex = -1;
        root.editingBackup = [];
        inputBox.text = "";
    }

    function deleteSingleMessage(index) {
        if (root.busy || !root.currentSessionObj) return;
        let msgs = root.currentMessages;
        if (index < 0 || index >= msgs.length) return;
        let removed = msgs.splice(index, 1);
        if (removed.length > 0) root.redoStack.push(removed);
        root.rebuildMessages();
        root.saveSessions();
        root.showMsgMenu = false;
        flashToast("Message deleted");
    }

    function retryFromMessage(index) {
        if (root.busy || !root.currentSessionObj) return;
        let msgs = root.currentMessages;
        if (index < 0 || index >= msgs.length) return;
        // Find the user prompt at or right before `index`
        let userIdx = index;
        while (userIdx >= 0 && msgs[userIdx].role !== "user") userIdx--;
        if (userIdx < 0) return;
        let promptText = msgs[userIdx].content;
        while (msgs.length > userIdx) msgs.pop();
        root.rebuildMessages();
        root.saveSessions();
        root.showMsgMenu = false;
        inputBox.text = promptText;
        root.sendPrompt();
    }

    function stopGeneration() {
        root.wasStopped = true;
        aiProc.running = false;
        root.busy = false;
        root.syncCurrentSession();
        flashToast("Stopped");
    }

    function clearChat() {
        if (root.currentMessages.length > 0) {
            root.redoStack.push(JSON.parse(JSON.stringify(root.currentMessages)));
        }
        cancelEdit();
        msgModel.clear();
        root.ocSessionId = "";
        if (root.currentSessionObj) {
            root.currentSessionObj.messages = [];
            root.currentSessionObj.ocSessionId = "";
            root.currentSessionObj.title = "New chat";
        }
        root.saveSessions();
        flashToast("Chat cleared (Undo available)");
    }

    function exportChatToClipboard() {
        let msgs = root.currentMessages;
        if (msgs.length === 0) return;
        let lines = ["# " + (root.currentSessionObj ? root.currentSessionObj.title : "AI Chat") + "\n"];
        for (let i = 0; i < msgs.length; i++) {
            lines.push("## " + (msgs[i].role === "user" ? "You" : "AI") + "\n" + msgs[i].content + "\n");
        }
        Quickshell.execDetached(["wl-copy", lines.join("\n")]);
        flashToast("Full chat copied");
    }

    function openMsgMenu(index, content, role, px, py) {
        root.msgMenuIndex = index;
        root.msgMenuContent = content;
        root.msgMenuRole = role || "user";
        root.msgMenuX = Math.max(root.s(6), Math.min(px, root.width - root.s(184)));
        root.msgMenuY = Math.max(root.s(6), Math.min(py, root.height - root.s(188)));
        root.showMsgMenu = true;
    }

    function copyText(txt) {
        Quickshell.execDetached(["wl-copy", txt]);
        root.showMsgMenu = false;
        flashToast("Copied to clipboard");
    }

    function copyMsg() {
        copyText(root.msgMenuContent);
    }

    function undoFrom(index) {
        if (root.busy || !root.currentSessionObj) return;
        let msgs = root.currentMessages;
        let removed = [];
        while (msgs.length > index) removed.unshift(msgs.pop());
        if (removed.length > 0) {
            root.redoStack.push(removed);
            if (removed[0].role === "user" && inputBox.text.trim() === "") {
                inputBox.text = removed[0].content;
            }
        }
        root.rebuildMessages();
        root.saveSessions();
        root.showMsgMenu = false;
        flashToast("Rewound to message");
    }

    function forkFrom(index) {
        if (root.busy) return;
        let msgs = root.currentMessages;
        let copy = [];
        for (let i = 0; i <= index && i < msgs.length; i++) copy.push(JSON.parse(JSON.stringify(msgs[i])));
        let baseTitle = root.currentSessionObj ? root.currentSessionObj.title : "Chat";
        root.sessions.push({ title: "Fork · " + baseTitle.slice(0, 22), messages: copy, ocSessionId: "" });
        root.currentSession = root.sessions.length - 1;
        root.rebuildMessages();
        root.saveSessions();
        root.showMsgMenu = false;
        flashToast("Forked into new tab");
    }

    function insertClipboardContext() {
        clipReadProc.running = false;
        clipReadProc.running = true;
    }

    Process {
        id: clipReadProc
        command: ["wl-paste", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: {
                let clip = (text || "").trim();
                if (!clip) {
                    root.flashToast("Clipboard is empty");
                    return;
                }
                let prefix = inputBox.text.trim() !== "" ? (inputBox.text + "\n```\n") : "```\n";
                inputBox.text = prefix + clip.slice(0, 4000) + "\n```\n";
                inputBox.cursorPosition = inputBox.text.length;
                inputBox.forceActiveFocus();
                root.flashToast("Clipboard inserted");
            }
        }
    }

    function setOcLevel(level) {
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.aiOcLevel = level;
        Config.setSetting("sidebar", next);
        root.ocLevel = level;
        root.showModelPicker = false;
    }

    // OpenCode model picker (models come straight from `opencode models`)
    property var ocModels: []
    property string ocSearch: ""
    readonly property string ocSelectedModel: cfg.aiOcModel || ""
    readonly property string ocModelLabel: {
        let m = root.ocSelectedModel;
        if (!m) return "choose model";
        let p = m.split("/");
        return p[p.length - 1];
    }
    readonly property string composerModelLabel: root.provider === "opencode" ? root.ocModelLabel : root.modelName
    readonly property var filteredOcModels: {
        if (!root.showModelPicker || root.provider !== "opencode") return [];
        let q = root.ocSearch.trim().toLowerCase();
        let list = root.ocModels || [];
        if (!q) return list;
        return list.filter(m => m.id.toLowerCase().indexOf(q) !== -1 || m.name.toLowerCase().indexOf(q) !== -1);
    }

    function detectOpenCodeModels() {
        ocModelsProc.running = false;
        ocModelsProc.command = ["bash", "-c", "exec \"$(command -v opencode || echo \"$HOME/.opencode/bin/opencode\")\" models"];
        ocModelsProc.running = true;
    }

    function selectOcModel(id) {
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.aiProvider = "opencode";
        next.aiModel = "opencode";
        next.aiOcModel = id;
        Config.setSetting("sidebar", next);
        root.showModelPicker = false;
    }

    function selectModel(m) {
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.aiProvider = m.provider;
        next.aiModel = m.id;
        if (m.endpoint) next.aiEndpoint = m.endpoint;
        else if (m.provider === "ollama") next.aiEndpoint = "http://localhost:11434/api/chat";
        Config.setSetting("sidebar", next);
        showModelPicker = false;
    }

    function saveApiKey(val) {
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        let keys = Object.assign({}, next.aiKeys || {});
        keys[provider] = val.trim();
        next.aiKeys = keys;
        next.aiApiKey = val.trim();
        Config.setSetting("sidebar", next);
    }

    function detectOllama() {
        ollamaProc.running = false;
        ollamaProc.command = ["curl", "-fsSL", "--max-time", "2", "http://localhost:11434/api/tags"];
        ollamaProc.running = true;
    }

    Process {
        id: ollamaProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let obj = JSON.parse(text);
                    if (obj && Array.isArray(obj.models)) {
                        root.ollamaModels = obj.models.map(m => ({
                            id: m.name,
                            name: "Ollama · " + m.name,
                            provider: "ollama",
                            endpoint: "http://localhost:11434/api/chat"
                        }));
                    }
                } catch (e) {}
            }
        }
    }

    Loader {
        id: aiImagePicker
        active: false
        function openPicker() {
            active = true;
            Qt.callLater(() => { if (item) item.openPicker(); });
        }
        sourceComponent: Component {
            ImagePicker {
                rootObj: root.sidebarRoot
                onImageSelected: (path, name) => { root.attachedFile = path; }
            }
        }
    }

    Process {
        id: ocModelsProc
        stdout: StdioCollector {
            onStreamFinished: {
                let lines = text.split(/\r?\n/).map(l => l.trim()).filter(l => l !== "");
                lines.sort((a, b) => a.localeCompare(b));
                root.ocModels = lines.map(id => {
                    let p = id.split("/");
                    return { id: id, name: p[p.length - 1] };
                });
            }
        }
    }

    Component.onCompleted: {
        loadSessions();
    }

    onShowModelPickerChanged: {
        if (showModelPicker) {
            if (root.ollamaModels.length === 0) root.detectOllama();
            if (root.ocModels.length === 0) root.detectOpenCodeModels();
        }
    }

    function sendPrompt() {
        let prompt = inputBox.text.trim();
        if (prompt === "" || busy) return;
        if (provider !== "ollama" && provider !== "opencode" && apiKey.trim() === "") {
            msgModel.append({ role: "assistant", content: "Missing API key for " + provider.toUpperCase() + ". Click the model button above to paste your API key." });
            showModelPicker = true;
            return;
        }
        root.editingIndex = -1;
        root.editingBackup = [];
        root.redoStack = [];
        inputBox.text = "";
        let shown = prompt + (root.attachedFile !== "" ? "\n󰈊 " + root.attachedFile.split("/").pop() : "");
        msgModel.append({ role: "user", content: shown });
        if (root.currentSessionObj && (msgModel.count === 1 || root.currentSessionObj.title === "New chat")) {
            root.currentSessionObj.title = prompt.replace(/\s+/g, " ").slice(0, 26);
        }
        root.syncCurrentSession();
        busy = true;
        msgList.positionViewAtEnd();

        let sysPrompt = root.activePersonaObj ? root.activePersonaObj.prompt : "";
        let history = [];
        if (sysPrompt && provider !== "opencode") {
            history.push({ role: provider === "gemini" ? "user" : "system", content: sysPrompt });
        }
        for (let i = 0; i < msgModel.count; i++) {
            let it = msgModel.get(i);
            history.push({ role: it.role, content: it.content });
        }

        aiProc.running = false;
        if (provider === "gemini") {
            let url = "https://generativelanguage.googleapis.com/v1beta/models/" + encodeURIComponent(modelName) + ":generateContent?key=" + encodeURIComponent(apiKey);
            let body = JSON.stringify({
                contents: history.map(m => ({ role: m.role === "assistant" ? "model" : "user", parts: [{ text: m.content }] }))
            });
            aiProc.command = ["curl", "-sS", "--max-time", "60", "-H", "Content-Type: application/json", "-d", body, url];
        } else if (provider === "openai") {
            let body = JSON.stringify({ model: modelName, messages: history });
            aiProc.command = ["curl", "-sS", "--max-time", "60", "-H", "Content-Type: application/json", "-H", "Authorization: Bearer " + apiKey, "-d", body, endpoint];
        } else if (provider === "opencode") {
            let cmd = "\"$(command -v opencode || echo \"$HOME/.opencode/bin/opencode\")\" run --format json";
            if (root.ocSelectedModel !== "") {
                let model = root.ocSelectedModel + (root.ocLevel === 1 ? "#high" : "");
                cmd += " --model " + shq(model);
            }
            if (root.ocSessionId !== "") cmd += " --session " + shq(root.ocSessionId);
            if (root.attachedFile !== "") cmd += " --file " + shq(root.attachedFile);
            let finalPrompt = sysPrompt ? ("[" + sysPrompt + "]\n\n" + prompt) : prompt;
            cmd += " " + shq(finalPrompt) + " < /dev/null";
            aiProc.command = ["bash", "-c", "exec " + cmd];
            root.attachedFile = "";
        } else {
            let body = JSON.stringify({ model: modelName, messages: history, stream: false });
            aiProc.command = ["curl", "-sS", "--max-time", "90", "-H", "Content-Type: application/json", "-d", body, endpoint];
        }
        aiProc.running = true;
    }

    Process {
        id: aiProc
        onExited: {
            if (root.provider === "opencode") {
                Quickshell.execDetached(["pkill", "-f", "opencode serve --service"]);
            }
            if (root.busy) {
                root.busy = false;
                root.wasStopped = false;
                root.syncCurrentSession();
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                if (root.wasStopped) {
                    root.wasStopped = false;
                    root.syncCurrentSession();
                    return;
                }
                let reply = "";
                if (root.provider === "opencode") {
                    let parts = [];
                    let lines = text.split(/\r?\n/);
                    for (let i = 0; i < lines.length; i++) {
                        let line = lines[i].trim();
                        if (!line) continue;
                        try {
                            let o = JSON.parse(line);
                            if (o.sessionID) root.ocSessionId = o.sessionID;
                            if (o.type === "text" && o.part && typeof o.part.text === "string") parts.push(o.part.text);
                            else if (o.type === "error") parts.push("Error: " + JSON.stringify(o));
                        } catch (e) {}
                    }
                    reply = parts.join("\n").trim();
                } else try {
                    let obj = JSON.parse(text);
                    if (obj.message && obj.message.content) reply = obj.message.content;
                    else if (obj.choices && obj.choices[0] && obj.choices[0].message) reply = obj.choices[0].message.content;
                    else if (obj.candidates && obj.candidates[0] && obj.candidates[0].content && obj.candidates[0].content.parts) reply = obj.candidates[0].content.parts.map(p => p.text || "").join("");
                    else if (obj.error) reply = "Error: " + (obj.error.message || JSON.stringify(obj.error));
                } catch (e) {
                    reply = text.trim() || "No response. Click the model button above to pick a model or set your API key.";
                }
                if (reply === "") reply = "No response. Click the model button above to pick a model or set your API key.";
                msgModel.append({ role: "assistant", content: reply });
                msgList.positionViewAtEnd();
                root.syncCurrentSession();
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(7)

        // ── 1. Top Header Bar: Model Selector + Undo/Redo + Export + Clear ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(5)

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(32)
                radius: root.isBrutal ? root.s(6) : root.s(9)
                color: root.isBrutal
                    ? (modBtnMa.containsMouse || root.showModelPicker ? ThemeBackend.brutalYellow : "#ffffff")
                    : (modBtnMa.containsMouse || root.showModelPicker
                        ? ThemeBackend.surface1
                        : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.78))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : (root.showModelPicker ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.09))

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.s(10)
                    anchors.rightMargin: root.s(10)
                    spacing: root.s(6)

                    Text {
                        text: "󰧑"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(14)
                        color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.provider === "opencode"
                            ? ("OPENCODE · " + root.ocModelLabel)
                            : (root.provider.toUpperCase() + " · " + root.modelName)
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.weight: root.isBrutal ? Font.Bold : Font.DemiBold
                        color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        elide: Text.ElideRight
                    }
                    Text {
                        text: root.showModelPicker ? "▴" : "▾"
                        font.pixelSize: root.s(11)
                        color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext0
                    }
                }

                MouseArea {
                    id: modBtnMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showModelPicker = !root.showModelPicker
                }
            }

            // Smart Undo button (restores last prompt to editor)
            Rectangle {
                visible: !root.busy && root.msgCount > 0
                implicitWidth: undoTopRow.implicitWidth + root.s(12)
                implicitHeight: root.s(32)
                radius: root.isBrutal ? root.s(6) : root.s(9)
                color: root.isBrutal
                    ? (undoTopMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                    : (undoTopMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.78))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : (undoTopMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.45) : Qt.rgba(1, 1, 1, 0.08))
                RowLayout {
                    id: undoTopRow
                    anchors.centerIn: parent
                    spacing: root.s(4)
                    Text { text: "󰕌"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                    Text { text: "Undo"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10.5); font.bold: true; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text }
                }
                MouseArea { id: undoTopMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.undoLast() }
            }

            // Redo button
            Rectangle {
                visible: !root.busy && root.redoStack.length > 0
                implicitWidth: root.s(32)
                implicitHeight: root.s(32)
                radius: root.isBrutal ? root.s(6) : root.s(9)
                color: root.isBrutal
                    ? (redoTopMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                    : (redoTopMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.22) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.78))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(1, 1, 1, 0.08)
                Text { anchors.centerIn: parent; text: "󰑎"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(13); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                MouseArea { id: redoTopMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.redoLast() }
            }

            // Copy full chat button
            Rectangle {
                visible: root.msgCount > 0
                implicitWidth: root.s(32)
                implicitHeight: root.s(32)
                radius: root.isBrutal ? root.s(6) : root.s(9)
                color: root.isBrutal
                    ? (expMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                    : (expMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.75))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(1, 1, 1, 0.07)
                Text { anchors.centerIn: parent; text: "󰆏"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(13); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1 }
                MouseArea { id: expMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.exportChatToClipboard() }
            }

            // Clear current chat
            Rectangle {
                implicitWidth: clrTxt.implicitWidth + root.s(14)
                implicitHeight: root.s(32)
                radius: root.isBrutal ? root.s(6) : root.s(9)
                color: root.isBrutal
                    ? (clrMa.containsMouse ? ThemeBackend.brutalCoral : "#ffffff")
                    : (clrMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.22) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.75))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : (clrMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.45) : Qt.rgba(1, 1, 1, 0.07))
                Text { id: clrTxt; anchors.centerIn: parent; text: "Clear"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10.5); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : (clrMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext1) }
                MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.clearChat() }
            }
        }

        // ── 2. Visual Chat Session Tabs Bar (Switch, Close/Delete Tab, Rename, + New Tab, Manage) ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(5)

            // Scrollable pill tabs for every chat session
            Flickable {
                id: sessTabsFlick
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(30)
                contentWidth: sessTabsRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: sessTabsRow
                    height: parent.height
                    spacing: root.s(5)

                    Repeater {
                        model: {
                            let _r = root.sessionsRev;
                            return root.sessions;
                        }
                        delegate: Rectangle {
                            id: sessPill
                            required property var modelData
                            required property int index
                            readonly property bool active: index === root.currentSession
                            readonly property string tabTitle: (modelData && modelData.title) ? modelData.title : ("Chat " + (index + 1))
                            readonly property int countBadge: (modelData && Array.isArray(modelData.messages)) ? modelData.messages.length : 0

                            height: root.s(28)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(root.s(165), Math.max(root.s(78), sessInnerRow.implicitWidth + root.s(16)))
                            radius: root.isBrutal ? root.s(6) : root.s(8)
                            color: root.isBrutal
                                ? (active ? ThemeBackend.brutalYellow : (sessTabMa.containsMouse ? ThemeBackend.brutalCreamAlt : "#ffffff"))
                                : (active
                                    ? Qt.alpha(ThemeBackend.mauve, 0.22)
                                    : (sessTabMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.68)))
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                            border.color: root.isBrutal ? ThemeBackend.brutalInk : (active ? Qt.alpha(ThemeBackend.mauve, 0.55) : Qt.rgba(1, 1, 1, 0.08))
                            Behavior on color { ColorAnimation { duration: 120 } }

                            MouseArea {
                                id: sessTabMa
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.MiddleButton) {
                                        root.deleteSession(sessPill.index);
                                    } else if (mouse.button === Qt.RightButton) {
                                        root.selectSession(sessPill.index);
                                        root.renamingSession = true;
                                    } else {
                                        root.selectSession(sessPill.index);
                                    }
                                }
                                onDoubleClicked: {
                                    root.selectSession(sessPill.index);
                                    root.renamingSession = true;
                                }
                            }

                            RowLayout {
                                id: sessInnerRow
                                anchors.fill: parent
                                anchors.leftMargin: root.s(8)
                                anchors.rightMargin: root.s(5)
                                spacing: root.s(4)

                                Text {
                                    text: sessPill.active ? "󰻞" : "󰭹"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(11)
                                    color: root.isBrutal
                                        ? (sessPill.active ? ThemeBackend.brutalInk : ThemeBackend.brutalPurple)
                                        : (sessPill.active ? ThemeBackend.mauve : ThemeBackend.subtext0)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    Layout.maximumWidth: root.s(100)
                                    text: sessPill.tabTitle
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10.5)
                                    font.weight: root.isBrutal ? (sessPill.active ? Font.Bold : Font.Medium) : (sessPill.active ? Font.DemiBold : Font.Normal)
                                    color: root.isBrutal ? ThemeBackend.brutalInk : (sessPill.active ? ThemeBackend.text : ThemeBackend.subtext1)
                                    elide: Text.ElideRight
                                }

                                // Delete / Close this chat tab button (✕)
                                Rectangle {
                                    Layout.preferredWidth: root.s(17)
                                    Layout.preferredHeight: root.s(17)
                                    radius: root.s(5)
                                    color: root.isBrutal
                                        ? (delTabMa.containsMouse ? ThemeBackend.brutalCoral : "transparent")
                                        : (delTabMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.32) : "transparent")

                                    Text {
                                        anchors.centerIn: parent
                                        text: "✕"
                                        font.pixelSize: root.s(9)
                                        color: root.isBrutal ? ThemeBackend.brutalInk : (delTabMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0)
                                    }

                                    MouseArea {
                                        id: delTabMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.deleteSession(sessPill.index)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // + New Chat Tab button
            Rectangle {
                Layout.preferredHeight: root.s(28)
                implicitWidth: newTabRow.implicitWidth + root.s(12)
                radius: root.isBrutal ? root.s(6) : root.s(8)
                color: root.isBrutal
                    ? (sessNewMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                    : (sessNewMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.25) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.78))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.35)
                RowLayout {
                    id: newTabRow
                    anchors.centerIn: parent
                    spacing: root.s(3)
                    Text { text: "＋"; font.pixelSize: root.s(12); font.bold: true; color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                    Text { text: "New"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10); font.bold: true; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve }
                }
                MouseArea {
                    id: sessNewMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.newSession()
                }
            }

            // Manage Tabs Drawer toggle button
            Rectangle {
                Layout.preferredWidth: root.s(28)
                Layout.preferredHeight: root.s(28)
                radius: root.isBrutal ? root.s(6) : root.s(8)
                color: root.isBrutal
                    ? (root.showSessionManager || sessMgrMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                    : (root.showSessionManager || sessMgrMa.containsMouse
                        ? Qt.alpha(ThemeBackend.mauve, 0.22)
                        : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.78))
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : (root.showSessionManager ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08))
                Text {
                    anchors.centerIn: parent
                    text: "󰓩"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(13)
                    color: root.isBrutal ? ThemeBackend.brutalInk : (root.showSessionManager ? ThemeBackend.mauve : ThemeBackend.subtext1)
                }
                MouseArea {
                    id: sessMgrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showSessionManager = !root.showSessionManager
                }
            }
        }

        // ── Inline Rename Bar (triggered on double-click / right-click on tab or from Tab Manager) ──
        Rectangle {
            visible: root.renamingSession
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(32)
            radius: root.isBrutal ? root.s(6) : root.s(8)
            color: root.isBrutal ? ThemeBackend.brutalCream : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.92)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve
            layer.enabled: root.isBrutal && root.visible && visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.s(8)
                anchors.rightMargin: root.s(6)
                spacing: root.s(6)

                Text { text: "󰏫"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(13); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                TextInput {
                    id: renameInput
                    Layout.fillWidth: true
                    text: root.currentSessionObj ? root.currentSessionObj.title : ""
                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    selectByMouse: true
                    clip: true
                    onVisibleChanged: if (visible) { text = root.currentSessionObj ? root.currentSessionObj.title : ""; forceActiveFocus(); selectAll(); }
                    onAccepted: root.renameCurrentSession(text)
                }
                Rectangle {
                    implicitWidth: root.s(44); implicitHeight: root.s(22); radius: root.s(6)
                    color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    Text { anchors.centerIn: parent; text: "Save"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10); font.bold: true; color: root.isBrutal ? "#ffffff" : ThemeBackend.crust }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.renameCurrentSession(renameInput.text) }
                }
                Rectangle {
                    implicitWidth: root.s(22); implicitHeight: root.s(22); radius: root.s(6)
                    color: root.isBrutal ? "#ffffff" : ThemeBackend.surface1
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    Text { anchors.centerIn: parent; text: "✕"; font.pixelSize: root.s(10); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext0 }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.renamingSession = false }
                }
            }
        }

        // ── Tab Manager Drawer (switch, rename, delete individual tabs, clean empty, close others) ──
        Rectangle {
            visible: root.showSessionManager
            Layout.fillWidth: true
            Layout.preferredHeight: sessMgrCol.implicitHeight + root.s(16)
            radius: root.isBrutal ? root.s(6) : root.s(11)
            color: root.isBrutal ? ThemeBackend.brutalCream : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.94)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.4)
            layer.enabled: root.isBrutal && root.visible && visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                id: sessMgrCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(8)
                spacing: root.s(6)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    Text {
                        text: "Manage Chat Tabs (" + root.sessions.length + ")"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.bold: true
                        color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        implicitWidth: renBtnTxt.implicitWidth + root.s(10); implicitHeight: root.s(22); radius: root.s(6)
                        color: root.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { id: renBtnTxt; anchors.centerIn: parent; text: "󰏫 Rename"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.renamingSession = true; root.showSessionManager = false; } }
                    }
                    Rectangle {
                        implicitWidth: clnBtnTxt.implicitWidth + root.s(10); implicitHeight: root.s(22); radius: root.s(6)
                        color: root.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { id: clnBtnTxt; anchors.centerIn: parent; text: "Clean Empty"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.closeEmptySessions() }
                    }
                    Rectangle {
                        visible: root.sessions.length > 1
                        implicitWidth: cloBtnTxt.implicitWidth + root.s(10); implicitHeight: root.s(22); radius: root.s(6)
                        color: root.isBrutal ? ThemeBackend.brutalCoral : Qt.alpha(ThemeBackend.red, 0.18)
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { id: cloBtnTxt; anchors.centerIn: parent; text: "Close Others"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.red }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.closeOtherSessions() }
                    }
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(root.s(150), contentHeight)
                    implicitHeight: contentHeight
                    clip: true
                    spacing: root.s(3)
                    model: {
                        let _r = root.sessionsRev;
                        return root.showSessionManager ? root.sessions : [];
                    }
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        width: ListView.view.width
                        height: root.s(28)
                        radius: root.isBrutal ? root.s(6) : root.s(7)
                        readonly property bool isCur: index === root.currentSession
                        color: root.isBrutal
                            ? (isCur ? ThemeBackend.brutalYellow : (rowSessMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                            : (isCur ? Qt.alpha(ThemeBackend.mauve, 0.2) : (rowSessMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.45)))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(8)
                            anchors.rightMargin: root.s(6)
                            spacing: root.s(6)

                            Text {
                                text: (index + 1) + "."
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                            }
                            Text {
                                Layout.fillWidth: true
                                text: (modelData && modelData.title) ? modelData.title : "New chat"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10.5)
                                font.bold: isCur
                                color: root.isBrutal ? ThemeBackend.brutalInk : (isCur ? ThemeBackend.mauve : ThemeBackend.text)
                                elide: Text.ElideRight
                            }
                            Text {
                                text: ((modelData && modelData.messages) ? modelData.messages.length : 0) + " msgs"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9.5)
                                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                            }
                            Rectangle {
                                Layout.preferredWidth: root.s(20); Layout.preferredHeight: root.s(20); radius: root.s(5)
                                color: root.isBrutal
                                    ? (rowDelMa.containsMouse ? ThemeBackend.brutalCoral : "transparent")
                                    : (rowDelMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.28) : "transparent")
                                Text { anchors.centerIn: parent; text: "󰆴"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: root.isBrutal ? ThemeBackend.brutalInk : (rowDelMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0) }
                                MouseArea { id: rowDelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.deleteSession(index) }
                            }
                        }
                        MouseArea {
                            id: rowSessMa
                            anchors.fill: parent
                            anchors.rightMargin: root.s(28)
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectSession(index)
                        }
                    }
                }
            }
        }

        // ── 3. Inline Model Picker + API Key Drawer ──
        Rectangle {
            visible: root.showModelPicker
            Layout.fillWidth: true
            Layout.preferredHeight: pickerCol.implicitHeight + root.s(18)
            radius: root.isBrutal ? root.s(6) : root.s(12)
            color: root.isBrutal ? ThemeBackend.brutalCream : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.94)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)
            layer.enabled: root.isBrutal && root.visible && visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                id: pickerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(9)
                spacing: root.s(6)

                Text {
                    text: "Choose AI Provider / Model"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    font.weight: Font.Bold
                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.subtext1
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: root.s(5)

                    Repeater {
                        model: root.allModels
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: root.modelName === modelData.id && root.provider === modelData.provider
                            implicitWidth: mLbl.implicitWidth + root.s(14)
                            implicitHeight: root.s(26)
                            radius: root.isBrutal ? root.s(6) : root.s(8)
                            color: root.isBrutal
                                ? (sel ? ThemeBackend.brutalPurple : (mMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                                : (sel ? ThemeBackend.mauve : (mMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.55)))
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk

                            Text {
                                id: mLbl
                                anchors.centerIn: parent
                                text: modelData.name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                font.weight: sel ? Font.Bold : Font.Normal
                                color: root.isBrutal ? (sel ? "#ffffff" : ThemeBackend.brutalInk) : (sel ? ThemeBackend.crust : ThemeBackend.text)
                            }

                            MouseArea {
                                id: mMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectModel(modelData)
                            }
                        }
                    }
                }

                // OpenCode: searchable list of the real models from `opencode models`
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.provider === "opencode"
                    spacing: root.s(6)

                    Text {
                        text: "OpenCode model"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        font.bold: true
                        color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(30)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal ? "#ffffff" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.75)
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : (ocSearchIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.1))

                        TextInput {
                            id: ocSearchIn
                            anchors.fill: parent
                            anchors.leftMargin: root.s(8)
                            anchors.rightMargin: root.s(8)
                            verticalAlignment: TextInput.AlignVCenter
                            color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            clip: true
                            onTextChanged: root.ocSearch = text

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: parent.text === ""
                                text: "Search models…"
                                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0
                                font: parent.font
                            }
                        }
                    }


                    Text {
                        Layout.fillWidth: true
                        text: root.ocModels.length === 0
                            ? "Loading models…"
                            : (root.ocModels.length + " models" + (root.ocSearch !== "" ? " · " + root.filteredOcModels.length + " match" : ""))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9)
                        color: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(164)
                        implicitHeight: root.s(164)
                        clip: true
                        model: root.filteredOcModels
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                        delegate: Rectangle {
                            required property var modelData
                            width: ListView.view.width
                            implicitHeight: root.s(32)
                            color: root.isBrutal
                                ? (ocModelMa.containsMouse ? ThemeBackend.brutalYellow : (root.ocSelectedModel === modelData.id ? "#ffffff" : "#ffffff"))
                                : (ocModelMa.containsMouse
                                    ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.9)
                                    : "transparent")
                            border.width: root.isBrutal && (root.ocSelectedModel === modelData.id || ocModelMa.containsMouse) ? Math.max(1.5, root.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk
                            radius: root.isBrutal ? root.s(6) : root.s(7)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(8)
                                anchors.rightMargin: root.s(8)
                                spacing: 0
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10)
                                    font.bold: root.ocSelectedModel === modelData.id
                                    color: root.isBrutal
                                        ? (root.ocSelectedModel === modelData.id ? ThemeBackend.brutalPurple : ThemeBackend.brutalInk)
                                        : (root.ocSelectedModel === modelData.id ? ThemeBackend.mauve : ThemeBackend.text)
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.id
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8)
                                    color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: ocModelMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectOcModel(modelData.id)
                            }
                        }
                    }
                }

                // Reasoning / effort level for OpenCode models
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.provider === "opencode"
                    spacing: root.s(6)

                    Text {
                        text: "Level"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        font.bold: true
                        color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1
                    }

                    Repeater {
                        model: [{ label: "Normal", level: 0 }, { label: "High", level: 1 }]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredHeight: root.s(24)
                            implicitWidth: lvTxt.implicitWidth + root.s(14)
                            radius: root.isBrutal ? root.s(6) : root.s(7)
                            color: root.isBrutal
                                ? (root.ocLevel === modelData.level ? ThemeBackend.brutalPurple : (lvMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                                : (root.ocLevel === modelData.level
                                    ? ThemeBackend.mauve
                                    : (lvMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.55)))
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                            border.color: ThemeBackend.brutalInk
                            Text {
                                id: lvTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(9)
                                font.bold: root.ocLevel === modelData.level
                                color: root.isBrutal
                                    ? (root.ocLevel === modelData.level ? "#ffffff" : ThemeBackend.brutalInk)
                                    : (root.ocLevel === modelData.level ? ThemeBackend.crust : ThemeBackend.text)
                            }
                            MouseArea {
                                id: lvMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.setOcLevel(modelData.level)
                            }
                        }
                    }
                }

                // Inline API key input (local providers need no key)
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.provider !== "ollama" && root.provider !== "opencode"
                    spacing: root.s(6)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(30)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal ? "#ffffff" : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.75)
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : (keyIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.1))

                        TextInput {
                            id: keyIn
                            anchors.fill: parent
                            anchors.leftMargin: root.s(8)
                            anchors.rightMargin: root.s(8)
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            text: root.apiKey
                            color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            clip: true
                            onEditingFinished: root.saveApiKey(text)

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: parent.text === ""
                                text: "Paste " + root.provider.toUpperCase() + " API key..."
                                color: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0
                                font: parent.font
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: gkTxt.implicitWidth + root.s(12)
                        implicitHeight: root.s(30)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { id: gkTxt; anchors.centerIn: parent; text: "Get Key"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["xdg-open", root.provider === "gemini" ? "https://aistudio.google.com/app/apikey" : "https://platform.openai.com/api-keys"])
                        }
                    }
                }
            }
        }

        // ── 4. Messages List with Inline Edit / Undo / Retry / Copy / Delete Actions ──
        ListView {
            id: msgList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: root.s(10)
            model: msgModel

            // Rich Empty State with Quick Starter Cards
            ColumnLayout {
                anchors.centerIn: parent
                width: Math.min(parent.width - root.s(16), root.s(340))
                visible: msgModel.count === 0
                spacing: root.s(10)

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    width: root.s(42); height: root.s(42); radius: root.isBrutal ? root.s(6) : root.s(13)
                    color: root.isBrutal ? ThemeBackend.brutalPurple : Qt.alpha(ThemeBackend.mauve, 0.16)
                    border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                    border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.35)
                    layer.enabled: root.isBrutal && root.visible && visible
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowColor: ThemeBackend.brutalInk
                        shadowOpacity: 1.0
                        shadowBlur: 0.0
                        shadowVerticalOffset: root.s(3)
                        shadowHorizontalOffset: root.s(3)
                    }
                    Text {
                        anchors.centerIn: parent
                        text: "󰧑"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(20)
                        color: root.isBrutal ? "#ffffff" : ThemeBackend.mauve
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "How can I help you today?"
                    horizontalAlignment: Text.AlignHCenter
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    font.weight: root.isBrutal ? Font.Black : Font.Bold
                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: root.s(6)
                    rowSpacing: root.s(6)

                    Repeater {
                        model: [
                            { icon: "󰗊", title: "បកប្រែភាសាខ្មែរ", prompt: "ជួយបកប្រែអត្ថបទនេះមកជាភាសាខ្មែរឲ្យស្អាត៖\n" },
                            { icon: "󰅩", title: "កែ និងពន្យល់កូដ", prompt: "ជួយពិនិត្យ កែ bug និងពន្យល់កូដនេះ៖\n" },
                            { icon: "󰆍", title: "Linux / Hyprland", prompt: "ប្រាប់ command លើ Arch / CachyOS / Hyprland សម្រាប់៖ " },
                            { icon: "󰉸", title: "សង្ខេបខ្លីៗ", prompt: "ជួយសង្ខេបចំណុចសំខាន់ៗជា bullet ខ្លីៗ៖\n" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: root.s(36)
                            radius: root.isBrutal ? root.s(6) : root.s(9)
                            color: root.isBrutal
                                ? (quickCardMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                                : (quickCardMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.18) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65))
                            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                            border.color: root.isBrutal ? ThemeBackend.brutalInk : (quickCardMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.45) : Qt.rgba(1, 1, 1, 0.08))

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: root.s(9)
                                anchors.rightMargin: root.s(8)
                                spacing: root.s(6)
                                Text { text: modelData.icon; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(13); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10.5)
                                    font.weight: root.isBrutal ? Font.Bold : Font.Medium
                                    color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                                    elide: Text.ElideRight
                                }
                            }
                            MouseArea {
                                id: quickCardMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    inputBox.text = modelData.prompt;
                                    inputBox.cursorPosition = inputBox.text.length;
                                    inputBox.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            delegate: Item {
                id: msgItem
                readonly property int msgIdx: index
                readonly property string msgRole: (typeof role !== "undefined" && role) ? String(role) : "user"
                readonly property string msgContent: (typeof content !== "undefined" && content) ? String(content) : ""
                width: msgList.width
                readonly property bool mine: msgRole === "user"
                implicitHeight: msgCol.implicitHeight

                ColumnLayout {
                    id: msgCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: root.s(3)

                    // Sender header + inline action pills (Edit, Retry, Undo, Copy, Delete)
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.s(4)

                        Item { visible: msgItem.mine; Layout.fillWidth: true }

                        Text {
                            text: msgItem.mine ? "You" : (root.provider === "opencode" ? "OpenCode" : root.provider.toUpperCase())
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(9.5)
                            font.bold: true
                            color: root.isBrutal
                                ? (msgItem.mine ? ThemeBackend.brutalPurple : ThemeBackend.brutalOnCreamSub)
                                : (msgItem.mine ? ThemeBackend.mauve : ThemeBackend.subtext0)
                        }

                        // Inline quick action bar right on the message!
                        Row {
                            spacing: root.s(3)

                            // Edit button (User messages)
                            Rectangle {
                                visible: msgItem.mine && !root.busy
                                implicitWidth: editRow.implicitWidth + root.s(8)
                                implicitHeight: root.s(19)
                                radius: root.s(5)
                                color: root.isBrutal
                                    ? (editBtnMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                                    : (editBtnMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.25) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7))
                                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                border.color: ThemeBackend.brutalInk
                                Row {
                                    id: editRow
                                    anchors.centerIn: parent
                                    spacing: root.s(3)
                                    Text { text: "󰏫"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve }
                                    Text { text: "Edit"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text }
                                }
                                MouseArea {
                                    id: editBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.startEditMessage(msgItem.msgIdx)
                                }
                            }

                            // Retry / Regenerate button
                            Rectangle {
                                visible: !root.busy
                                implicitWidth: retryRow.implicitWidth + root.s(8)
                                implicitHeight: root.s(19)
                                radius: root.s(5)
                                color: root.isBrutal
                                    ? (retryBtnMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                                    : (retryBtnMa.containsMouse ? Qt.alpha(ThemeBackend.blue, 0.25) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7))
                                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                border.color: ThemeBackend.brutalInk
                                Row {
                                    id: retryRow
                                    anchors.centerIn: parent
                                    spacing: root.s(3)
                                    Text { text: "󰑐"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue }
                                    Text { text: msgItem.mine ? "Retry" : "Regen"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text }
                                }
                                MouseArea {
                                    id: retryBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.retryFromMessage(msgItem.msgIdx)
                                }
                            }

                            // Copy button
                            Rectangle {
                                implicitWidth: root.s(20)
                                implicitHeight: root.s(19)
                                radius: root.s(5)
                                color: root.isBrutal
                                    ? (copyBtnMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                                    : (copyBtnMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7))
                                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                border.color: ThemeBackend.brutalInk
                                Text { anchors.centerIn: parent; text: "󰆏"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1 }
                                MouseArea {
                                    id: copyBtnMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.copyText(msgItem.msgContent)
                                }
                            }


                            // Undo to here button (User messages)
                            Rectangle {
                                visible: msgItem.mine && !root.busy
                                implicitWidth: root.s(20)
                                implicitHeight: root.s(19)
                                radius: root.s(5)
                                color: root.isBrutal
                                    ? (undoHereMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                                    : (undoHereMa.containsMouse ? Qt.alpha(ThemeBackend.yellow, 0.25) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7))
                                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                border.color: ThemeBackend.brutalInk
                                Text { anchors.centerIn: parent; text: "󰕌"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.yellow }
                                MouseArea {
                                    id: undoHereMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.undoFrom(msgItem.msgIdx)
                                }
                            }

                            // Delete single message button
                            Rectangle {
                                visible: !root.busy
                                implicitWidth: root.s(20)
                                implicitHeight: root.s(19)
                                radius: root.s(5)
                                color: root.isBrutal
                                    ? (delMsgMa.containsMouse ? ThemeBackend.brutalCoral : "#ffffff")
                                    : (delMsgMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.25) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7))
                                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                                border.color: ThemeBackend.brutalInk
                                Text { anchors.centerIn: parent; text: "󰆴"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? (delMsgMa.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalCoral) : (delMsgMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0) }
                                MouseArea {
                                    id: delMsgMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.deleteSingleMessage(msgItem.msgIdx)
                                }
                            }
                        }

                        Item { visible: !msgItem.mine; Layout.fillWidth: true }
                    }

                    Rectangle {
                        Layout.alignment: msgItem.mine ? Qt.AlignRight : Qt.AlignLeft
                        Layout.preferredWidth: Math.min(msgList.width - root.s(36), Math.max(root.s(110), msgMetrics.advanceWidth + root.s(24)))
                        implicitHeight: msgText.implicitHeight + root.s(18)
                        radius: root.isBrutal ? root.s(6) : root.s(12)
                        color: root.isBrutal
                            ? (msgItem.mine ? ThemeBackend.brutalPurple : "#ffffff")
                            : (msgItem.mine
                                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.22)
                                : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.78))
                        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                        border.color: root.isBrutal
                            ? ThemeBackend.brutalInk
                            : (msgItem.mine
                                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.42)
                                : Qt.rgba(1, 1, 1, 0.08))
                        layer.enabled: root.isBrutal && root.visible && visible && !msgItem.mine
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: ThemeBackend.brutalInk
                            shadowOpacity: 1.0
                            shadowBlur: 0.0
                            shadowVerticalOffset: root.s(3)
                            shadowHorizontalOffset: root.s(3)
                        }

                        TextMetrics {
                            id: msgMetrics
                            font: msgText.font
                            text: msgItem.msgContent
                        }

                        TextEdit {
                            id: msgText
                            anchors.fill: parent
                            anchors.margins: root.s(9)
                            text: msgItem.msgContent
                            readOnly: true
                            selectByMouse: true
                            wrapMode: TextEdit.Wrap
                            color: root.isBrutal ? (msgItem.mine ? "#ffffff" : ThemeBackend.brutalInk) : ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(12)
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: mouse => {
                                let p = mapToItem(root, mouse.x, mouse.y);
                                root.openMsgMenu(msgItem.msgIdx, msgItem.msgContent, msgItem.msgRole, p.x, p.y);
                            }
                        }
                    }
                }
            }
        }

        // ── Status Toast / Thinking / Editing Banner ──
        RowLayout {
            Layout.fillWidth: true
            visible: root.busy || root.statusToast !== "" || root.editingIndex >= 0
            spacing: root.s(6)

            // Editing mode banner
            Rectangle {
                visible: root.editingIndex >= 0
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(26)
                radius: root.isBrutal ? root.s(6) : root.s(8)
                color: root.isBrutal ? ThemeBackend.brutalYellow : Qt.alpha(ThemeBackend.mauve, 0.16)
                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.45)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.s(8)
                    anchors.rightMargin: root.s(6)
                    spacing: root.s(6)
                    Text { text: "󰏫"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve }
                    Text {
                        Layout.fillWidth: true
                        text: "Editing message #" + (root.editingIndex + 1) + " · Enter to resend"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        font.bold: true
                        color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve
                        elide: Text.ElideRight
                    }
                    Rectangle {
                        implicitWidth: cancelEdTxt.implicitWidth + root.s(10)
                        implicitHeight: root.s(18)
                        radius: root.s(5)
                        color: root.isBrutal ? "#ffffff" : ThemeBackend.surface1
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { id: cancelEdTxt; anchors.centerIn: parent; text: "Cancel"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cancelEdit() }
                    }
                }
            }

            // Thinking indicator
            Rectangle {
                visible: root.busy
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: thinkTxt.implicitWidth + root.s(22)
                implicitHeight: root.s(26)
                radius: root.isBrutal ? root.s(6) : root.s(13)
                color: root.isBrutal ? "#ffffff" : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.14)
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.38)
                Text {
                    id: thinkTxt
                    anchors.centerIn: parent
                    text: "󰧑  Thinking…"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    font.bold: root.isBrutal
                    color: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                }
            }

            // Toast notification pill
            Rectangle {
                visible: root.statusToast !== "" && !root.busy && root.editingIndex < 0
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: toastTxt.implicitWidth + root.s(20)
                implicitHeight: root.s(24)
                radius: root.isBrutal ? root.s(6) : root.s(12)
                color: root.isBrutal ? ThemeBackend.brutalTeal : Qt.alpha(ThemeBackend.green, 0.16)
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.green, 0.4)
                Text {
                    id: toastTxt
                    anchors.centerIn: parent
                    text: "✓  " + root.statusToast
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    font.bold: true
                    color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.green
                }
            }
        }

        // Attached file chip
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(28)
            visible: root.attachedFile !== ""
            radius: root.isBrutal ? root.s(6) : root.s(8)
            color: root.isBrutal ? ThemeBackend.brutalYellow : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.14)
            border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.35)
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.s(8)
                anchors.rightMargin: root.s(8)
                spacing: root.s(6)
                Text { text: "󰈊"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve }
                Text {
                    Layout.fillWidth: true
                    text: root.attachedFile.split("/").pop()
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    font.bold: root.isBrutal
                    color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                    elide: Text.ElideRight
                }
                Text { text: "✕"; font.pixelSize: root.s(10); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext0 }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.attachedFile = ""
                }
            }
        }

        // ── 5. Persona & Quick Actions Strip above Composer ──
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(24)
            contentWidth: personaRow.implicitWidth
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick

            Row {
                id: personaRow
                height: parent.height
                spacing: root.s(5)

                Repeater {
                    model: root.personas
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool act: root.activePersonaId === modelData.id
                        height: root.s(22)
                        anchors.verticalCenter: parent.verticalCenter
                        implicitWidth: pInRow.implicitWidth + root.s(12)
                        radius: root.s(6)
                        color: root.isBrutal
                            ? (act ? ThemeBackend.brutalPurple : (pMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                            : (act ? Qt.alpha(ThemeBackend.mauve, 0.22) : (pMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : (act ? Qt.alpha(ThemeBackend.mauve, 0.5) : Qt.rgba(1, 1, 1, 0.06))

                        Row {
                            id: pInRow
                            anchors.centerIn: parent
                            spacing: root.s(4)
                            Text { text: modelData.icon; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? (act ? "#ffffff" : ThemeBackend.brutalPurple) : (act ? ThemeBackend.mauve : ThemeBackend.subtext0) }
                            Text { text: modelData.label; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: act || root.isBrutal; color: root.isBrutal ? (act ? "#ffffff" : ThemeBackend.brutalInk) : (act ? ThemeBackend.text : ThemeBackend.subtext1) }
                        }
                        MouseArea {
                            id: pMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setPersona(modelData.id)
                        }
                    }
                }

                // Quick @Clipboard insert chip
                Rectangle {
                    height: root.s(22)
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: clipChipRow.implicitWidth + root.s(12)
                    radius: root.s(6)
                    color: root.isBrutal
                        ? (clipChipMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                        : (clipChipMa.containsMouse ? Qt.alpha(ThemeBackend.teal, 0.22) : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                    border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(1, 1, 1, 0.06)

                    Row {
                        id: clipChipRow
                        anchors.centerIn: parent
                        spacing: root.s(4)
                        Text { text: "󰅇"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(10); color: root.isBrutal ? (clipChipMa.containsMouse ? ThemeBackend.brutalInk : ThemeBackend.brutalTeal) : ThemeBackend.teal }
                        Text { text: "@Clipboard"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9.5); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext1 }
                    }
                    MouseArea {
                        id: clipChipMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.insertClipboardContext()
                    }
                }
            }
        }

        // ── 6. Composer (Multi-line + Clear text + Model/Level pills + Send/Stop) ──
        Rectangle {
            Layout.fillWidth: true
            Layout.minimumHeight: root.s(102)
            implicitHeight: composerCol.implicitHeight + root.s(20)
            radius: root.isBrutal ? root.s(6) : root.s(14)
            color: root.isBrutal ? ThemeBackend.brutalCream : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.92)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal
                ? (root.editingIndex >= 0 ? ThemeBackend.brutalPurple : ThemeBackend.brutalInk)
                : (root.editingIndex >= 0
                    ? ThemeBackend.mauve
                    : (inputBox.activeFocus ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.6) : Qt.rgba(1, 1, 1, 0.1)))
            Behavior on border.color { ColorAnimation { duration: 120 } }
            layer.enabled: root.isBrutal && root.visible && visible
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                id: composerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(10)
                spacing: root.s(6)

                TextArea {
                    id: inputBox
                    Layout.fillWidth: true
                    Layout.minimumHeight: root.s(44)
                    Layout.maximumHeight: root.s(140)
                    wrapMode: TextArea.Wrap
                    selectByMouse: true
                    background: null
                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13.5)
                    placeholderText: root.editingIndex >= 0
                        ? "Edit your message… (Enter to resend, Esc to cancel)"
                        : "Ask anything… (Enter to send, Shift+Enter for new line)"
                    placeholderTextColor: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0

                    Keys.onEscapePressed: event => {
                        if (root.editingIndex >= 0) {
                            root.cancelEdit();
                            event.accepted = true;
                        }
                    }

                    Keys.onReturnPressed: event => {
                        if (event.modifiers & Qt.ShiftModifier) return;
                        event.accepted = true;
                        root.sendPrompt();
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)

                    // Attach file / image
                    Rectangle {
                        Layout.preferredWidth: root.s(28)
                        Layout.preferredHeight: root.s(28)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal
                            ? (attachMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                            : (attachMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.7))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text { anchors.centerIn: parent; text: "＋"; font.pixelSize: root.s(14); font.bold: root.isBrutal; color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.mauve }
                        MouseArea {
                            id: attachMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: aiImagePicker.openPicker()
                        }
                    }

                    // Model pill
                    Rectangle {
                        Layout.preferredHeight: root.s(28)
                        implicitWidth: modelPillTxt.implicitWidth + root.s(14)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal
                            ? (root.showModelPicker ? ThemeBackend.brutalYellow : "#ffffff")
                            : (root.showModelPicker
                                ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18)
                                : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.7))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text {
                            id: modelPillTxt
                            anchors.centerIn: parent
                            text: root.composerModelLabel + "  ▾"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            font.bold: root.isBrutal
                            color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showModelPicker = !root.showModelPicker
                        }
                    }


                    // OpenCode Level pill
                    Rectangle {
                        visible: root.provider === "opencode"
                        Layout.preferredHeight: root.s(28)
                        implicitWidth: levelPillTxt.implicitWidth + root.s(12)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal ? "#ffffff" : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.7)
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text {
                            id: levelPillTxt
                            anchors.centerIn: parent
                            text: (root.ocLevel === 1 ? "High" : "Normal") + "  ▾"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                            font.bold: root.isBrutal
                            color: root.isBrutal ? (root.ocLevel === 1 ? ThemeBackend.brutalPurple : ThemeBackend.brutalInk) : (root.ocLevel === 1 ? ThemeBackend.mauve : ThemeBackend.subtext0)
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setOcLevel(root.ocLevel === 1 ? 0 : 1)
                        }
                    }

                    // Clear input box button when typing
                    Rectangle {
                        visible: inputBox.text !== ""
                        Layout.preferredHeight: root.s(28)
                        implicitWidth: clrInTxt.implicitWidth + root.s(10)
                        radius: root.isBrutal ? root.s(6) : root.s(8)
                        color: root.isBrutal
                            ? (clrInMa.containsMouse ? ThemeBackend.brutalCoral : "#ffffff")
                            : (clrInMa.containsMouse ? Qt.alpha(ThemeBackend.red, 0.2) : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.7))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                        border.color: ThemeBackend.brutalInk
                        Text {
                            id: clrInTxt
                            anchors.centerIn: parent
                            text: "✕ Clear"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(9.5)
                            font.bold: root.isBrutal
                            color: root.isBrutal ? ThemeBackend.brutalInk : (clrInMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0)
                        }
                        MouseArea {
                            id: clrInMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.editingIndex >= 0) root.cancelEdit();
                                else inputBox.text = "";
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Send / Save Edit / Stop button
                    Rectangle {
                        Layout.preferredWidth: root.s(36)
                        Layout.preferredHeight: root.s(36)
                        radius: root.isBrutal ? root.s(6) : root.s(10)
                        color: root.isBrutal
                            ? (root.busy ? ThemeBackend.brutalCoral : (sendMa.containsMouse ? ThemeBackend.brutalYellow : ThemeBackend.brutalPurple))
                            : (root.busy
                                ? (sendMa.containsMouse ? Qt.rgba(0.95, 0.4, 0.4, 0.35) : Qt.rgba(0.95, 0.4, 0.4, 0.22))
                                : (sendMa.containsMouse ? Qt.lighter(ThemeBackend.mauve, 1.12) : ThemeBackend.mauve))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : (root.busy ? 1 : 0)
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(0.95, 0.4, 0.4, 0.5)
                        layer.enabled: root.isBrutal && root.visible && visible
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowColor: ThemeBackend.brutalInk
                            shadowOpacity: 1.0
                            shadowBlur: 0.0
                            shadowVerticalOffset: root.s(2)
                            shadowHorizontalOffset: root.s(2)
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.busy ? "■" : (root.editingIndex >= 0 ? "󰄬" : "󰒊")
                            font.family: root.busy ? ThemeBackend.fontFamily : ThemeBackend.iconFont
                            font.pixelSize: root.s(root.busy ? 14 : 16)
                            font.bold: root.busy || root.isBrutal
                            color: root.isBrutal
                                ? (root.busy || sendMa.containsMouse ? ThemeBackend.brutalInk : "#ffffff")
                                : (root.busy ? "#ff8a8a" : ThemeBackend.crust)
                        }
                        MouseArea {
                            id: sendMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.busy ? root.stopGeneration() : root.sendPrompt()
                        }
                    }
                }
            }
        }
    }

    // ── Message Context Menu (Edit / Retry / Copy / Fork / Undo / Delete) ──
    MouseArea {
        anchors.fill: parent
        visible: root.showMsgMenu
        z: 100
        onClicked: root.showMsgMenu = false
    }

    Rectangle {
        visible: root.showMsgMenu
        x: root.msgMenuX
        y: root.msgMenuY
        width: root.s(178)
        implicitHeight: menuCol.implicitHeight + root.s(8)
        radius: root.isBrutal ? root.s(6) : root.s(10)
        color: root.isBrutal ? ThemeBackend.brutalCream : ThemeBackend.surface1
        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(1, 1, 1, 0.14)
        layer.enabled: root.isBrutal && root.visible && visible
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: root.s(3)
            shadowHorizontalOffset: root.s(3)
        }
        z: 101

        ColumnLayout {
            id: menuCol
            anchors.fill: parent
            anchors.margins: root.s(4)
            spacing: 1

            Repeater {
                model: [
                    { id: "edit",   icon: "󰏫", label: "Edit & Resend",     userOnly: true,  danger: false },
                    { id: "retry",  icon: "󰑐", label: "Retry / Regenerate", userOnly: false, danger: false },
                    { id: "copy",   icon: "󰆏", label: "Copy Message",       userOnly: false, danger: false },
                    { id: "fork",   icon: "󰘬", label: "Fork into New Tab",  userOnly: false, danger: false },
                    { id: "undo",   icon: "󰕌", label: "Undo from Here",     userOnly: false, danger: false },
                    { id: "delete", icon: "󰆴", label: "Delete Message",     userOnly: false, danger: true  }
                ]
                delegate: Rectangle {
                    required property var modelData
                    visible: !modelData.userOnly || root.msgMenuRole === "user"
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(28)
                    radius: root.isBrutal ? root.s(5) : root.s(7)
                    color: root.isBrutal
                        ? (miMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                        : (miMa.containsMouse ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18) : "transparent")

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.s(8)
                        anchors.rightMargin: root.s(8)
                        spacing: root.s(7)
                        Text {
                            text: modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(12)
                            color: root.isBrutal
                                ? (modelData.danger ? ThemeBackend.brutalCoral : ThemeBackend.brutalPurple)
                                : (modelData.danger ? "#ff8a8a" : ThemeBackend.mauve)
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10.5)
                            font.bold: root.isBrutal
                            color: root.isBrutal
                                ? (modelData.danger ? ThemeBackend.brutalCoral : ThemeBackend.brutalInk)
                                : (modelData.danger ? "#ff8a8a" : ThemeBackend.text)
                        }
                    }

                    MouseArea {
                        id: miMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.id === "edit") root.startEditMessage(root.msgMenuIndex);
                            else if (modelData.id === "retry") root.retryFromMessage(root.msgMenuIndex);
                            else if (modelData.id === "copy") root.copyMsg();
                            else if (modelData.id === "fork") root.forkFrom(root.msgMenuIndex);
                            else if (modelData.id === "undo") root.undoFrom(root.msgMenuIndex);
                            else if (modelData.id === "delete") root.deleteSingleMessage(root.msgMenuIndex);
                        }
                    }
                }
            }
        }
    }
}
