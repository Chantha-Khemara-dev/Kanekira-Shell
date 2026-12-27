import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../../reusables/inputs"
import "../../wallpaper/glyphs/GlyphArt.js" as Glyphs

ColumnLayout {
    id: root

    required property var rootObj

    function s(val) {
        return (rootObj && typeof rootObj.s === "function") ? rootObj.s(val) : Scaler.s(val);
    }

    readonly property var held: Wallpaper.glyphSettings
    readonly property var values: Glyphs.settings(key => {
        const stored = held[key];
        if (stored !== undefined && stored !== null) return stored;
        if (key === "intro") return "type";
        if (key === "speed") return 50;
        if (key === "sway") return false;
        return undefined;
    })
    readonly property string sourceVal: String(held.source ?? "wallpaper")
    property bool adjusting: false

    readonly property var sourceEntries: {
        let arr = [{ value: "wallpaper", label: "Your wallpaper" }];
        let subs = Glyphs.subjects();
        for (let i = 0; i < subs.length; i++) arr.push(subs[i]);
        arr.push({ value: "word", label: "A word" });
        return arr;
    }

    readonly property url sampleUrl: {
        let paths = Wallpaper.screenWallpaperPaths || {};
        for (let k in paths) {
            let p = String(paths[k] || "");
            if (p === "") continue;
            if (/\.(mp4|webm|mkv|mov|avi)$/i.test(p)) {
                return "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper_" + k + ".png";
            }
            return p.startsWith("file://") || p.startsWith("qrc:") ? p : ("file://" + p);
        }
        return "";
    }

    readonly property var groupIcons: ({
        "Characters": "󰊄",
        "Colour": "󰏘",
        "Screen": "󰍹",
        "Subject": "󰆐",
        "Motion": "󰐊"
    })

    spacing: s(8)

    SettingsRow {
        rootObj: root.rootObj
        settingId: "wallpaper_glyphs_shows"
        icon: "󰋩"
        title: "Shows"
        description: "Choose whether to draw your wallpaper, a 3D form, or custom word"
        searchKeywords: "glyphs shows source wallpaper iris planet word"

        Dropdown {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: root.s(180)
            height: root.s(30)
            options: root.sourceEntries.map(e => e.label)
            currentIndex: {
                let idx = root.sourceEntries.findIndex(e => e.value === root.sourceVal);
                return idx >= 0 ? idx : 0;
            }
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: root.s(11)
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            borderColor: ThemeBackend.surface1
            textColor: ThemeBackend.text
            activeTextColor: ThemeBackend.crust
            onSelected: (index) => {
                if (index >= 0 && index < root.sourceEntries.length) {
                    Wallpaper.setGlyphOption("source", root.sourceEntries[index].value);
                }
            }
        }
    }

    SettingsRow {
        rootObj: root.rootObj
        visible: root.sourceVal === "word"
        settingId: "wallpaper_glyphs_word"
        icon: "󰊄"
        title: "Word"
        description: "Text to draw as glyphs (use | for a new line)"
        searchKeywords: "glyphs word text"

        Input {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: root.s(200)
            height: root.s(30)
            text: String(root.held.word ?? "")
            placeholderText: "A word, | for new line"
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: root.s(11)
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            borderColor: ThemeBackend.surface1
            textColor: ThemeBackend.text
            onAccepted: (finalText) => Wallpaper.setGlyphOption("word", finalText)
            onTextEdited: (newText) => Wallpaper.setGlyphOption("word", newText)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: (looksLoader.item ? looksLoader.item.implicitHeight : root.s(240)) + root.s(24)
        radius: ThemeBackend.brutalUi ? root.s(9) : ThemeBackend.clampedBorderRadius
        color: ThemeBackend.brutalUi ? ThemeBackend.brutalCreamAlt : ThemeBackend.faded(ThemeBackend.surface0)
        border.width: ThemeBackend.brutalUi ? 2 : 1
        border.color: ThemeBackend.brutalUi ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.text, 0.08)

        Loader {
            id: looksLoader
            anchors.fill: parent
            anchors.margins: root.s(12)
            source: Qt.resolvedUrl("../../wallpaper/glyphs/GlyphLookGrid.qml")
            onLoaded: {
                if (!item) return;
                item.current = Qt.binding(() => String(root.held.look ?? "signal"));
                item.sample = Qt.binding(() => root.sampleUrl);
                item.theme = Qt.binding(() => [
                    Qt.darker(ThemeBackend.mauve, 2.2),
                    ThemeBackend.mauve,
                    Qt.lighter(ThemeBackend.mauve, 1.7),
                    ThemeBackend.text
                ]);
                item.textColor = Qt.binding(() => ThemeBackend.text);
                item.ringColor = Qt.binding(() => ThemeBackend.mauve);
                item.chipRadius = Qt.binding(() => Math.max(4, Math.min(10, ThemeBackend.borderRadius)));
                item.chipWidth = Qt.binding(() => looksLoader.width > 0 ? Math.floor((looksLoader.width - 10 * 3) / 4) : root.s(130));
                item.fontFamily = Qt.binding(() => ThemeBackend.fontFamily);
                item.fontPixelSize = Qt.binding(() => root.s(11));
                item.picked.connect((look) => {
                    if (!Wallpaper.glyphsMode) Wallpaper.toggleGlyphsMode();
                    Wallpaper.setGlyphBulk(Glyphs.lookWrites("", look));
                });
            }
        }
    }

    SettingsRow {
        rootObj: root.rootObj
        visible: Glyphs.changed(key => root.held[key])
        settingId: "wallpaper_glyphs_restore"
        icon: "󰑐"
        title: "Restore defaults"
        description: "Reset all glyph art options back to Signal defaults"
        searchKeywords: "glyphs restore reset defaults"

        ClickButton {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            height: root.s(30)
            horizontalPadding: root.s(14)
            cornerRadius: ThemeBackend.borderRadius
            buttonText: "Restore"
            textFontSize: root.s(11)
            accentColor: ThemeBackend.surface1
            bgOpacity: ThemeBackend.elementOpacity
            textColor: ThemeBackend.text
            onClicked: Wallpaper.setGlyphBulk(Glyphs.defaults(""))
        }
    }

    SettingsRow {
        rootObj: root.rootObj
        settingId: "wallpaper_glyphs_adjust"
        icon: "󰒓"
        title: "Adjust this look"
        description: "Fine-tune character set, size, colours, CRT screen effects, and motion"
        searchKeywords: "glyphs adjust tune options custom"

        Switch {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            height: root.s(30)
            horizontalPadding: root.s(12)
            options: ["Off", "On"]
            currentIndex: root.adjusting ? 1 : 0
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: root.s(11)
            baseColor: ThemeBackend.surface0
            bgOpacity: ThemeBackend.elementOpacity
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.subtext0
            activeTextColor: ThemeBackend.crust
            onValueChanged: (index) => {
                root.adjusting = (index === 1);
            }
        }
    }

    Repeater {
        model: root.adjusting ? Glyphs.OPTIONS : []
        delegate: Loader {
            id: optLoader
            required property var modelData
            readonly property var spec: modelData
            readonly property var val: root.values[spec.key]
            Layout.fillWidth: true
            visible: Glyphs.shown(spec, key => root.values[key])
            active: visible
            sourceComponent: spec.kind === "switch" ? switchComp
                : spec.kind === "range" ? rangeComp
                : spec.kind === "choice" ? choiceComp
                : spec.kind === "colour" ? colourComp
                : textComp

            Component {
                id: switchComp
                SettingsRow {
                    rootObj: root.rootObj
                    searchable: false
                    icon: root.groupIcons[optLoader.spec.group] ?? "󰒓"
                    title: optLoader.spec.label
                    description: optLoader.spec.group

                    Switch {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        height: root.s(30)
                        horizontalPadding: root.s(12)
                        options: ["Off", "On"]
                        currentIndex: optLoader.val ? 1 : 0
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: root.s(11)
                        baseColor: ThemeBackend.surface0
                        bgOpacity: ThemeBackend.elementOpacity
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.subtext0
                        activeTextColor: ThemeBackend.crust
                        onValueChanged: (index) => Wallpaper.setGlyphOption(optLoader.spec.key, index === 1)
                    }
                }
            }

            Component {
                id: rangeComp
                SettingsRow {
                    rootObj: root.rootObj
                    searchable: false
                    icon: root.groupIcons[optLoader.spec.group] ?? "󰒓"
                    title: optLoader.spec.label
                    description: optLoader.spec.group

                    NumberSelector {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: root.s(150)
                        height: root.s(30)
                        from: optLoader.spec.min
                        to: optLoader.spec.max
                        stepSize: optLoader.spec.step
                        suffix: optLoader.spec.unit || ""
                        value: Number(optLoader.val)
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: root.s(11)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        borderColor: ThemeBackend.surface1
                        buttonColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        onValueChanged: {
                            if (Number(value) !== Number(optLoader.val)) {
                                Wallpaper.setGlyphOption(optLoader.spec.key, value);
                            }
                        }
                    }
                }
            }

            Component {
                id: choiceComp
                SettingsRow {
                    rootObj: root.rootObj
                    searchable: false
                    icon: root.groupIcons[optLoader.spec.group] ?? "󰒓"
                    title: optLoader.spec.label
                    description: optLoader.spec.group

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: root.s(180)
                        height: root.s(30)
                        options: optLoader.spec.choices.map(c => c[1])
                        currentIndex: {
                            let idx = optLoader.spec.choices.findIndex(c => c[0] === String(optLoader.val));
                            return idx >= 0 ? idx : 0;
                        }
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: root.s(11)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        borderColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        onSelected: (index) => {
                            if (index >= 0 && index < optLoader.spec.choices.length) {
                                Wallpaper.setGlyphOption(optLoader.spec.key, optLoader.spec.choices[index][0]);
                            }
                        }
                    }
                }
            }

            Component {
                id: colourComp
                SettingsRow {
                    rootObj: root.rootObj
                    searchable: false
                    icon: root.groupIcons[optLoader.spec.group] ?? "󰒓"
                    title: optLoader.spec.label
                    description: optLoader.spec.group

                    Dropdown {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: root.s(160)
                        height: root.s(30)
                        options: Glyphs.INKS.map(c => c[1])
                        currentIndex: {
                            let idx = Glyphs.INKS.findIndex(c => c[0].toLowerCase() === String(optLoader.val).toLowerCase());
                            return idx >= 0 ? idx : 0;
                        }
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: root.s(11)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        borderColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        onSelected: (index) => {
                            if (index >= 0 && index < Glyphs.INKS.length) {
                                Wallpaper.setGlyphOption(optLoader.spec.key, Glyphs.INKS[index][0]);
                            }
                        }
                    }
                }
            }

            Component {
                id: textComp
                SettingsRow {
                    rootObj: root.rootObj
                    searchable: false
                    icon: root.groupIcons[optLoader.spec.group] ?? "󰒓"
                    title: optLoader.spec.label
                    description: optLoader.spec.group

                    Input {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: root.s(180)
                        height: root.s(30)
                        text: String(optLoader.val ?? "")
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: root.s(11)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        borderColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        onAccepted: (finalText) => Wallpaper.setGlyphOption(optLoader.spec.key, finalText)
                        onTextEdited: (newText) => Wallpaper.setGlyphOption(optLoader.spec.key, newText)
                    }
                }
            }
        }
    }
}
