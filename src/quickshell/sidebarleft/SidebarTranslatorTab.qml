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
    // Which chip's popup is open: "src", "dst", or "".
    property string pickerTarget: ""
    property string detectedLang: ""

    function langName(code) {
        for (let i = 0; i < langs.length; i++)
            if (langs[i].code === code) return langs[i].name;
        return code ? String(code).toUpperCase() : "Auto";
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
            if (idx === root.dstIdx) root.dstIdx = idx === 1 ? 2 : 1;
        } else {
            root.dstIdx = idx;
            root.persistTarget(idx);
            if (idx === root.srcIdx) root.srcIdx = idx === 1 ? 2 : 1;
        }
        root.pickerTarget = "";
        root.doTranslate();
    }

    function doTranslate() {
        let q = srcArea.text.trim();
        if (q === "") { translatedText = ""; return; }
        loading = true;
        // Google's public endpoint now returns a "Sorry..." block page, so use
        // MyMemory, which needs no API key and also reports auto-detected language.
        let sl = srcIdx === 0 ? "autodetect" : langs[srcIdx].code;
        let tl = langs[dstIdx].code;
        let url = "https://api.mymemory.translated.net/get?q=" + encodeURIComponent(q)
            + "&langpair=" + encodeURIComponent(sl + "|" + tl);
        trProc.command = ["curl", "-sS", "--max-time", "12", url];
        trProc.running = true;
    }

    function clearAll() {
        debounceTimer.stop();
        srcArea.text = "";
        root.translatedText = "";
        root.loading = false;
    }

    // Paste button: read the Wayland clipboard into the source field.
    Process {
        id: pasteProc
        command: ["wl-paste"]
        stdout: StdioCollector {
            onStreamFinished: {
                let t = text || "";
                if (t !== "") {
                    srcArea.text = t.slice(0, 5000);
                    srcArea.focus = true;
                }
            }
        }
    }

    Process {
        id: trProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                let raw = text.trim();
                if (raw === "") {
                    root.translatedText = "Translation unavailable — check your connection.";
                    return;
                }
                try {
                    let obj = JSON.parse(raw);
                    let d = obj.responseData;
                    let out = d && typeof d.translatedText === "string" ? d.translatedText.trim() : "";
                    if (obj.responseStatus === 200 && out !== "" && !/MYMEMORY WARNING|QUERY LENGTH|INVALID/i.test(out)) {
                        root.translatedText = out;
                        if (root.srcIdx === 0 && d.detectedLanguage) root.detectedLang = d.detectedLanguage;
                        return;
                    }
                    if (obj.responseDetails) {
                        root.translatedText = "Error: " + obj.responseDetails;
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

    ColumnLayout {
        anchors.fill: parent
        spacing: root.s(12)

        // ── Header ──
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: root.s(54)
            radius: root.s(12)
            color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.surface0, 0.28) : ThemeBackend.surface0
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, ThemeBackend.liquidGlass ? 0.14 : 0.06)

            RowLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(10)

                Rectangle {
                    Layout.preferredWidth: root.s(34)
                    Layout.preferredHeight: root.s(34)
                    radius: root.s(9)
                    color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18)
                    Text {
                        anchors.centerIn: parent
                        text: "󰗊"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(17)
                        color: ThemeBackend.mauve
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.s(1)
                    Text {
                        Layout.fillWidth: true
                        text: "Translator"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(13)
                        font.bold: true
                        color: ThemeBackend.text
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "Auto-detect · translates as you type"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(9)
                        color: ThemeBackend.subtext0
                        elide: Text.ElideRight
                    }
                }

                // Live indicator pill
                Rectangle {
                    Layout.preferredWidth: liveTxt.implicitWidth + root.s(16)
                    Layout.preferredHeight: root.s(22)
                    radius: root.s(11)
                    color: Qt.rgba(ThemeBackend.green.r, ThemeBackend.green.g, ThemeBackend.green.b, 0.18)
                    border.width: 1
                    border.color: Qt.rgba(ThemeBackend.green.r, ThemeBackend.green.g, ThemeBackend.green.b, 0.30)
                    Text {
                        id: liveTxt
                        anchors.centerIn: parent
                        text: "LIVE"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(8)
                        font.bold: true
                        color: ThemeBackend.green
                    }
                }
            }
        }

        // ── Language row: FROM ⇄ TO ──
        RowLayout {
            id: langRow
            Layout.fillWidth: true
            spacing: root.s(8)

            Rectangle {
                id: srcChip
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(42)
                radius: root.s(11)
                color: ThemeBackend.liquidGlass ? Qt.alpha(srcMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0, srcMa.containsMouse ? 0.42 : 0.28) : (srcMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0)
                border.width: 1
                border.color: root.pickerTarget === "src" ? ThemeBackend.blue : Qt.rgba(1, 1, 1, ThemeBackend.liquidGlass ? 0.14 : 0.07)
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.s(9)
                    spacing: root.s(8)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(1)
                        Text {
                            text: "FROM"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(9)
                            font.bold: true
                            color: ThemeBackend.subtext1
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.langs[root.srcIdx].name
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(13)
                            font.bold: true
                            color: ThemeBackend.text
                            elide: Text.ElideRight
                        }
                    }
                    Rectangle {
                        radius: root.s(5)
                        implicitWidth: srcCode.implicitWidth + root.s(10)
                        implicitHeight: root.s(16)
                        color: Qt.rgba(ThemeBackend.blue.r, ThemeBackend.blue.g, ThemeBackend.blue.b, 0.18)
                        Text {
                            id: srcCode
                            anchors.centerIn: parent
                            text: (root.srcIdx === 0 && root.detectedLang !== "")
                                ? root.detectedLang.toUpperCase()
                                : root.langs[root.srcIdx].code.toUpperCase()
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(8)
                            font.bold: true
                            color: ThemeBackend.blue
                        }
                    }
                    Text {
                        text: "󰆏"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(11)
                        color: ThemeBackend.subtext0
                    }
                }

                MouseArea {
                    id: srcMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pickerTarget = root.pickerTarget === "src" ? "" : "src"
                }
            }

            Rectangle {
                id: swapBtn
                Layout.preferredWidth: root.s(40)
                Layout.preferredHeight: root.s(40)
                radius: root.s(12)
                color: swapMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                border.width: 1
                border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)
                Text {
                    anchors.centerIn: parent
                    text: "󰓡"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: root.s(17)
                    color: ThemeBackend.mauve
                }
                MouseArea {
                    id: swapMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        let a = root.srcIdx;
                        let b = root.dstIdx;
                        if (a === 0) {
                            root.srcIdx = b;
                            root.dstIdx = b === 1 ? 2 : 1;
                            root.persistTarget(root.dstIdx);
                        } else {
                            root.srcIdx = b;
                            root.dstIdx = a;
                            root.persistTarget(a);
                        }
                        root.pickerTarget = "";
                        if (root.translatedText !== "") srcArea.text = root.translatedText;
                        root.doTranslate();
                    }
                }
            }

            Rectangle {
                id: dstChip
                Layout.fillWidth: true
                Layout.preferredHeight: root.s(42)
                radius: root.s(11)
                color: dstMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0
                border.width: 1
                border.color: root.pickerTarget === "dst" ? ThemeBackend.mauve : Qt.rgba(1, 1, 1, 0.07)
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: root.s(9)
                    spacing: root.s(8)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.s(1)
                        Text {
                            text: "TO"
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(9)
                            font.bold: true
                            color: ThemeBackend.subtext1
                        }
                        Text {
                            Layout.fillWidth: true
                            text: root.langs[root.dstIdx].name
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(13)
                            font.bold: true
                            color: ThemeBackend.mauve
                            elide: Text.ElideRight
                        }
                    }
                    Rectangle {
                        radius: root.s(5)
                        implicitWidth: dstCode.implicitWidth + root.s(10)
                        implicitHeight: root.s(16)
                        color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18)
                        Text {
                            id: dstCode
                            anchors.centerIn: parent
                            text: root.langs[root.dstIdx].code.toUpperCase()
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(8)
                            font.bold: true
                            color: ThemeBackend.mauve
                        }
                    }
                    Text {
                        text: "󰆏"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(11)
                        color: ThemeBackend.subtext0
                    }
                }

                MouseArea {
                    id: dstMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.pickerTarget = root.pickerTarget === "dst" ? "" : "dst"
                }
            }
        }

        // ── Source label ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            Text {
                text: "󰏫"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(11)
                color: ThemeBackend.blue
            }
            Text {
                text: "SOURCE"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9)
                font.bold: true
                color: ThemeBackend.subtext0
                font.letterSpacing: 1
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                implicitWidth: pasteTxt.implicitWidth + root.s(18)
                implicitHeight: root.s(28)
                radius: root.s(9)
                color: pasteMa.containsMouse ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 1) : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
                Text {
                    id: pasteTxt
                    anchors.centerIn: parent
                    text: "󰐊  Paste"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: pasteMa.containsMouse ? ThemeBackend.blue : ThemeBackend.subtext1
                }
                MouseArea {
                    id: pasteMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { pasteProc.running = false; pasteProc.running = true; }
                }
            }
            Rectangle {
                implicitWidth: clearTxt.implicitWidth + root.s(18)
                implicitHeight: root.s(28)
                radius: root.s(9)
                color: clearHdrMa.containsMouse ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.20) : Qt.rgba(1, 1, 1, 0.06)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
                Text {
                    id: clearTxt
                    anchors.centerIn: parent
                    text: "󰆴  Clear"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: clearHdrMa.containsMouse ? ThemeBackend.red : ThemeBackend.subtext1
                }
                MouseArea {
                    id: clearHdrMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.clearAll()
                }
            }
        }

        // ── Source input ──
        Rectangle {
            Layout.fillWidth: true
            // Keep the input compact so the result gets the remaining space.
            Layout.fillHeight: false
            Layout.preferredHeight: root.s(120)
            Layout.minimumHeight: root.s(100)
            Layout.maximumHeight: root.s(160)
            radius: root.s(12)
            color: srcArea.activeFocus ? ThemeBackend.surface1 : ThemeBackend.surface0
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)

            ScrollView {
                anchors.fill: parent
                anchors.margins: root.s(14)
                anchors.topMargin: root.s(14)
                anchors.rightMargin: root.s(14)
                anchors.bottomMargin: root.s(38)
                TextArea {
                    id: srcArea
                    placeholderText: "Type or paste text here…"
                    placeholderTextColor: ThemeBackend.subtext1
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(14)
                    selectionColor: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.4)
                    selectedTextColor: ThemeBackend.text
                    wrapMode: TextArea.Wrap
                    selectByMouse: true
                    background: null
                    onTextChanged: {
                        // TextArea in Qt 6 has no maximumLength property.
                        if (text.length > 5000) text = text.slice(0, 5000);
                        debounceTimer.restart();
                    }
                }
            }

            // Bottom bar: detected source language + character counter.
            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: root.s(12)
                spacing: root.s(8)

                Text {
                    text: "មកពី " + (root.srcIdx === 0
                        ? (root.detectedLang !== "" ? root.langName(root.detectedLang) : "Auto")
                        : root.langs[root.srcIdx].name)
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: ThemeBackend.yellow
                    elide: Text.ElideRight
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: srcArea.text.length + " / 5000"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    color: ThemeBackend.subtext1
                }
            }
        }

        // ── Output label ──
        RowLayout {
            Layout.fillWidth: true
            spacing: root.s(6)
            Text {
                text: "󰗊"
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(11)
                color: ThemeBackend.mauve
            }
            Text {
                text: "TRANSLATION • " + root.langs[root.dstIdx].code.toUpperCase()
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(9)
                font.bold: true
                color: ThemeBackend.subtext0
                font.letterSpacing: 1
            }
            Item { Layout.fillWidth: true }
            Rectangle {
                visible: root.loading
                radius: root.s(6)
                implicitHeight: root.s(18)
                implicitWidth: busyTxt.implicitWidth + root.s(12)
                color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.18)
                Text {
                    id: busyTxt
                    anchors.centerIn: parent
                    text: "Translating…"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(8)
                    font.bold: true
                    color: ThemeBackend.mauve
                }
            }
            Rectangle {
                implicitWidth: cpTxt.implicitWidth + root.s(20)
                implicitHeight: root.s(28)
                radius: root.s(9)
                visible: root.translatedText !== "" && !root.loading
                color: copyMa.containsMouse ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.32) : Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.95)
                border.width: 1
                border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.40)
                Behavior on color { ColorAnimation { duration: 120 } }
                Text {
                    id: cpTxt
                    anchors.centerIn: parent
                    text: "󰆏  Copy"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    font.bold: true
                    color: copyMa.containsMouse ? ThemeBackend.mauve : ThemeBackend.text
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                MouseArea {
                    id: copyMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.execDetached(["wl-copy", root.translatedText]);
                        cpTxt.text = "✓  Copied!";
                        copiedTimer.restart();
                    }
                }
                Timer {
                    id: copiedTimer
                    interval: 1500
                    onTriggered: cpTxt.text = "󰆏  Copy"
                }
            }
        }

        // ── Output ──
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: root.s(200)
            radius: root.s(12)
            clip: true
            color: ThemeBackend.surface1
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.06)

            ScrollView {
                anchors.fill: parent
                anchors.margins: root.s(14)
                anchors.rightMargin: root.s(14)
                anchors.bottomMargin: root.s(10)
                TextArea {
                    id: outArea
                    readOnly: true
                    text: root.translatedText
                    placeholderText: "Your translation will appear here…"
                    placeholderTextColor: ThemeBackend.subtext1
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(14)
                    wrapMode: TextArea.Wrap
                    selectByMouse: true
                    background: null
                }
            }

        }
    }

    // ── Outside-click catcher ──
    MouseArea {
        anchors.fill: parent
        z: 90
        visible: root.pickerTarget !== ""
        onClicked: root.pickerTarget = ""
    }

    // ── Floating language popup ──
    Rectangle {
        id: langPopup
        z: 100
        visible: root.pickerTarget !== ""
        x: 0
        y: (root.pickerTarget === "src" ? srcChip.mapToItem(root, 0, 0).y : dstChip.mapToItem(root, 0, 0).y)
           + root.s(48) + root.s(6)
        width: root.width
        implicitHeight: popupCol.implicitHeight + root.s(16)
        radius: root.s(12)
        color: ThemeBackend.mantle
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.10)

        ColumnLayout {
            id: popupCol
            anchors.fill: parent
            anchors.margins: root.s(8)
            spacing: root.s(8)

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: root.pickerTarget === "src" ? "Translate from" : "Translate to"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(10)
                    font.bold: true
                    color: ThemeBackend.text
                }
                Rectangle {
                    Layout.preferredWidth: root.s(22)
                    Layout.preferredHeight: root.s(22)
                    radius: root.s(7)
                    color: Qt.rgba(1, 1, 1, 0.06)
                    Text {
                        anchors.centerIn: parent
                        text: "󰆴"
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: root.s(10)
                        color: ThemeBackend.subtext0
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.pickerTarget = ""
                    }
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
                        Layout.fillWidth: true
                        implicitHeight: root.s(38)
                        radius: root.s(10)
                        property bool selected: root.pickerTarget === "src" ? root.srcIdx === index : root.dstIdx === index + 1
                        color: selected
                            ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.28)
                            : (langMa.containsMouse ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.95) : Qt.rgba(1, 1, 1, 0.05))
                        border.width: selected ? 1 : 0
                        border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.55)
                        Behavior on color { ColorAnimation { duration: 130 } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: root.s(7)
                            spacing: root.s(8)
                            Rectangle {
                                Layout.preferredWidth: root.s(24)
                                Layout.preferredHeight: root.s(24)
                                radius: root.s(7)
                                color: selected ? Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.45) : Qt.rgba(1, 1, 1, 0.07)
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.code.slice(0, 2).toUpperCase()
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8)
                                    font.bold: true
                                    color: selected ? ThemeBackend.text : ThemeBackend.subtext1
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(10)
                                    font.bold: true
                                    color: selected ? ThemeBackend.text : ThemeBackend.subtext1
                                    elide: Text.ElideRight
                                }
                                Text {
                                    text: modelData.code.toUpperCase()
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: root.s(8)
                                    color: selected ? ThemeBackend.mauve : ThemeBackend.overlay0
                                }
                            }
                            Text {
                                visible: selected
                                text: "✓"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(12)
                                font.bold: true
                                color: ThemeBackend.green
                            }
                        }

                        MouseArea {
                            id: langMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.chooseLang(root.pickerTarget, root.pickerTarget === "src" ? index : index + 1)
                        }
                    }
                }
            }
        }
    }
}
