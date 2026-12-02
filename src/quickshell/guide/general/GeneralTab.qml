import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"

GuideTab {
    id: generalTabRoot
    subTabIndex: 0

    onVisibleChanged: {
        if (!visible) {
            if (langDropdown.isOpen) langDropdown.closePopup();
            if (avatarDropdown.isOpen) avatarDropdown.closePopup();
            if (locationPopupLoader.item) locationPopupLoader.item.close();
            isLocEditOpen = false;
        }
    }

    property var defaultGeneralSettings: {
        "language": "en",
        "openGuideAtStartup": false,
        "wallpaperDir": "",
        "workspaceCount": 8,
        "avatarPath": "",
        "muteSfx": false,
        "sfxVolume": 100,
        "quickactions": false,
        "popupScale": 1.0,
        "panelBelowBar": true,
        "detachPopups": true,
        "panelGapPx": 10,
        "appGapPx": 10
    }

    property var generalSettings: Config.getSetting("general", defaultGeneralSettings)
    property string currentLanguage: generalSettings.language !== undefined ? generalSettings.language : I18n.currentLang
    property bool muteSfx: generalSettings.muteSfx !== undefined ? generalSettings.muteSfx : false
    property real sfxVolume: generalSettings.sfxVolume !== undefined ? generalSettings.sfxVolume : 100
    property bool quickactions: generalSettings.quickactions !== undefined ? generalSettings.quickactions : false
    property real popupScale: {
        let v = generalSettings.popupScale !== undefined ? Number(generalSettings.popupScale) : 1.0;
        return (isNaN(v) || v <= 0) ? 1.0 : Math.max(0.6, Math.min(1.3, v));
    }
    property bool panelBelowBar: generalSettings.panelBelowBar !== undefined ? Boolean(generalSettings.panelBelowBar) : true
    property bool detachPopups: generalSettings.detachPopups !== undefined ? Boolean(generalSettings.detachPopups) : true
    property int panelGapPx: {
        let v = generalSettings.panelGapPx !== undefined ? Number(generalSettings.panelGapPx) : 10;
        if (isNaN(v) || v < 0 || v > 36) return 10;
        return Math.round(v);
    }
    property int appGapPx: {
        let v = generalSettings.appGapPx !== undefined ? Number(generalSettings.appGapPx) : 10;
        if (isNaN(v) || v < 0 || v > 36) return 10;
        return Math.round(v);
    }
    property bool isLocEditOpen: false

    property alias langDropdown: profileSection.langDropdown
    property alias avatarDropdown: profileSection.avatarDropdown
    property alias latInput: locationSection.latInput
    property alias lonInput: locationSection.lonInput
    property alias sfxVolumeDebounceTimer: sfxVolumeDebounceTimer

    Timer {
        id: sfxVolumeDebounceTimer
        interval: 100
        repeat: false
        onTriggered: {
            generalTabRoot.updateGeneralSettings();
        }
    }

    property string currentAvatarSourcePath: {
        let saved = (generalSettings && generalSettings.avatarPath !== undefined) ? generalSettings.avatarPath : "";
        let path = saved !== "" ? saved : (SystemInfo.avatarPath || "");
        if (path.startsWith("file://")) {
            path = path.substring(7);
        }
        return path;
    }

    property var languageCodes: ["en", "fr", "ua", "ru", "de", "es", "it", "hy", "vi", "ko", "pt", "az", "ar", "ja", "zh", "zh_tw", "pl", "tr", "id", "nl", "fa", "hi", "bg", "hr", "sr"]
    property var languageNames: ["English", "Français", "Українська", "Русский", "Deutsch", "Español", "Italiano", "Հայերեն", "Tiếng Việt", "한국어", "Português", "Azərbaycanca", "العربية", "日本語", "简体中文", "繁體中文", "Polski", "Türkçe", "Bahasa Indonesia", "Nederlands", "فارسی", "हिन्दी", "Български", "Hrvatski", "Српски (ћирилица)"]

    Connections {
        target: Config
        function onSettingsLoaded() {
            let gs = Config.getSetting("general", generalTabRoot.defaultGeneralSettings);
            generalTabRoot.currentLanguage = gs.language !== undefined ? gs.language : I18n.currentLang;
            generalTabRoot.muteSfx = gs.muteSfx !== undefined ? gs.muteSfx : false;
            generalTabRoot.sfxVolume = gs.sfxVolume !== undefined ? gs.sfxVolume : 100;
            generalTabRoot.quickactions = gs.quickactions !== undefined ? gs.quickactions : false;
            generalTabRoot.generalSettings = gs;
        }
    }

    Connections {
        target: Location
        function onLocationUpdated() {
            if (Location.locationData && Location.locationData.latitude !== undefined) {
                latInput.text = Location.locationData.latitude.toString();
            }
            if (Location.locationData && Location.locationData.longitude !== undefined) {
                lonInput.text = Location.locationData.longitude.toString();
            }
        }
    }

    function updateGeneralSettings() {
        if (typeof Config !== "undefined" && !Config.dataReady) return;
        let current = Object.assign({}, Config.getSetting("general", generalTabRoot.defaultGeneralSettings));
        let prevAvatar = current.avatarPath;
        current.language = generalTabRoot.currentLanguage;
        current.avatarPath = generalTabRoot.currentAvatarSourcePath;
        current.muteSfx = generalTabRoot.muteSfx;
        current.sfxVolume = generalTabRoot.sfxVolume;
        current.quickactions = generalTabRoot.quickactions;
        current.popupScale = generalTabRoot.popupScale;
        current.panelBelowBar = generalTabRoot.panelBelowBar;
        current.detachPopups = generalTabRoot.detachPopups;
        current.panelGapPx = generalTabRoot.panelGapPx;
        current.appGapPx = generalTabRoot.appGapPx;
        Config.setSetting("general", current);
        // SDDM (login screen) reads AccountsService, not settings.json.
        // Push the new picture there over D-Bus as soon as it is chosen.
        if (prevAvatar !== current.avatarPath && SystemInfo.syncAvatar)
            SystemInfo.syncAvatar();
    }

    function openImagePicker(initialPath) {
        imagePickerLoader.active = true;
        imagePickerLoader.item.openPicker(initialPath);
    }

    function openLocationPopup() {
        locationPopupLoader.active = true;
        locationPopupLoader.item.open();
    }

    Loader {
        id: imagePickerLoader
        active: false
        sourceComponent: ImagePicker {
            rootObj: generalTabRoot.rootObj
            onImageSelected: function(filePath, fileName) {
                let gs = Object.assign({}, generalTabRoot.generalSettings);
                gs.avatarPath = filePath;
                generalTabRoot.generalSettings = gs;
                generalTabRoot.updateGeneralSettings();
            }
        }
    }

    Loader {
        id: locationPopupLoader
        active: false
        sourceComponent: LocationInfo {
            rootObj: generalTabRoot.rootObj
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
                    rootObj: generalTabRoot.rootObj
                    icon: "󰖳"
                    title: "Desktop UI Mode (3-Mode)"
                    description: "Active: Serpantinum (Mode 1) • Press Win+Shift+W to cycle or click to switch shell"

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.preferredWidth: generalTabRoot.rootObj.s(135)
                        Layout.preferredHeight: generalTabRoot.rootObj.s(32)
                        horizontalPadding: generalTabRoot.rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: "Windows 11 UI"
                        textFontSize: generalTabRoot.rootObj.s(11)
                        buttonIcon: "󰖳"
                        iconFontSize: generalTabRoot.rootObj.s(14)
                        accentColor: ThemeBackend.mauve
                        textColor: ThemeBackend.crust
                        onTriggered: {
                            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "win11"]);
                        }
                    }

                    ClickButton {
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        Layout.preferredWidth: generalTabRoot.rootObj.s(135)
                        Layout.preferredHeight: generalTabRoot.rootObj.s(32)
                        horizontalPadding: generalTabRoot.rootObj.s(10)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonText: "Caelestia Shell"
                        textFontSize: generalTabRoot.rootObj.s(11)
                        buttonIcon: "󰔉"
                        iconFontSize: generalTabRoot.rootObj.s(14)
                        accentColor: ThemeBackend.blue
                        textColor: ThemeBackend.crust
                        onTriggered: {
                            Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/hypr-mode-toggle.sh", "caelestia"]);
                        }
                    }
                }
            }

            GeneralProfileSection { id: profileSection; tab: generalTabRoot }

            GeneralAudioSection { tab: generalTabRoot }

            GeneralBehaviorSection { tab: generalTabRoot }

            GeneralTimeSection { tab: generalTabRoot }

            GeneralLocationSection { id: locationSection; tab: generalTabRoot }
        }
    }
}
