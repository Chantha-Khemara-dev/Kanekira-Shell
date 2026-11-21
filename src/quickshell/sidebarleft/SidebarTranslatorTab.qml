import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

ColumnLayout {
    id: root
    property var sidebarRoot: null
    function s(val) { return Scaler.s(val); }
    spacing: s(10)

    readonly property var cfg: (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {}
    readonly property var langs: [
        { code: "auto", name: "Auto" },
        { code: "km",   name: "Khmer" },
        { code: "en",   name: "English" },
        { code: "ja",   name: "Japanese" },
        { code: "zh-CN",name: "Chinese" },
        { code: "ko",   name: "Korean" },
        { code: "th",   name: "Thai" },
        { code: "vi",   name: "Vietnamese" },
        { code: "fr",   name: "French" }
    ]

    property int srcIdx: 0
    property int dstIdx: {
        let def = cfg.translatorTarget || "km";
        for (let i = 1; i < langs.length; i++) if (langs[i].code === def) return i;
        return 1;
    }
    property string translatedText: ""
    property bool loading: false

    function doTranslate() {
        let q = srcArea.text.trim();
        if (q === "") { translatedText = ""; return; }
        loading = true;
        let sl = langs[srcIdx].code;
        let tl = langs[dstIdx].code;
        let url = "https://translate.googleapis.com/translate_a/single?client=gtx&sl=" + sl + "&tl=" + tl + "&dt=t&q=" + encodeURIComponent(q);
        trProc.command = ["curl", "-fsSL", "--max-time", "10", url];
        trProc.running = true;
    }

    Process {
        id: trProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    let arr = JSON.parse(text);
                    if (Array.isArray(arr) && Array.isArray(arr[0])) {
                        root.translatedText = arr[0].map(seg => seg[0] || "").join("");
                        return;
                    }
                } catch (e) {}
                root.translatedText = "Translation failed.";
            }
        }
    }

    Timer {
        id: debounceTimer
        interval: 450
        repeat: false
        onTriggered: root.doTranslate()
    }

    // Language selector bar
    RowLayout {
        Layout.fillWidth: true
        spacing: root.s(6)

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(32)
            radius: root.s(8)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
            Text {
                anchors.centerIn: parent
                text: root.langs[root.srcIdx].name
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                color: ThemeBackend.text
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { root.srcIdx = (root.srcIdx + 1) % root.langs.length; root.doTranslate(); }
            }
        }

        Rectangle {
            width: root.s(32); height: root.s(32); radius: root.s(8)
            color: Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.8)
            Text { anchors.centerIn: parent; text: "󰓡"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(15); color: ThemeBackend.mauve }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.srcIdx === 0) return;
                    let tmp = root.srcIdx;
                    root.srcIdx = root.dstIdx;
                    root.dstIdx = tmp;
                    if (root.translatedText !== "") srcArea.text = root.translatedText;
                    root.doTranslate();
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(32)
            radius: root.s(8)
            color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.8)
            Text {
                anchors.centerIn: parent
                text: root.langs[root.dstIdx].name
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                color: ThemeBackend.mauve
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    let next = (root.dstIdx + 1) % root.langs.length;
                    if (next === 0) next = 1;
                    root.dstIdx = next;
                    root.doTranslate();
                }
            }
        }
    }

    // Source input
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: root.s(10)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.65)
        border.width: 1
        border.color: srcArea.activeFocus ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.08)

        ScrollView {
            anchors.fill: parent
            anchors.margins: root.s(10)
            TextArea {
                id: srcArea
                placeholderText: "Type text to translate..."
                placeholderTextColor: ThemeBackend.overlay0
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                wrapMode: TextArea.Wrap
                background: null
                onTextChanged: debounceTimer.restart()
            }
        }
    }

    // Output
    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: root.s(10)
        color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.45)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.08)

        ScrollView {
            anchors.fill: parent
            anchors.margins: root.s(10)
            TextArea {
                readOnly: true
                text: root.loading ? "Translating..." : root.translatedText
                placeholderText: "Translation appears here..."
                placeholderTextColor: ThemeBackend.overlay0
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(13)
                wrapMode: TextArea.Wrap
                background: null
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: root.s(8)
            visible: root.translatedText !== ""
            implicitWidth: cpTxt.implicitWidth + root.s(16)
            implicitHeight: root.s(26)
            radius: root.s(8)
            color: ThemeBackend.surface1
            Text { id: cpTxt; anchors.centerIn: parent; text: "󰆏 Copy"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(11); color: ThemeBackend.text }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["wl-copy", root.translatedText])
            }
        }
    }
}
