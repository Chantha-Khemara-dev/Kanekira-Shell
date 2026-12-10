import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

GuideTab {
    id: sddmTabRoot

    property bool currentSync: true
    property var infoThemes: []
    property string currentTheme: ""
    property string selectedTheme: ""
    property string desktopWallpaper: ""
    property string sddmBackground: ""
    property bool sddmMatches: false
    property string statusText: ""

    readonly property string syncScript: (typeof Caching !== "undefined" && Caching.serpantinumDir)
        ? Caching.serpantinumDir + "/../scripts/bin/sync-wallpaper.py"
        : Quickshell.shellPath("../../../scripts/bin/sync-wallpaper.py")
    readonly property string themeHelper: (typeof Caching !== "undefined" && Caching.serpantinumDir)
        ? Caching.serpantinumDir + "/../scripts/bin/sddm-apply-theme.sh"
        : Quickshell.shellPath("../../../scripts/bin/sddm-apply-theme.sh")

    function syncSettings() {
        let s = (typeof Config !== "undefined" && typeof Config.getSetting === "function")
            ? Config.getSetting("sddm", { "syncWallpaper": true }) : null;
        sddmTabRoot.currentSync = !(s && s.syncWallpaper === false);
    }

    function updateSddmSetting(key, value) {
        let cur = JSON.parse(JSON.stringify(Config.getSetting("sddm", { "syncWallpaper": true }) || { "syncWallpaper": true }));
        cur[key] = value;
        Config.setSetting("sddm", cur);
    }

    function wpBasename() {
        if (!sddmTabRoot.desktopWallpaper) return "—";
        let parts = sddmTabRoot.desktopWallpaper.split("/");
        return parts[parts.length - 1] || sddmTabRoot.desktopWallpaper;
    }

    function bgBasename() {
        if (!sddmTabRoot.sddmBackground) return "—";
        let parts = sddmTabRoot.sddmBackground.split("/");
        return parts[parts.length - 1] || sddmTabRoot.sddmBackground;
    }

    function refreshInfo() {
        if (!infoProc.running) {
            infoProc.running = true;
        }
    }

    Process {
        id: infoProc
        command: ["python3", sddmTabRoot.syncScript, "--sddm-info"]
        stdout: StdioCollector {
            onStreamFinished: text => {
                try {
                    let d = JSON.parse(text.trim());
                    if (d.themes) sddmTabRoot.infoThemes = d.themes;
                    if (d.currentTheme) {
                        sddmTabRoot.currentTheme = d.currentTheme;
                        if (!sddmTabRoot.selectedTheme) sddmTabRoot.selectedTheme = d.currentTheme;
                    }
                    if (d.desktopWallpaper !== undefined) sddmTabRoot.desktopWallpaper = d.desktopWallpaper;
                    if (d.sddmBackground !== undefined) sddmTabRoot.sddmBackground = d.sddmBackground;
                    sddmTabRoot.sddmMatches = !!d.sddmMatches;
                } catch (e) { /* keep previous values */ }
            }
        }
    }

    Process {
        id: applySddmProc
        command: ["python3", sddmTabRoot.syncScript, "--apply-sddm"]
        onExited: (code, status) => {
            sddmTabRoot.statusText = code === 0
                ? I18n.t("guide.sddm.applied", "SDDM wallpaper updated")
                : I18n.t("guide.sddm.apply_failed", "Could not update SDDM background (permissions?)");
            sddmTabRoot.refreshInfo();
        }
    }

    Process {
        id: applyThemeProc
        onExited: (code, status) => {
            if (code === 0) {
                sddmTabRoot.statusText = I18n.t("guide.sddm.theme_applied", "Login theme switched — applies at next login");
            } else if (code === 126 || code === 127) {
                sddmTabRoot.statusText = I18n.t("guide.sddm.theme_cancelled", "Cancelled or pkexec unavailable");
            } else {
                sddmTabRoot.statusText = I18n.t("guide.sddm.theme_failed", "Failed to apply login theme");
            }
            sddmTabRoot.refreshInfo();
        }
    }

    onVisibleChanged: {
        if (visible) {
            syncSettings();
            refreshInfo();
        }
    }

    Component.onCompleted: {
        syncSettings();
        refreshInfo();
    }

    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() {
            sddmTabRoot.syncSettings();
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        anchors.bottomMargin: rootObj.s(8)
        contentHeight: settingsCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: settingsCol
            width: parent.width
            spacing: rootObj.s(6)

            SettingsBlob {
                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰌾"
                    title: I18n.t("guide.sddm.sync.title", "Sync wallpaper with desktop")
                    description: I18n.t("guide.sddm.sync.desc", "Show the same wallpaper on the login screen, updated in realtime")

                    Toggle {
                        id: syncToggle
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        checked: sddmTabRoot.currentSync
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface1
                        handleColor: ThemeBackend.crust
                        handleOffColor: ThemeBackend.text
                        onToggled: function(val) {
                            sddmTabRoot.currentSync = val;
                            sddmTabRoot.updateSddmSetting("syncWallpaper", val);
                            if (val && !applySddmProc.running) applySddmProc.running = true;
                        }
                    }
                }

                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰸉"
                    title: I18n.t("guide.sddm.desktop.title", "Desktop wallpaper")
                    description: sddmTabRoot.wpBasename()

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        buttonText: I18n.t("guide.sddm.apply_now", "Apply to SDDM now")
                        buttonIcon: "󰌾"
                        iconFontSize: rootObj.s(15)
                        textFontSize: rootObj.s(11)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: {
                            if (!applySddmProc.running) applySddmProc.running = true;
                        }
                    }
                }
            }

            SettingsBlob {
                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰏘"
                    title: I18n.t("guide.sddm.theme.title", "Login theme (SDDM)")
                    description: (sddmTabRoot.currentTheme ? sddmTabRoot.currentTheme : "—") + "  •  " + sddmTabRoot.bgBasename()

                    Dropdown {
                        id: themeDropdown
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: rootObj.s(200)
                        implicitHeight: rootObj.s(32)
                        options: sddmTabRoot.infoThemes
                        currentIndex: Math.max(0, sddmTabRoot.infoThemes.indexOf(sddmTabRoot.selectedTheme || sddmTabRoot.currentTheme))
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.surface0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        fontPixelSize: rootObj.s(11)
                        onValueChanged: function(index, value) {
                            sddmTabRoot.selectedTheme = value;
                        }
                    }
                }

                SettingsRow {
                    rootObj: sddmTabRoot.rootObj
                    icon: "󰏗"
                    title: I18n.t("guide.sddm.theme_apply.title", "Apply login theme")
                    description: I18n.t("guide.sddm.theme_apply.desc", "Requires admin approval (pkexec); takes effect at next login")

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitHeight: rootObj.s(32)
                        horizontalPadding: rootObj.s(14)
                        buttonText: I18n.t("guide.sddm.theme_apply.btn", "Apply theme")
                        buttonIcon: "󰏘"
                        iconFontSize: rootObj.s(15)
                        textFontSize: rootObj.s(11)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        onClicked: {
                            let t = sddmTabRoot.selectedTheme || sddmTabRoot.currentTheme;
                            if (!t || applyThemeProc.running) return;
                            applyThemeProc.command = ["pkexec", sddmTabRoot.themeHelper, t];
                            applyThemeProc.running = true;
                        }
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: rootObj.s(4)
                Layout.rightMargin: rootObj.s(4)
                text: sddmTabRoot.sddmMatches
                    ? I18n.t("guide.sddm.matches", "Login screen matches the desktop wallpaper")
                    : I18n.t("guide.sddm.nomatch", "Login screen differs from the desktop wallpaper")
                color: sddmTabRoot.sddmMatches ? ThemeBackend.green : ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(11)
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: rootObj.s(4)
                Layout.rightMargin: rootObj.s(4)
                visible: sddmTabRoot.statusText !== ""
                text: sddmTabRoot.statusText
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: rootObj.s(11)
                wrapMode: Text.WordWrap
            }
        }
    }
}
