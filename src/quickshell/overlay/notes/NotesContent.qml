pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../../"
import "../"

Item {
    id: root

    readonly property real d: OverlayLook.d
    readonly property string notesPath: Caching.getStateDir("") + "/overlay_notes.txt"
    readonly property string legacyNotesPath: (Quickshell.env("HOME") || "") + "/.local/state/quickshell/user/notes.txt"
    property string saveState: ""
    property bool storageReady: false
    property var copyLines: []
    property var _bullets: []
    property string _parsed: ""

    implicitWidth: Math.round(300 * root.d)
    implicitHeight: Math.round(220 * root.d)

    Component.onCompleted: ensureFile.running = true

    function parseBullets(): void {
        const text = editor.text;
        if (text === root._parsed) return;
        root._parsed = text;
        const found = [];
        const lineRegex = /(.*?)(\r?\n|$)/g;
        let match = null;
        while ((match = lineRegex.exec(text)) !== null) {
            const bullet = match[1].match(/^\s*-\s+(.*\S)\s*$/);
            if (bullet)
                found.push({ content: bullet[1].trim(), start: match.index, end: match.index + match[1].length });
            if (match[2] === "") break;
        }
        root._bullets = found;
    }

    function placeCopyButtons(): void {
        root.parseBullets();
        if (root._bullets.length === 0) {
            root.copyLines = [];
            return;
        }
        const a = editor.selectionStart === -1 ? editor.cursorPosition : editor.selectionStart;
        const b = editor.selectionEnd === -1 ? editor.cursorPosition : editor.selectionEnd;
        const from = Math.min(a, b);
        const to = Math.max(a, b);
        root.copyLines = root._bullets.map(line => {
            if (to > line.start && from <= line.end) return null;
            const r = editor.positionToRectangle(line.start);
            if (!isFinite(r.y)) return null;
            return { content: line.content, y: r.y + r.height / 2 };
        }).filter(line => line !== null);
    }

    ScrollView {
        id: scroller
        anchors.fill: parent
        clip: true
        ScrollBar.vertical.policy: ScrollBar.AsNeeded
        onWidthChanged: placeTimer.restart()

        TextArea {
            id: editor
            width: scroller.availableWidth
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            selectByMouse: true
            persistentSelection: true
            background: null
            padding: Math.round(10 * root.d)
            rightPadding: Math.round(36 * root.d)
            color: OverlayLook.colOnLayer1
            placeholderTextColor: OverlayLook.colFaint
            selectionColor: OverlayLook.colToggle
            selectedTextColor: OverlayLook.colOnToggle
            font.family: OverlayLook.fontMain
            font.pixelSize: OverlayLook.typeBody
            placeholderText: "Write something here...\nUse '-' to create copyable bullet points:\n\n- Item 1\n- Item 2"
            onTextChanged: {
                if (editor.activeFocus) {
                    root.saveState = "saving";
                    saveTimer.restart();
                }
                placeTimer.restart();
            }
            onContentHeightChanged: placeTimer.restart()
            onCursorPositionChanged: placeTimer.restart()
            onSelectionStartChanged: placeTimer.restart()
            onSelectionEndChanged: placeTimer.restart()
        }

        Item {
            id: copyLayer
            anchors.fill: parent
            visible: root.copyLines.length > 0
            Repeater {
                model: ScriptModel { values: root.copyLines }
                OverlayButton {
                    id: copyButton
                    required property var modelData
                    property bool copied: false
                    size: Math.round(24 * root.d)
                    glyphSize: Math.round(14 * root.d)
                    x: copyLayer.width - width - Math.round(6 * root.d)
                    y: copyButton.modelData.y - height / 2
                    glyph: copyButton.copied ? "check" : "content_copy"
                    tint: copyButton.copied ? OverlayLook.colSuccess : OverlayLook.colPrimary
                    toggled: copyButton.copied
                    tip: copyButton.copied ? "Copied" : "Copy"
                    onClicked: {
                        Quickshell.clipboardText = copyButton.modelData.content;
                        Quickshell.execDetached(["wl-copy", "--", copyButton.modelData.content]);
                        copyButton.copied = true;
                        copiedTimer.restart();
                    }
                    Timer {
                        id: copiedTimer
                        interval: 900
                        onTriggered: copyButton.copied = false
                    }
                }
            }
        }
    }

    Timer {
        id: saveTimer
        interval: 450
        onTriggered: {
            saveProc.command = [
                "bash", "-c",
                "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
                "_", root.notesPath, editor.text
            ];
            saveProc.running = true;
        }
    }

    Process {
        id: saveProc
        onExited: code => {
            root.saveState = code === 0 ? "saved" : "failed";
        }
    }

    Timer {
        id: placeTimer
        interval: 60
        onTriggered: root.placeCopyButtons()
    }

    Process {
        id: ensureFile
        command: [
            "bash", "-c",
            "mkdir -p \"$(dirname \"$1\")\"; if [ ! -e \"$1\" ]; then if [ -f \"$2\" ]; then cp \"$2\" \"$1\"; else : > \"$1\"; fi; fi",
            "_", root.notesPath, root.legacyNotesPath
        ]
        onExited: code => {
            if (code !== 0) {
                root.saveState = "failed";
                return;
            }
            root.storageReady = true;
            noteFile.reload();
        }
    }

    FileView {
        id: noteFile
        path: root.storageReady ? root.notesPath : ""
        printErrors: false
        onLoaded: {
            editor.text = (typeof text === "function" ? text() : text) || "";
            placeTimer.restart();
        }
    }
}
