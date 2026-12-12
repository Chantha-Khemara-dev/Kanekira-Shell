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

    readonly property var cfg: (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {}
    readonly property var langs: [
        { code: "auto",  name: "Auto",       tts: "en" },
        { code: "km",    name: "Khmer",      tts: "km" },
        { code: "en",    name: "English",    tts: "en" },
        { code: "ja",    name: "Japanese",   tts: "ja" },
        { code: "zh-CN", name: "Chinese",    tts: "zh-CN" },
        { code: "ko",    name: "Korean",     tts: "ko" },
        { code: "th",    name: "Thai",       tts: "th" },
        { code: "vi",    name: "Vietnamese", tts: "vi" },
        { code: "fr",    name: "French",     tts: "fr" }
    ]

    readonly property int maxChars: 500
    property int srcIdx: 0
    property int dstIdx: {
        let def = cfg.translatorTarget || "km";
        for (let i = 1; i < langs.length; i++) if (langs[i].code === def) return i;
        return 1;
    }

    property string translatedText: ""
    property bool loading: false
    property bool hasError: false
    property bool copied: false
    property string pickerTarget: ""   // "src" | "dst" | ""
    property string speakingTarget: "" // "src" | "dst" | ""
    property string detectedLang: ""
    property real swapAngle: 0

    // Right-click context menu state
    property string ctxTarget: ""      // "src" | "dst" | ""
    property real ctxX: 0
    property real ctxY: 0

    function cardBg(elevated, hovered) {
        if (root.isBrutal) return hovered ? ThemeBackend.brutalYellow : (elevated ? "#ffffff" : ThemeBackend.brutalCream);
        let c = elevated ? ThemeBackend.surface1 : ThemeBackend.surface0;
        if (ThemeBackend.liquidGlass) {
            let a = elevated ? (hovered ? 0.42 : 0.30) : (hovered ? 0.34 : 0.22);
            return Qt.alpha(c, a);
        }
        return hovered ? ThemeBackend.surface1 : c;
    }

    function cardBorder(active, accent) {
        if (root.isBrutal) return ThemeBackend.brutalInk;
        if (active) return Qt.alpha(accent || ThemeBackend.mauve, 0.65);
        return Qt.rgba(1, 1, 1, ThemeBackend.liquidGlass ? 0.12 : 0.07);
    }

    function openCtxMenu(target, item, mx, my) {
        let p = item.mapToItem(root, mx, my);
        root.ctxX = Math.max(root.s(6), Math.min(root.width - root.s(154), p.x));
        root.ctxY = Math.max(root.s(6), Math.min(root.height - root.s(136), p.y));
        root.pickerTarget = "";
        root.ctxTarget = target;
    }

    function langIndexByCode(code) {
        if (!code) return -1;
        let norm = String(code).toLowerCase();
        for (let i = 1; i < langs.length; i++) {
            let c = langs[i].code.toLowerCase();
            if (c === norm || c.split("-")[0] === norm.split("-")[0]) return i;
        }
        return -1;
    }

    function langName(code) {
        let idx = langIndexByCode(code);
        return idx >= 0 ? langs[idx].name : (code ? String(code).toUpperCase() : "Auto");
    }

    function resolveTtsLang(target) {
        if (target === "dst") return root.langs[root.dstIdx].tts;
        if (root.srcIdx > 0) return root.langs[root.srcIdx].tts;
        let detIdx = langIndexByCode(root.detectedLang);
        if (detIdx > 0) return root.langs[detIdx].tts;
        if (/[\u1780-\u17FF]/.test(srcArea.text)) return "km";
        return "en";
    }

    function speakText(target, content) {
        let txt = String(content || "").trim();
        if (txt === "") return;
        if (root.speakingTarget === target && ttsProc.running) {
            stopSpeaking();
            return;
        }
        if (ttsProc.running) ttsProc.running = false;
        let tl = resolveTtsLang(target);
        let chunk = txt.replace(/\s+/g, " ").slice(0, 200);
        let url = "https://translate.google.com/translate_tts?ie=UTF-8&client=tw-ob&tl="
            + encodeURIComponent(tl) + "&q=" + encodeURIComponent(chunk);

        root.speakingTarget = target;
        ttsProc.command = [
            "sh", "-c",
            "f=\"/tmp/serpantinum_tts.mp3\"; "
            + "curl -fsSL --max-time 10 -A \"Mozilla/5.0\" \"$1\" -o \"$f\" || exit 1; "
            + "if command -v mpv >/dev/null 2>&1; then exec mpv --no-video --really-quiet \"$f\"; "
            + "elif command -v ffplay >/dev/null 2>&1; then exec ffplay -nodisp -autoexit -loglevel quiet \"$f\"; "
            + "elif command -v mpg123 >/dev/null 2>&1; then exec mpg123 -q \"$f\"; "
            + "elif command -v espeak-ng >/dev/null 2>&1; then exec espeak-ng -v \"$2\" \"$3\"; fi",
            "sh", url, tl, chunk
        ];
        ttsProc.running = true;
    }

    function stopSpeaking() {
        if (ttsProc.running) ttsProc.running = false;
        root.speakingTarget = "";
    }

    function persistTarget(idx) {
        if (typeof Config === "undefined") return;
        let next = Object.assign({}, Config.getSetting("sidebar", {}));
        next.translatorTarget = root.langs[idx].code;
        Config.setSetting("sidebar", next);
    }

    function chooseLang(target, idx) {
        if (target === "src") {
            root.srcIdx = idx;
            root.detectedLang = "";
            if (idx === root.dstIdx) {
                root.dstIdx = idx === 1 ? 2 : 1;
                root.persistTarget(root.dstIdx);
            }
        } else {
            root.dstIdx = idx;
            root.persistTarget(idx);
            if (idx === root.srcIdx) root.srcIdx = idx === 1 ? 2 : 1;
        }
        root.pickerTarget = "";
        root.doTranslate();
    }

    function swapLanguages() {
        root.swapAngle += 180;
        root.stopSpeaking();
        let a = root.srcIdx, b = root.dstIdx;
        if (a === 0) {
            let detIdx = langIndexByCode(root.detectedLang);
            root.srcIdx = b;
            root.dstIdx = (detIdx > 0 && detIdx !== b) ? detIdx : (b === 1 ? 2 : 1);
            root.detectedLang = "";
            root.persistTarget(root.dstIdx);
        } else {
            root.srcIdx = b;
            root.dstIdx = a;
            root.persistTarget(a);
        }
        root.pickerTarget = "";
        if (root.translatedText !== "" && !root.hasError)
            srcArea.text = root.translatedText.slice(0, root.maxChars);
        root.doTranslate();
    }

    function doTranslate() {
        let q = srcArea.text.trim();
        if (q === "") {
            if (trProc.running) trProc.running = false;
            root.translatedText = "";
            root.detectedLang = "";
            root.hasError = false;
            root.loading = false;
            return;
        }
        if (trProc.running) trProc.running = false;
        root.loading = true;
        root.hasError = false;
        root.copied = false;

        let sl = root.srcIdx === 0 ? "autodetect" : root.langs[root.srcIdx].code;
        let tl = root.langs[root.dstIdx].code;
        let url = "https://api.mymemory.translated.net/get?q=" + encodeURIComponent(q)
            + "&langpair=" + encodeURIComponent(sl + "|" + tl);
        trProc.command = ["curl", "-fsS", "--max-time", "12", url];
        trProc.running = true;
    }

    function clearAll() {
        debounceTimer.stop();
        if (trProc.running) trProc.running = false;
        root.stopSpeaking();
        srcArea.text = "";
        root.translatedText = "";
        root.detectedLang = "";
        root.hasError = false;
        root.loading = false;
        root.copied = false;
    }

    function copyText(txt) {
        if (!txt) return;
        Quickshell.execDetached(["wl-copy", "--", txt]);
        root.copied = true;
        copiedTimer.restart();
    }

    Process {
        id: pasteProc
        command: ["wl-paste", "--no-newline"]
        stdout: StdioCollector {
            onStreamFinished: {
                let t = text || "";
                if (t !== "") {
                    srcArea.text = t.slice(0, root.maxChars);
                    srcArea.forceActiveFocus();
                }
            }
        }
    }

    Process {
        id: ttsProc
        onExited: root.speakingTarget = ""
    }

    Process {
        id: trProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                let raw = text.trim();
                if (raw === "") {
                    root.hasError = true;
                    root.translatedText = "Translation unavailable — check your connection.";
                    return;
                }
                try {
                    let obj = JSON.parse(raw);
                    let d = obj.responseData;
                    let out = d && typeof d.translatedText === "string" ? d.translatedText.trim() : "";
                    if (obj.responseStatus === 200 && out !== "" && !/MYMEMORY WARNING|QUERY LENGTH|INVALID|PLEASE SELECT TWO/i.test(out)) {
                        root.hasError = false;
                        root.translatedText = out;
                        if (root.srcIdx === 0 && d.detectedLanguage) root.detectedLang = d.detectedLanguage;
                        return;
                    }
                    let errMsg = obj.responseDetails || out || "";
                    if (/TWO DISTINCT LANGUAGES/i.test(errMsg)) {
                        root.hasError = true;
                        root.translatedText = "Source and target languages are the same. Pick a different target language.";
                        return;
                    }
                    if (errMsg !== "") {
                        root.hasError = true;
                        root.translatedText = errMsg;
                        return;
                    }
                } catch (e) {}
                root.hasError = true;
                root.translatedText = "Translation failed. Try again.";
            }
        }
    }

    Timer { id: debounceTimer; interval: 450; repeat: false; onTriggered: root.doTranslate() }
    Timer { id: copiedTimer; interval: 1500; onTriggered: root.copied = false }

    // Reusable compact icon+label pill button
    component PillBtn: Rectangle {
        id: btn
        property string icon: ""
        property string label: ""
        property color accent: ThemeBackend.subtext1
        property bool active: false
        signal clicked()

        readonly property bool isPurpleActive: Qt.colorEqual(btn.accent, ThemeBackend.mauve) || Qt.colorEqual(btn.accent, ThemeBackend.blue)

        implicitWidth: btnRow.implicitWidth + root.s(14)
        implicitHeight: root.s(24)
        radius: root.isBrutal ? root.s(6) : root.s(8)
        color: root.isBrutal
            ? (btn.active
                ? (btn.isPurpleActive ? ThemeBackend.brutalPurple : ThemeBackend.brutalYellow)
                : (btnMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
            : (btn.active
                ? Qt.alpha(btn.accent, 0.24)
                : (btnMa.containsMouse ? Qt.alpha(btn.accent, 0.18) : Qt.rgba(1, 1, 1, 0.05)))
        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
        border.color: root.isBrutal
            ? ThemeBackend.brutalInk
            : ((btn.active || btnMa.containsMouse) ? Qt.alpha(btn.accent, 0.5) : Qt.rgba(1, 1, 1, 0.08))
        Behavior on color { ColorAnimation { duration: 120 } }

        RowLayout {
            id: btnRow
            anchors.centerIn: parent
            spacing: root.s(5)
            Text {
                visible: btn.icon !== ""
                text: btn.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(11)
                color: root.isBrutal
                    ? (btn.active && btn.isPurpleActive ? "#ffffff" : ThemeBackend.brutalInk)
                    : ((btn.active || btnMa.containsMouse) ? btn.accent : ThemeBackend.subtext1)
            }
            Text {
                visible: btn.label !== ""
                text: btn.label
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(10)
                font.bold: root.isBrutal ? true : btn.active
                color: root.isBrutal
                    ? (btn.active && btn.isPurpleActive ? "#ffffff" : ThemeBackend.brutalInk)
                    : ((btn.active || btnMa.containsMouse) ? btn.accent : ThemeBackend.subtext1)
            }
        }

        MouseArea {
            id: btnMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(10)

        // ── 1. Header ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(8)

            Rectangle {
                Layout.preferredWidth: root.s(30)
                Layout.preferredHeight: root.s(30)
                radius: root.isBrutal ? root.s(6) : root.s(9)
                color: root.isBrutal ? ThemeBackend.brutalPurple : Qt.alpha(ThemeBackend.mauve, 0.18)
                border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.35)
                layer.enabled: root.isBrutal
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
                    text: "󰗊"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(15)
                    color: root.isBrutal ? "#ffffff" : ThemeBackend.mauve
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    text: "Translator"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(13)
                    font.weight: root.isBrutal ? Font.Black : Font.Bold
                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                }
                Text {
                    text: "Live translation · Right-click for menu"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    color: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                readonly property color stCol: root.isBrutal
                    ? (root.hasError ? ThemeBackend.brutalCoral : (root.loading ? ThemeBackend.brutalPurple : (root.speakingTarget !== "" ? ThemeBackend.brutalTeal : ThemeBackend.brutalInk)))
                    : (root.hasError ? ThemeBackend.red : (root.loading ? ThemeBackend.mauve : (root.speakingTarget !== "" ? ThemeBackend.blue : ThemeBackend.green)))
                implicitWidth: stRow.implicitWidth + root.s(14)
                implicitHeight: root.s(22)
                radius: root.isBrutal ? root.s(6) : root.s(11)
                color: root.isBrutal ? "#ffffff" : Qt.alpha(stCol, 0.16)
                border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(stCol, 0.35)
                RowLayout {
                    id: stRow
                    anchors.centerIn: parent
                    spacing: root.s(5)
                    Rectangle { width: root.s(6); height: root.s(6); radius: root.s(3); color: parent.parent.stCol }
                    Text {
                        text: root.hasError ? "ERROR" : (root.loading ? "SYNC" : (root.speakingTarget !== "" ? "VOICE" : "LIVE"))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8)
                        font.bold: true
                        color: parent.parent.stCol
                    }
                }
            }
        }

        // ── 2. Language Switcher Bar ──
        Rectangle {
            id: langBar
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(46)
            radius: root.isBrutal ? root.s(6) : root.s(12)
            color: root.cardBg(false, false)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? ThemeBackend.brutalInk : root.cardBorder(root.pickerTarget !== "", root.pickerTarget === "src" ? ThemeBackend.blue : ThemeBackend.mauve)
            Behavior on border.color { ColorAnimation { duration: 150 } }
            layer.enabled: root.isBrutal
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
                anchors.margins: root.s(4)
                spacing: root.s(4)

                // FROM
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.isBrutal ? root.s(6) : root.s(9)
                    color: root.isBrutal
                        ? (root.pickerTarget === "src" ? ThemeBackend.brutalTeal : (srcMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                        : (root.pickerTarget === "src" ? Qt.alpha(ThemeBackend.blue, 0.18) : (srcMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    Behavior on color { ColorAnimation { duration: 120 } }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.s(10)
                        anchors.rightMargin: root.s(8)
                        spacing: root.s(6)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: root.srcIdx === 0 && root.detectedLang !== "" ? ("AUTO · " + root.detectedLang.toUpperCase()) : "FROM"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(8)
                                font.bold: true
                                color: root.isBrutal ? (root.pickerTarget === "src" ? ThemeBackend.brutalInk : ThemeBackend.brutalTeal) : ThemeBackend.blue
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.langs[root.srcIdx].name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                                font.bold: true
                                color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                                elide: Text.ElideRight
                            }
                        }
                        Text {
                            text: "󰅀"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(12)
                            color: root.isBrutal ? ThemeBackend.brutalInk : (root.pickerTarget === "src" ? ThemeBackend.blue : ThemeBackend.subtext0)
                            rotation: root.pickerTarget === "src" ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }
                    }
                    MouseArea {
                        id: srcMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.ctxTarget = ""; root.pickerTarget = root.pickerTarget === "src" ? "" : "src"; }
                    }
                }

                // Swap
                Rectangle {
                    Layout.preferredWidth: root.s(34)
                    Layout.preferredHeight: root.s(34)
                    radius: root.isBrutal ? root.s(6) : root.s(10)
                    color: root.isBrutal
                        ? (swapMa.containsMouse ? ThemeBackend.brutalYellow : ThemeBackend.brutalPurple)
                        : (swapMa.containsMouse ? Qt.alpha(ThemeBackend.mauve, 0.24) : Qt.alpha(ThemeBackend.surface1, ThemeBackend.liquidGlass ? 0.45 : 0.9))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                    border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, swapMa.containsMouse ? 0.65 : 0.3)
                    Text {
                        anchors.centerIn: parent
                        text: "󰓡"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(15)
                        color: root.isBrutal ? (swapMa.containsMouse ? ThemeBackend.brutalInk : "#ffffff") : ThemeBackend.mauve
                        rotation: root.swapAngle
                        Behavior on rotation { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        id: swapMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.swapLanguages()
                    }
                }

                // TO
                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.isBrutal ? root.s(6) : root.s(9)
                    color: root.isBrutal
                        ? (root.pickerTarget === "dst" ? ThemeBackend.brutalPurple : (dstMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                        : (root.pickerTarget === "dst" ? Qt.alpha(ThemeBackend.mauve, 0.18) : (dstMa.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    Behavior on color { ColorAnimation { duration: 120 } }
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: root.s(10)
                        anchors.rightMargin: root.s(8)
                        spacing: root.s(6)
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Text {
                                text: "TO · " + root.langs[root.dstIdx].code.toUpperCase()
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(8)
                                font.bold: true
                                color: root.isBrutal ? (root.pickerTarget === "dst" ? "#ffffff" : ThemeBackend.brutalPurple) : ThemeBackend.mauve
                            }
                            Text {
                                Layout.fillWidth: true
                                text: root.langs[root.dstIdx].name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                                font.bold: true
                                color: root.isBrutal ? (root.pickerTarget === "dst" ? "#ffffff" : ThemeBackend.brutalInk) : ThemeBackend.text
                                elide: Text.ElideRight
                            }
                        }
                        Text {
                            text: "󰅀"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(12)
                            color: root.isBrutal ? (root.pickerTarget === "dst" ? "#ffffff" : ThemeBackend.brutalInk) : (root.pickerTarget === "dst" ? ThemeBackend.mauve : ThemeBackend.subtext0)
                            rotation: root.pickerTarget === "dst" ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: 150 } }
                        }
                    }
                    MouseArea {
                        id: dstMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { root.ctxTarget = ""; root.pickerTarget = root.pickerTarget === "dst" ? "" : "dst"; }
                    }
                }
            }
        }

        // ── 3. Source Card ──
        Rectangle {
            id: srcCard
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(160)
            Layout.minimumHeight: root.s(130)
            radius: root.isBrutal ? root.s(6) : root.s(12)
            color: root.isBrutal ? "#ffffff" : root.cardBg(srcArea.activeFocus, false)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal ? (srcArea.activeFocus ? ThemeBackend.brutalTeal : ThemeBackend.brutalInk) : root.cardBorder(srcArea.activeFocus, ThemeBackend.blue)
            Behavior on color { ColorAnimation { duration: 140 } }
            Behavior on border.color { ColorAnimation { duration: 140 } }
            layer.enabled: root.isBrutal
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(6)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    Text { text: "󰏫"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: root.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue }
                    Text { text: "SOURCE"; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(9); font.bold: true; font.letterSpacing: 0.8; color: root.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue }
                    Item { Layout.fillWidth: true }
                    PillBtn {
                        icon: "󰅌"; label: "Paste"; accent: ThemeBackend.blue
                        onClicked: { pasteProc.running = false; pasteProc.running = true; }
                    }
                    PillBtn {
                        visible: srcArea.text.length > 0
                        icon: "󰅖"; label: "Clear"; accent: ThemeBackend.red
                        onClicked: root.clearAll()
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    TextArea {
                        id: srcArea
                        placeholderText: "Type or paste text to translate…"
                        placeholderTextColor: root.isBrutal ? ThemeBackend.brutalInkSub : ThemeBackend.overlay0
                        color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13.5)
                        selectionColor: root.isBrutal ? Qt.alpha(ThemeBackend.brutalTeal, 0.45) : Qt.alpha(ThemeBackend.blue, 0.35)
                        selectedTextColor: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        wrapMode: TextArea.Wrap
                        selectByMouse: true
                        padding: 0
                        background: null
                        onTextChanged: {
                            if (text.length > root.maxChars) text = text.slice(0, root.maxChars);
                            debounceTimer.restart();
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: mouse => root.openCtxMenu("src", srcArea, mouse.x, mouse.y)
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(1, 1, 1, 0.06) }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)

                    PillBtn {
                        visible: srcArea.text.trim() !== ""
                        icon: root.speakingTarget === "src" ? "󰓛" : "󰕾"
                        label: root.speakingTarget === "src" ? "Stop" : "Listen"
                        accent: ThemeBackend.blue
                        active: root.speakingTarget === "src"
                        onClicked: root.speakText("src", srcArea.text)
                    }

                    Text {
                        text: root.srcIdx === 0
                            ? (root.detectedLang !== "" ? ("Detected: " + root.langName(root.detectedLang)) : "Auto-detect")
                            : root.langs[root.srcIdx].name
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9.5)
                        color: root.isBrutal ? (root.detectedLang !== "" ? ThemeBackend.brutalTeal : ThemeBackend.brutalInkSub) : (root.detectedLang !== "" ? ThemeBackend.yellow : ThemeBackend.subtext0)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        text: srcArea.text.length + " / " + root.maxChars
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9.5)
                        color: root.isBrutal ? (srcArea.text.length >= root.maxChars ? ThemeBackend.brutalCoral : ThemeBackend.brutalInkSub) : (srcArea.text.length >= root.maxChars ? ThemeBackend.red : ThemeBackend.subtext0)
                    }
                }
            }
        }

        // ── 4. Translation Output Card ──
        Rectangle {
            id: dstCard
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: root.s(160)
            radius: root.isBrutal ? root.s(6) : root.s(12)
            color: root.isBrutal ? ThemeBackend.brutalCream : root.cardBg(true, false)
            border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
            border.color: root.isBrutal
                ? (root.hasError ? ThemeBackend.brutalCoral : (root.translatedText !== "" && !root.loading ? ThemeBackend.brutalPurple : ThemeBackend.brutalInk))
                : (root.hasError
                    ? Qt.alpha(ThemeBackend.red, 0.55)
                    : root.cardBorder(root.translatedText !== "" && !root.loading, ThemeBackend.mauve))
            Behavior on border.color { ColorAnimation { duration: 150 } }
            layer.enabled: root.isBrutal
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: ThemeBackend.brutalInk
                shadowOpacity: 1.0
                shadowBlur: 0.0
                shadowVerticalOffset: root.s(3)
                shadowHorizontalOffset: root.s(3)
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(6)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    Text { text: "󰗊"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: root.isBrutal ? (root.hasError ? ThemeBackend.brutalCoral : ThemeBackend.brutalPurple) : (root.hasError ? ThemeBackend.red : ThemeBackend.mauve) }
                    Text {
                        text: root.langs[root.dstIdx].name.toUpperCase()
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9)
                        font.bold: true
                        font.letterSpacing: 0.8
                        color: root.isBrutal ? (root.hasError ? ThemeBackend.brutalCoral : ThemeBackend.brutalPurple) : (root.hasError ? ThemeBackend.red : ThemeBackend.mauve)
                    }
                    Item { Layout.fillWidth: true }
                    PillBtn {
                        visible: root.hasError && !root.loading
                        icon: "󰑐"; label: "Retry"; accent: ThemeBackend.red
                        onClicked: root.doTranslate()
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    TextArea {
                        id: outArea
                        readOnly: true
                        text: root.loading ? "Translating…" : root.translatedText
                        placeholderText: "Translation will appear here…"
                        placeholderTextColor: root.isBrutal ? ThemeBackend.brutalOnCreamSub : ThemeBackend.overlay0
                        color: root.isBrutal
                            ? (root.hasError ? ThemeBackend.brutalCoral : (root.loading ? ThemeBackend.brutalOnCreamSub : ThemeBackend.brutalOnCream))
                            : (root.hasError ? ThemeBackend.red : (root.loading ? ThemeBackend.subtext0 : ThemeBackend.text))
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13.5)
                        selectionColor: root.isBrutal ? Qt.alpha(ThemeBackend.brutalPurple, 0.35) : Qt.alpha(ThemeBackend.mauve, 0.35)
                        selectedTextColor: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
                        wrapMode: TextArea.Wrap
                        selectByMouse: true
                        padding: 0
                        background: null

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: mouse => root.openCtxMenu("dst", outArea, mouse.x, mouse.y)
                        }
                    }
                }

                Rectangle {
                    visible: root.translatedText !== "" && !root.loading && !root.hasError
                    Layout.fillWidth: true; height: 1; color: root.isBrutal ? ThemeBackend.brutalInk : Qt.rgba(1, 1, 1, 0.06)
                }

                RowLayout {
                    visible: root.translatedText !== "" && !root.loading && !root.hasError
                    Layout.fillWidth: true
                    spacing: root.s(6)

                    PillBtn {
                        icon: root.speakingTarget === "dst" ? "󰓛" : "󰕾"
                        label: root.speakingTarget === "dst" ? "Stop" : "Listen"
                        accent: ThemeBackend.mauve
                        active: root.speakingTarget === "dst"
                        onClicked: root.speakText("dst", root.translatedText)
                    }

                    Item { Layout.fillWidth: true }

                    PillBtn {
                        icon: root.copied ? "󰄬" : "󰆏"
                        label: root.copied ? "Copied" : "Copy"
                        accent: root.copied ? ThemeBackend.green : ThemeBackend.mauve
                        active: root.copied
                        onClicked: root.copyText(root.translatedText)
                    }
                }
            }
        }
    }

    // ── Outside-click catcher (Language Picker & Right-Click Menu) ──
    MouseArea {
        anchors.fill: parent
        z: 90
        visible: root.pickerTarget !== "" || root.ctxTarget !== ""
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: {
            root.pickerTarget = "";
            root.ctxTarget = "";
        }
    }

    // ── Right-Click Context Menu ──
    Rectangle {
        id: ctxMenu
        z: 110
        visible: opacity > 0.01
        opacity: root.ctxTarget !== "" ? 1.0 : 0.0
        scale: root.ctxTarget !== "" ? 1.0 : 0.94
        transformOrigin: Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: 110 } }
        Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

        x: root.ctxX
        y: root.ctxY
        width: root.s(148)
        implicitHeight: ctxCol.implicitHeight + root.s(10)
        radius: root.isBrutal ? root.s(6) : root.s(10)
        color: root.isBrutal ? ThemeBackend.brutalCream : (ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.mantle, 0.95) : ThemeBackend.mantle)
        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.mauve, 0.4)
        layer.enabled: root.isBrutal
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: root.s(3)
            shadowHorizontalOffset: root.s(3)
        }

        component CtxItem: Rectangle {
            id: ci
            property string icon: ""
            property string label: ""
            property color col: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.text
            signal triggered()

            Layout.fillWidth: true
            implicitHeight: root.s(28)
            radius: root.isBrutal ? root.s(5) : root.s(7)
            color: root.isBrutal
                ? (ciMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                : (ciMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.85) : "transparent")

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.s(8)
                anchors.rightMargin: root.s(8)
                spacing: root.s(8)
                Text { text: ci.icon; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(12); color: ci.col }
                Text { Layout.fillWidth: true; text: ci.label; font.family: ThemeBackend.fontFamily; font.pixelSize: root.s(10.5); font.bold: root.isBrutal; color: ci.col }
            }
            MouseArea {
                id: ciMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { root.ctxTarget = ""; ci.triggered(); }
            }
        }

        ColumnLayout {
            id: ctxCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.s(5)
            spacing: root.s(2)

            CtxItem {
                readonly property string txt: root.ctxTarget === "src" ? srcArea.text : root.translatedText
                visible: txt.trim() !== ""
                icon: root.speakingTarget === root.ctxTarget ? "󰓛" : "󰕾"
                label: root.speakingTarget === root.ctxTarget ? "Stop Voice" : "Listen Voice"
                col: root.isBrutal ? ThemeBackend.brutalPurple : ThemeBackend.mauve
                onTriggered: root.speakText(root.ctxTarget, txt)
            }
            CtxItem {
                readonly property string txt: root.ctxTarget === "src" ? srcArea.text : root.translatedText
                visible: txt.trim() !== ""
                icon: "󰆏"
                label: "Copy"
                onTriggered: root.copyText(txt)
            }
            CtxItem {
                visible: root.ctxTarget === "src"
                icon: "󰅌"
                label: "Paste"
                col: root.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
                onTriggered: { pasteProc.running = false; pasteProc.running = true; }
            }
            CtxItem {
                visible: root.ctxTarget === "src" && srcArea.text.length > 0
                icon: "󰅖"
                label: "Clear All"
                col: root.isBrutal ? ThemeBackend.brutalCoral : ThemeBackend.red
                onTriggered: root.clearAll()
            }
        }
    }

    // ── Floating Language Picker Popup ──
    Rectangle {
        id: langPopup
        z: 100
        visible: opacity > 0.01
        opacity: root.pickerTarget !== "" ? 1.0 : 0.0
        scale: root.pickerTarget !== "" ? 1.0 : 0.96
        transformOrigin: Item.Top
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        x: 0
        y: langBar.y + langBar.height + root.s(6)
        width: root.width
        implicitHeight: popupCol.implicitHeight + root.s(16)
        radius: root.isBrutal ? root.s(6) : root.s(12)
        color: root.isBrutal ? ThemeBackend.brutalCream : (ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.mantle, 0.94) : ThemeBackend.mantle)
        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 1
        border.color: root.isBrutal ? ThemeBackend.brutalInk : Qt.alpha(root.pickerTarget === "src" ? ThemeBackend.blue : ThemeBackend.mauve, 0.45)
        layer.enabled: root.isBrutal
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: root.s(3)
            shadowHorizontalOffset: root.s(3)
        }

        ColumnLayout {
            id: popupCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: root.s(8)
            spacing: root.s(8)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: root.pickerTarget === "src" ? "Select source language" : "Select target language"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10.5)
                    font.bold: true
                    color: root.isBrutal ? ThemeBackend.brutalOnCream : ThemeBackend.text
                }
                Rectangle {
                    Layout.preferredWidth: root.s(22)
                    Layout.preferredHeight: root.s(22)
                    radius: root.isBrutal ? root.s(6) : root.s(7)
                    color: root.isBrutal
                        ? (closePopMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff")
                        : (closePopMa.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06))
                    border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 0
                    border.color: ThemeBackend.brutalInk
                    Text { anchors.centerIn: parent; text: "󰅖"; font.family: ThemeBackend.iconFont; font.pixelSize: root.s(11); color: root.isBrutal ? ThemeBackend.brutalInk : ThemeBackend.subtext0 }
                    MouseArea { id: closePopMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.pickerTarget = "" }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: root.s(6)
                rowSpacing: root.s(6)

                Repeater {
                    model: root.pickerTarget === "src" ? root.langs : root.langs.slice(1)
                    delegate: Rectangle {
                        required property var modelData
                        required property int index
                        readonly property int realIdx: root.pickerTarget === "src" ? index : index + 1
                        readonly property bool selected: root.pickerTarget === "src" ? (root.srcIdx === realIdx) : (root.dstIdx === realIdx)
                        readonly property color accentCol: root.pickerTarget === "src" ? ThemeBackend.blue : ThemeBackend.mauve

                        Layout.fillWidth: true
                        implicitHeight: root.s(36)
                        radius: root.isBrutal ? root.s(6) : root.s(9)
                        color: root.isBrutal
                            ? (selected ? (root.pickerTarget === "src" ? ThemeBackend.brutalTeal : ThemeBackend.brutalPurple) : (langMa.containsMouse ? ThemeBackend.brutalYellow : "#ffffff"))
                            : (selected ? Qt.alpha(accentCol, 0.24) : (langMa.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)))
                        border.width: root.isBrutal ? Math.max(1.5, root.s(1.6)) : 1
                        border.color: root.isBrutal ? ThemeBackend.brutalInk : (selected ? Qt.alpha(accentCol, 0.6) : Qt.rgba(1, 1, 1, 0.06))
                        Behavior on color { ColorAnimation { duration: 120 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: root.s(8)
                            anchors.rightMargin: root.s(8)
                            spacing: root.s(7)

                            Rectangle {
                                Layout.preferredWidth: root.s(24)
                                Layout.preferredHeight: root.s(20)
                                radius: root.s(6)
                                color: root.isBrutal
                                    ? (selected ? "#ffffff" : ThemeBackend.brutalCream)
                                    : (selected ? Qt.alpha(accentCol, 0.35) : Qt.rgba(1, 1, 1, 0.07))
                                border.width: root.isBrutal ? 1 : 0
                                border.color: ThemeBackend.brutalInk
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.code.slice(0, 2).toUpperCase()
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8)
                                    font.bold: true
                                    color: root.isBrutal ? (selected ? ThemeBackend.brutalInk : ThemeBackend.brutalOnCream) : (selected ? ThemeBackend.text : ThemeBackend.subtext1)
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.name
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10.5)
                                font.bold: selected || root.isBrutal
                                color: root.isBrutal
                                    ? (selected && root.pickerTarget === "dst" ? "#ffffff" : ThemeBackend.brutalInk)
                                    : (selected ? ThemeBackend.text : ThemeBackend.subtext1)
                                elide: Text.ElideRight
                            }
                            Text {
                                visible: selected
                                text: "✓"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(11)
                                font.bold: true
                                color: root.isBrutal ? (root.pickerTarget === "dst" ? "#ffffff" : ThemeBackend.brutalInk) : ThemeBackend.green
                            }
                        }

                        MouseArea {
                            id: langMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.chooseLang(root.pickerTarget, realIdx)
                        }
                    }
                }
            }
        }
    }
}