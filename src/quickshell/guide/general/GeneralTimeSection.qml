import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsBlob {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    property string timeFormat: "HH:mm:ss"

    readonly property bool is12Hour: section.timeFormat.indexOf("h") !== -1
        || section.timeFormat.indexOf("a") !== -1
        || section.timeFormat.indexOf("A") !== -1

    readonly property var clockFormatOptions: ["24-hour", "12-hour (AM/PM)"]

    function load() {
        let bs = Config.getSetting("bar", {});
        section.timeFormat = bs && bs.time && bs.time.format !== undefined ? bs.time.format : "HH:mm:ss";
    }

    function save(fmt) {
        section.timeFormat = fmt;
        let current = Config.getSetting("bar", {});
        if (!current.time) current.time = {};
        current.time.format = fmt;
        Config.setSetting("bar", current);
    }

    function setClockMode(use12Hour) {
        let keepSeconds = section.timeFormat.indexOf("ss") !== -1 || section.timeFormat.indexOf("s") !== -1;
        let fmt = use12Hour
            ? (keepSeconds ? "hh:mm:ss AP" : "hh:mm AP")
            : (keepSeconds ? "HH:mm:ss" : "HH:mm");
        section.save(fmt);
    }

    Component.onCompleted: load()

    Connections {
        target: Config
        function onSettingsLoaded() { section.load(); }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        icon: "󰅐"
        title: "Clock format"
        description: "Show the clock in 12-hour (AM/PM) or 24-hour format"

        Dropdown {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(150)
            implicitHeight: rootObj.s(32)
            options: section.clockFormatOptions
            currentIndex: section.is12Hour ? 1 : 0
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface0
            hoverColor: ThemeBackend.surface1
            dropdownColor: ThemeBackend.surface0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            textColor: ThemeBackend.text
            activeTextColor: ThemeBackend.crust
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)
            onSelected: function(index, value) { section.setClockMode(index === 1); }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        icon: "󰅐"
        title: I18n.t("guide.bar.time.title", "Time format")
        description: I18n.t("guide.bar.time.desc", "Format string (e.g. HH:mm:ss or hh:mm AP)")

        Input {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            implicitWidth: rootObj.s(140)
            implicitHeight: rootObj.s(32)
            text: section.timeFormat
            placeholderText: "HH:mm:ss"
            baseColor: ThemeBackend.surface0
            accentColor: ThemeBackend.mauve
            textColor: ThemeBackend.text
            subTextColor: ThemeBackend.subtext0
            borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
            cornerRadius: ThemeBackend.borderRadius
            fontPixelSize: rootObj.s(11)
            onTextEdited: function(newText) { section.save(newText); }
            onAccepted: function(finalText) { section.save(finalText); }
        }
    }
}
