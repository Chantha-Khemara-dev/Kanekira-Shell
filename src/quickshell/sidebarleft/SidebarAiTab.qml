import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Item {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { root.cfgRev++; }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var cfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
    }

    readonly property var presetModels: [
        { id: "gemini-2.5-flash",         name: "Gemini 2.5 Flash",  provider: "gemini",  endpoint: "" },
        { id: "gemini-3-flash-preview",   name: "Gemini 3 Flash",    provider: "gemini",  endpoint: "" },
        { id: "mistral-medium-2505",      name: "Mistral Medium 3",  provider: "openai",  endpoint: "https://api.mistral.ai/v1/chat/completions" },
        { id: "gpt-4o-mini",              name: "GPT-4o Mini",       provider: "openai",  endpoint: "https://api.openai.com/v1/chat/completions" },
        { id: "gpt-4o",                   name: "GPT-4o",            provider: "openai",  endpoint: "https://api.openai.com/v1/chat/completions" },
        { id: "deepseek-chat",            name: "DeepSeek Chat",     provider: "openai",  endpoint: "https://api.deepseek.com/v1/chat/completions" },
        { id: "llama3.2",                 name: "Ollama · llama3.2", provider: "ollama",  endpoint: "http://localhost:11434/api/chat" }
    ]

    property var ollamaModels: []
    readonly property var allModels: presetModels.concat(ollamaModels)

    readonly property string provider: cfg.aiProvider || "gemini"
    readonly property string modelName: cfg.aiModel || (provider === "gemini" ? "gemini-2.5-flash" : (provider === "openai" ? "gpt-4o-mini" : "llama3.2"))
    readonly property string endpoint: cfg.aiEndpoint || (provider === "openai" ? "https://api.openai.com/v1/chat/completions" : "http://localhost:11434/api/chat")
    readonly property string apiKey: {
        let keys = cfg.aiKeys || {};
        return keys[provider] || cfg.aiApiKey || "";
    }

    property bool showModelPicker: false
    property bool busy: false
    ListModel { id: msgModel }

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

    Component.onCompleted: detectOllama()

    function sendPrompt() {
        let prompt = inputBox.text.trim();
        if (prompt === "" || busy) return;
        if (provider !== "ollama" && apiKey.trim() === "") {
            msgModel.append({ role: "assistant", content: "Missing API key for " + provider.toUpperCase() + ". Click the model button above to paste your API key." });
            showModelPicker = true;
            return;
        }
        inputBox.text = "";
        msgModel.append({ role: "user", content: prompt });
        busy = true;
        msgList.positionViewAtEnd();

        let history = [];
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
        } else {
            let body = JSON.stringify({ model: modelName, messages: history, stream: false });
            aiProc.command = ["curl", "-sS", "--max-time", "90", "-H", "Content-Type: application/json", "-d", body, endpoint];
        }
        aiProc.running = true;
    }

    Process {
        id: aiProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.busy = false;
                let reply = "";
                try {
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
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(8)

        // Header bar with clickable Model Selector
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(30)
                radius: root.s(9)
                color: modBtnMa.containsMouse || root.showModelPicker
                    ? ThemeBackend.surface1
                    : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.75)
                border.width: 1
                border.color: root.showModelPicker ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: root.s(10)
                    anchors.rightMargin: root.s(10)
                    spacing: root.s(6)

                    Text {
                        text: "󰧑"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(14)
                        color: ThemeBackend.mauve
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.provider.toUpperCase() + " · " + root.modelName
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(11)
                        font.weight: Font.DemiBold
                        color: ThemeBackend.text
                        elide: Text.ElideRight
                    }
                    Text {
                        text: root.showModelPicker ? "▴" : "▾"
                        font.pixelSize: root.s(11)
                        color: ThemeBackend.subtext0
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

            Rectangle {
                implicitWidth: clrTxt.implicitWidth + root.s(14)
                implicitHeight: root.s(30)
                radius: root.s(9)
                color: clrMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.7)
                Text { id: clrTxt; anchors.centerIn: parent; text: "Clear"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(11); color: ThemeBackend.subtext1 }
                MouseArea { id: clrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: msgModel.clear() }
            }
        }

        // Inline Model Picker + API Key Drawer
        Rectangle {
            visible: root.showModelPicker
            Layout.fillWidth: true
            Layout.preferredHeight: pickerCol.implicitHeight + root.s(18)
            radius: root.s(12)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.92)
            border.width: 1
            border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)

            ColumnLayout {
                id: pickerCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: root.s(9)
                spacing: root.s(6)

                Text {
                    text: "Choose AI Model"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    font.weight: Font.Bold
                    color: ThemeBackend.subtext1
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
                            radius: root.s(8)
                            color: sel ? ThemeBackend.mauve : (mMa.containsMouse ? ThemeBackend.surface1 : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.55))

                            Text {
                                id: mLbl
                                anchors.centerIn: parent
                                text: modelData.name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10)
                                font.weight: sel ? Font.Bold : Font.Normal
                                color: sel ? ThemeBackend.crust : ThemeBackend.text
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

                // Inline API key input for non-Ollama providers
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.provider !== "ollama"
                    spacing: root.s(6)

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: root.s(30)
                        radius: root.s(8)
                        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.75)
                        border.width: 1
                        border.color: keyIn.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.1)

                        TextInput {
                            id: keyIn
                            anchors.fill: parent
                            anchors.leftMargin: root.s(8)
                            anchors.rightMargin: root.s(8)
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            text: root.apiKey
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(11)
                            clip: true
                            onEditingFinished: root.saveApiKey(text)

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: parent.text === ""
                                text: "Paste " + root.provider.toUpperCase() + " API key..."
                                color: ThemeBackend.overlay0
                                font: parent.font
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: gkTxt.implicitWidth + root.s(12)
                        implicitHeight: root.s(30)
                        radius: root.s(8)
                        color: ThemeBackend.surface1
                        Text { id: gkTxt; anchors.centerIn: parent; text: "Get Key"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10); color: ThemeBackend.mauve }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Quickshell.execDetached(["xdg-open", root.provider === "gemini" ? "https://aistudio.google.com/app/apikey" : "https://platform.openai.com/api-keys"])
                        }
                    }
                }
            }
        }

        // Messages
        ListView {
            id: msgList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: root.s(8)
            model: msgModel

            Text {
                anchors.centerIn: parent
                visible: msgModel.count === 0
                text: "Click the model pill above to switch models\n(Gemini, Mistral, GPT-4o, DeepSeek, Ollama)"
                horizontalAlignment: Text.AlignHCenter
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                color: ThemeBackend.overlay1
            }

            delegate: Rectangle {
                required property string role
                required property string content
                width: msgList.width
                implicitHeight: msgText.implicitHeight + root.s(18)
                radius: root.s(10)
                color: role === "user"
                    ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.2)
                    : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
                border.width: 1
                border.color: role === "user" ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.35) : Qt.rgba(1, 1, 1, 0.06)

                TextEdit {
                    id: msgText
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: root.s(9)
                    text: content
                    readOnly: true
                    selectByMouse: true
                    wrapMode: TextEdit.Wrap
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                }
            }
        }

        Text {
            visible: root.busy
            text: "Thinking..."
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(11)
            color: ThemeBackend.mauve
        }

        // Input row
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(38)
                radius: root.s(10)
                color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.85)
                border.width: 1
                border.color: inputBox.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.1)

                TextInput {
                    id: inputBox
                    anchors.fill: parent
                    anchors.leftMargin: root.s(10)
                    anchors.rightMargin: root.s(10)
                    verticalAlignment: TextInput.AlignVCenter
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(12)
                    clip: true
                    onAccepted: root.sendPrompt()

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        visible: parent.text === ""
                        text: "Message AI..."
                        color: ThemeBackend.overlay0
                        font: parent.font
                    }
                }
            }

            Rectangle {
                width: root.s(38); height: root.s(38); radius: root.s(10)
                color: root.busy ? ThemeBackend.surface1 : ThemeBackend.mauve
                Text {
                    anchors.centerIn: parent
                    text: "󰒊"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(16)
                    color: ThemeBackend.crust
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.sendPrompt()
                }
            }
        }
    }
}
