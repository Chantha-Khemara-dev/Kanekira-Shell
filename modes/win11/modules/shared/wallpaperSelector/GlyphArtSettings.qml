import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import qs.services as Win11Services
import qs.modules.common.widgets as Win11Widgets
import "root:modules/common/widgets/GlyphArt.js" as Glyphs
import "compat"
import "reusables"

ColumnLayout {
    id: root

    required property var rootObj

    function s(val) {
        return (rootObj && typeof rootObj.s === "function") ? rootObj.s(val) : Scaler.s(val);
    }

    readonly property var held: Wallpaper.glyphSettings
    readonly property var values: Glyphs.settings(key => held[key])
    readonly property string sourceVal: String(held.source ?? "wallpaper")
    property bool adjusting: false

    readonly property var sourceEntries: {
        let arr = [{ value: "wallpaper", label: "Your wallpaper" }];
        let subs = Glyphs.subjects();
        for (let i = 0; i < subs.length; i++) arr.push(subs[i]);
        arr.push({ value: "word", label: "A word" });
        return arr;
    }

    readonly property url sampleUrl: Win11Services.Wallpapers.effectiveWallpaperUrl || ""

    spacing: s(8)

    // Shows row
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: s(44)
        radius: ThemeBackend.clampedBorderRadius
        color: ThemeBackend.faded(ThemeBackend.surface0)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.08)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(12)
            anchors.rightMargin: root.s(10)
            spacing: root.s(8)

            Text {
                text: "󰋩"
                color: ThemeBackend.mauve
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(14)
            }

            Text {
                Layout.fillWidth: true
                text: "Shows"
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.Medium
            }

            ComboBox {
                id: showsCombo
                Layout.preferredWidth: root.s(165)
                Layout.preferredHeight: root.s(28)
                model: root.sourceEntries.map(e => e.label)
                currentIndex: {
                    let idx = root.sourceEntries.findIndex(e => e.value === root.sourceVal);
                    return idx >= 0 ? idx : 0;
                }
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                onActivated: (index) => {
                    if (index >= 0 && index < root.sourceEntries.length) {
                        Wallpaper.setGlyphOption("source", root.sourceEntries[index].value);
                    }
                }
            }
        }
    }

    // Word row (when source === "word")
    Rectangle {
        Layout.fillWidth: true
        visible: root.sourceVal === "word"
        implicitHeight: s(44)
        radius: ThemeBackend.clampedBorderRadius
        color: ThemeBackend.faded(ThemeBackend.surface0)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.08)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(12)
            anchors.rightMargin: root.s(10)
            spacing: root.s(8)

            Text {
                text: "󰊄"
                color: ThemeBackend.mauve
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(14)
            }

            Text {
                Layout.fillWidth: true
                text: "Word"
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.Medium
            }

            TextField {
                Layout.preferredWidth: root.s(180)
                Layout.preferredHeight: root.s(28)
                text: String(root.held.word ?? "")
                placeholderText: "Word (| = new line)"
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(11)
                color: ThemeBackend.text
                onTextEdited: Wallpaper.setGlyphOption("word", text)
            }
        }
    }

    // 16 Looks preview grid
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: looksGrid.implicitHeight + root.s(20)
        radius: ThemeBackend.clampedBorderRadius
        color: ThemeBackend.faded(ThemeBackend.surface0)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.08)

        Win11Widgets.GlyphLookGrid {
            id: looksGrid
            anchors.fill: parent
            anchors.margins: root.s(10)
            current: String(root.held.look ?? "signal")
            sample: root.sampleUrl
            theme: [
                Qt.darker(ThemeBackend.mauve, 2.2),
                ThemeBackend.mauve,
                Qt.lighter(ThemeBackend.mauve, 1.7),
                ThemeBackend.text
            ]
            textColor: ThemeBackend.text
            ringColor: ThemeBackend.mauve
            chipRadius: Math.max(4, Math.min(10, ThemeBackend.borderRadius))
            chipWidth: width > 0 ? Math.floor((width - 10 * 3) / 4) : root.s(110)
            fontFamily: ThemeBackend.fontFamily
            fontPixelSize: root.s(11)
            onPicked: (look) => {
                if (!Wallpaper.glyphsMode) Wallpaper.toggleGlyphsMode();
                Wallpaper.setGlyphBulk(Glyphs.lookWrites("", look));
            }
        }
    }

    // Restore defaults row
    Rectangle {
        Layout.fillWidth: true
        visible: Glyphs.changed(key => root.held[key])
        implicitHeight: s(42)
        radius: ThemeBackend.clampedBorderRadius
        color: ThemeBackend.faded(ThemeBackend.surface0)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.08)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(12)
            anchors.rightMargin: root.s(10)
            spacing: root.s(8)

            Text {
                text: "󰑐"
                color: ThemeBackend.mauve
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(14)
            }

            Text {
                Layout.fillWidth: true
                text: "Restore defaults"
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.Medium
            }

            ClickButton {
                height: root.s(26)
                horizontalPadding: root.s(12)
                cornerRadius: ThemeBackend.borderRadius
                buttonText: "Restore"
                textFontSize: root.s(11)
                accentColor: ThemeBackend.surface1
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text
                onClicked: Wallpaper.setGlyphBulk(Glyphs.defaults(""))
            }
        }
    }

    // Adjust this look toggle
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: s(44)
        radius: ThemeBackend.clampedBorderRadius
        color: ThemeBackend.faded(ThemeBackend.surface0)
        border.width: 1
        border.color: Qt.alpha(ThemeBackend.text, 0.08)

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(12)
            anchors.rightMargin: root.s(10)
            spacing: root.s(8)

            Text {
                text: "󰒓"
                color: ThemeBackend.mauve
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(14)
            }

            Text {
                Layout.fillWidth: true
                text: "Adjust this look"
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: root.s(12)
                font.weight: Font.Medium
            }

            Switch {
                height: root.s(26)
                horizontalPadding: root.s(10)
                options: ["Off", "On"]
                currentIndex: root.adjusting ? 1 : 0
                cornerRadius: ThemeBackend.borderRadius
                fontPixelSize: root.s(11)
                baseColor: ThemeBackend.surface1
                bgOpacity: ThemeBackend.elementOpacity
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.subtext0
                activeTextColor: ThemeBackend.crust
                onValueChanged: (index) => { root.adjusting = (index === 1); }
            }
        }
    }

    // Fine-tune options repeater
    Repeater {
        model: root.adjusting ? Glyphs.OPTIONS : []
        delegate: Rectangle {
            id: optRow
            required property var modelData
            readonly property var spec: modelData
            readonly property var val: root.values[spec.key]
            Layout.fillWidth: true
            visible: Glyphs.shown(spec, key => root.values[key])
            implicitHeight: visible ? root.s(40) : 0
            radius: ThemeBackend.clampedBorderRadius
            color: ThemeBackend.faded(ThemeBackend.surface0)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.text, 0.06)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: root.s(12)
                anchors.rightMargin: root.s(10)
                spacing: root.s(8)

                Text {
                    Layout.fillWidth: true
                    text: optRow.spec.label
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    elide: Text.ElideRight
                }

                // Switch option
                Loader {
                    active: optRow.visible && optRow.spec.kind === "switch"
                    sourceComponent: Switch {
                        height: root.s(24)
                        horizontalPadding: root.s(8)
                        options: ["Off", "On"]
                        currentIndex: optRow.val ? 1 : 0
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: root.s(10)
                        baseColor: ThemeBackend.surface1
                        bgOpacity: ThemeBackend.elementOpacity
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.subtext0
                        activeTextColor: ThemeBackend.crust
                        onValueChanged: (index) => Wallpaper.setGlyphOption(optRow.spec.key, index === 1)
                    }
                }

                // Range option
                Loader {
                    active: optRow.visible && optRow.spec.kind === "range"
                    sourceComponent: RowLayout {
                        spacing: root.s(6)
                        Slider {
                            Layout.preferredWidth: root.s(110)
                            from: optRow.spec.min
                            to: optRow.spec.max
                            stepSize: optRow.spec.step || 1
                            value: Number(optRow.val)
                            onMoved: Wallpaper.setGlyphOption(optRow.spec.key, Math.round(value * 100) / 100)
                        }
                        Text {
                            Layout.preferredWidth: root.s(38)
                            horizontalAlignment: Text.AlignRight
                            text: String(optRow.val) + (optRow.spec.unit || "")
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: root.s(10)
                        }
                    }
                }

                // Choice option
                Loader {
                    active: optRow.visible && optRow.spec.kind === "choice"
                    sourceComponent: ComboBox {
                        Layout.preferredWidth: root.s(145)
                        Layout.preferredHeight: root.s(26)
                        model: optRow.spec.choices.map(c => c[1])
                        currentIndex: {
                            let idx = optRow.spec.choices.findIndex(c => c[0] === String(optRow.val));
                            return idx >= 0 ? idx : 0;
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        onActivated: (index) => {
                            if (index >= 0 && index < optRow.spec.choices.length) {
                                Wallpaper.setGlyphOption(optRow.spec.key, optRow.spec.choices[index][0]);
                            }
                        }
                    }
                }

                // Colour option
                Loader {
                    active: optRow.visible && optRow.spec.kind === "colour"
                    sourceComponent: ComboBox {
                        Layout.preferredWidth: root.s(135)
                        Layout.preferredHeight: root.s(26)
                        model: Glyphs.INKS.map(c => c[1])
                        currentIndex: {
                            let idx = Glyphs.INKS.findIndex(c => c[0].toLowerCase() === String(optRow.val).toLowerCase());
                            return idx >= 0 ? idx : 0;
                        }
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        onActivated: (index) => {
                            if (index >= 0 && index < Glyphs.INKS.length) {
                                Wallpaper.setGlyphOption(optRow.spec.key, Glyphs.INKS[index][0]);
                            }
                        }
                    }
                }

                // Text option
                Loader {
                    active: optRow.visible && optRow.spec.kind !== "switch" && optRow.spec.kind !== "range" && optRow.spec.kind !== "choice" && optRow.spec.kind !== "colour"
                    sourceComponent: TextField {
                        Layout.preferredWidth: root.s(145)
                        Layout.preferredHeight: root.s(26)
                        text: String(optRow.val ?? "")
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(10)
                        color: ThemeBackend.text
                        onTextEdited: Wallpaper.setGlyphOption(optRow.spec.key, text)
                    }
                }
            }
        }
    }
}
