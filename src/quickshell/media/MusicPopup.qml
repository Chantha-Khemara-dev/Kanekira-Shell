import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Effects
import "../"
import "../reusables"

MusicEqualizerState {
    id: popupRoot
    visible: false
    focus: true

    property alias maskRectOuter: borderLayer.maskRectOuter
    property alias chargeAnim: borderLayer.chargeAnim
    property alias bottomSectionSwitch: bottomHeader.bottomSectionSwitch
    readonly property var balanceSlider: audioViewLoader.item ? audioViewLoader.item.balanceSlider : null
    property real liveBalance: Number(eqData && eqData.balance !== undefined ? eqData.balance : 0)
    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { popupRoot.cfgRev++; }
        function onSettingsLoaded() { popupRoot.cfgRev++; }
        function onRawSettingsChanged() { popupRoot.cfgRev++; }
    }
    readonly property string musicPopupStyle: {
        let _ = popupRoot.cfgRev;
        if (typeof Config === "undefined" || !Config) return "native";
        let gen = Config.getSetting("general", {}) || {};
        return String(gen.musicPopupStyle || "native");
    }
    readonly property bool useBrutalShell: musicPopupStyle === "brutal" || (musicPopupStyle === "native" && ThemeBackend.brutalUi)

    property bool _destroyed: false
    property var exitCallback: null
    property alias toAudioAnim: toAudioAnim
    property alias toEqAnim: toEqAnim
    property alias toLyricsAnim: toLyricsAnim
    property alias lyricsPickerPopup: lyricsPickerPopup

    onEqDataChanged: {
        if (!balanceSlider || !balanceSlider.pressed) {
            let b = Number(eqData && eqData.balance !== undefined ? eqData.balance : 0);
            if (!isNaN(b)) liveBalance = b;
        }
    }

    function startExit(onFinished) {
        introAnim.stop();
        chargeAnim.stop();
        exitCallback = onFinished;
        exitAnim.restart();
    }

    function resetAndPlayIntro() {
        exitAnim.stop();
        exitCallback = null;
        if (!popupRoot.visible) {
            introMain = 0;
            introCover = 0;
            introText = 0;
            introControls = 0;
            introSeparator = 0;
            introEqHeader = 0;
            introEqSliders = 0;
            introPresets = 0;
            maskRectOuter.drawProgress = 0;
        }
        introAnim.restart();
        chargeAnim.restart();
        if (bottomSectionSwitch.currentIndex === 1) playAudioIntro();
    }

    readonly property bool lyricsWanted: popupRoot.active && (bottomSectionSwitch.currentIndex === 2)

    SubscriptionGate {
        target: Lyrics
        wanted: popupRoot.lyricsWanted
    }

    function updateLyricsSubscription() {
        Lyrics.customPlayer = popupRoot.lyricsWanted ? popupRoot.targetPlayer : null;
    }

    onLyricsWantedChanged: updateLyricsSubscription()

    Shortcut {
        sequence: "Tab"
        enabled: popupRoot.active
        onActivated: {
            bottomSectionSwitch.currentIndex = (bottomSectionSwitch.currentIndex + 1) % 3;
        }
    }

    Shortcut {
        sequence: "Backtab"
        enabled: popupRoot.active
        onActivated: {
            bottomSectionSwitch.currentIndex = (bottomSectionSwitch.currentIndex + 2) % 3;
        }
    }

    onActiveChanged: {
        updateLyricsSubscription();
        if (active) {
            forceActiveFocus();
            resetAndPlayIntro();
            registerSpectrum();
            triggerLocalArtFetch();
        } else {
            exitAnim.stop();
            unregisterSpectrum();
            if (lyricsPickerPopup.visible || lyricsPickerPopup.opened) {
                lyricsPickerPopup.closePicker();
            }
            if (popupRoot.eqData && popupRoot.eqData.pending) {
                popupRoot.restoreLastSavedEqualizer();
            }
            Qt.callLater(function() {
                if (!popupRoot._destroyed && !popupRoot.active) gc();
            });
        }
    }

    Component.onCompleted: {
        if (popupRoot.eqData) {
            popupRoot.savedEqData = Object.assign({}, popupRoot.eqData);
        }
        if (active) {
            forceActiveFocus();
            resetAndPlayIntro();
            registerSpectrum();
            triggerLocalArtFetch();
            updateLyricsSubscription();
        }
    }

    Component.onDestruction: {
        _destroyed = true;
        unregisterSpectrum();
        Lyrics.customPlayer = null;
    }

    Text {
        id: eqMeasureText
        visible: false
        text: popupRoot.eqData && popupRoot.eqData.pending ? (typeof I18n !== "undefined" ? I18n.t("music.eq.apply") : "Apply") : (typeof I18n !== "undefined" ? I18n.t("music.eq.saved") : "Saved")
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: lyricsMeasureText
        visible: false
        text: typeof I18n !== "undefined" ? I18n.t("music.select_local_file", "Select file") : "Select file"
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: resetMeasureText
        visible: false
        text: typeof I18n !== "undefined" ? I18n.t("music.audio.reset", "Reset") : "Reset"
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: testMeasureText
        visible: false
        text: popupRoot.audioTestRunning
            ? (typeof I18n !== "undefined" ? I18n.t("music.audio.stop_test", "Stop") : "Stop")
            : (typeof I18n !== "undefined" ? I18n.t("music.audio.test", "Test") : "Test")
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    Text {
        id: dynamicMeasureText
        visible: false
        text: typeof I18n !== "undefined" ? I18n.t("music.eq.dynamic", "Dynamic") : "Dynamic"
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popupRoot.s(11.5)
        font.bold: true
    }

    property real actionBtnMorph: 0.0
    property real audioHeaderProgress: 0.0
    property real presetSlideProgress: 0.0

    readonly property real eqActionBtnWidth: Math.max(popupRoot.s(68), eqMeasureText.implicitWidth + popupRoot.s(26))
    readonly property real audioActionBtnWidth: Math.max(popupRoot.s(84), resetMeasureText.implicitWidth + popupRoot.s(46))
    readonly property real audioTestBtnWidth: Math.max(popupRoot.s(64), Math.min(popupRoot.s(82), testMeasureText.implicitWidth + popupRoot.s(34)))
    readonly property real dynamicEqBtnWidth: Math.max(popupRoot.s(96), dynamicMeasureText.implicitWidth + popupRoot.s(56))
    readonly property real lyricsActionBtnWidth: Math.max(popupRoot.s(116), lyricsMeasureText.implicitWidth + popupRoot.s(44))
    readonly property real actionBtnCurrentWidth: actionBtnMorph <= 1.0
        ? eqActionBtnWidth + (audioActionBtnWidth - eqActionBtnWidth) * actionBtnMorph
        : audioActionBtnWidth + (lyricsActionBtnWidth - audioActionBtnWidth) * (actionBtnMorph - 1.0)

    ParallelAnimation {
        id: toLyricsAnim
        running: false
        NumberAnimation {
            target: popupRoot
            property: "actionBtnMorph"
            to: 2.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "presetSlideProgress"
            to: 1.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "audioHeaderProgress"
            to: 0.0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: toAudioAnim
        running: false
        NumberAnimation {
            target: popupRoot
            property: "actionBtnMorph"
            to: 1.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "presetSlideProgress"
            to: 1.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "audioHeaderProgress"
            to: 1.0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    ParallelAnimation {
        id: toEqAnim
        running: false
        NumberAnimation {
            target: popupRoot
            property: "actionBtnMorph"
            to: 0.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "presetSlideProgress"
            to: 0.0
            duration: 400
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: popupRoot
            property: "audioHeaderProgress"
            to: 0.0
            duration: 250
            easing.type: Easing.OutCubic
        }
    }

    onTargetPlayerChanged: {
        if (targetPlayer) currentLivePosition = targetPlayer.position;
        triggerLocalArtFetch();
        updateLyricsSubscription();
    }

    property real introMain: 0
    property real introCover: 0
    property real introText: 0
    property real introControls: 0
    property real introSeparator: 0
    property real introEqHeader: 0
    property real introEqSliders: 0
    property real introPresets: 0
    property real audioIntroBalance: 0
    property real audioIntroFlags: 0
    property real audioIntroDynamics: 0

    ParallelAnimation {
        id: audioIntroAnim
        running: false

        NumberAnimation { target: popupRoot; property: "audioIntroBalance"; from: 0; to: 1.0; duration: 560; easing.type: Easing.OutQuart }

        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation { target: popupRoot; property: "audioIntroFlags"; from: 0; to: 1.0; duration: 560; easing.type: Easing.OutQuart }
        }

        SequentialAnimation {
            PauseAnimation { duration: 150 }
            NumberAnimation { target: popupRoot; property: "audioIntroDynamics"; from: 0; to: 1.0; duration: 560; easing.type: Easing.OutQuart }
        }
    }

    function playAudioIntro() {
        audioIntroBalance = 0;
        audioIntroFlags = 0;
        audioIntroDynamics = 0;
        audioIntroAnim.restart();
    }

    ParallelAnimation {
        id: introAnim
        running: false

        NumberAnimation { target: popupRoot; property: "introMain"; to: 1.0; duration: 360; easing.type: Easing.OutQuint }

        SequentialAnimation {
            PauseAnimation { duration: 20 }
            NumberAnimation { target: popupRoot; property: "introCover"; to: 1.0; duration: 360; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 35 }
            NumberAnimation { target: popupRoot; property: "introText"; to: 1.0; duration: 350; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 50 }
            NumberAnimation { target: popupRoot; property: "introControls"; to: 1.0; duration: 360; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 65 }
            NumberAnimation { target: popupRoot; property: "introSeparator"; to: 1.0; duration: 340; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 80 }
            NumberAnimation { target: popupRoot; property: "introEqHeader"; to: 1.0; duration: 350; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 95 }
            NumberAnimation { target: popupRoot; property: "introEqSliders"; to: 1.0; duration: 380; easing.type: Easing.OutQuint }
        }

        SequentialAnimation {
            PauseAnimation { duration: 110 }
            NumberAnimation { target: popupRoot; property: "introPresets"; to: 1.0; duration: 380; easing.type: Easing.OutQuint }
        }
    }

    SequentialAnimation {
        id: exitAnim
        running: false
        ParallelAnimation {
            NumberAnimation { target: popupRoot; property: "introPresets"; to: 0.0; duration: 190; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introEqSliders"; to: 0.0; duration: 195; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introEqHeader"; to: 0.0; duration: 195; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introSeparator"; to: 0.0; duration: 195; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introControls"; to: 0.0; duration: 205; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introText"; to: 0.0; duration: 205; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introCover"; to: 0.0; duration: 205; easing.type: Easing.InOutCubic }
            NumberAnimation { target: popupRoot; property: "introMain"; to: 0.0; duration: 215; easing.type: Easing.InOutCubic }
        }
        ScriptAction {
            script: {
                if (popupRoot.exitCallback) {
                    let cb = popupRoot.exitCallback;
                    popupRoot.exitCallback = null;
                    cb();
                }
            }
        }
    }

    LyricsPicker {
        id: lyricsPickerPopup
        targetScreen: (popupRoot.Window && popupRoot.Window.window) ? popupRoot.Window.window.screen : null
        onLyricsSelected: function(filePath, fileName) {
            Lyrics.loadLocalLyricsFile(filePath);
        }
    }

    Item {
        id: mainWrapper
        anchors.fill: parent
        
        scale: 0.92 + (0.08 * popupRoot.introMain)
        opacity: popupRoot.introMain
        transform: Translate { y: popupRoot.s(12) * (1 - popupRoot.introMain) }
        onScaleChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

        MusicBorder {
            id: borderLayer
            root: popupRoot
        }

        Rectangle {
            visible: popupRoot.useBrutalShell
            x: 4
            y: 4
            width: parent.width - 4
            height: parent.height - 4
            radius: ThemeBackend.borderRadius
            color: ThemeBackend.brutalInk
        }

        Rectangle {
            id: innerBg
            anchors.fill: parent
            anchors.leftMargin: popupRoot.useBrutalShell ? 0 : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? 0 : popupRoot.s(3))
            anchors.topMargin: popupRoot.useBrutalShell ? 0 : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? 0 : popupRoot.s(3))
            anchors.rightMargin: popupRoot.useBrutalShell ? 4 : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? 0 : popupRoot.s(3))
            anchors.bottomMargin: popupRoot.useBrutalShell ? 4 : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? 0 : popupRoot.s(3))
            color: popupRoot.useBrutalShell
                ? ThemeBackend.brutalCream
                : (popupRoot.musicPopupStyle === "glass"
                    ? Qt.alpha(ThemeBackend.base, 0.55)
                    : (popupRoot.musicPopupStyle === "solid"
                        ? ThemeBackend.base
                        : (popupRoot.musicPopupStyle === "minimal"
                            ? Qt.alpha(ThemeBackend.mantle, 0.94)
                            : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)))))
            radius: popupRoot.musicPopupStyle === "minimal" ? popupRoot.s(8) : ThemeBackend.borderRadius
            border.width: popupRoot.useBrutalShell
                ? ThemeBackend.brutalBorderWidth
                : ((popupRoot.musicPopupStyle === "glass" || popupRoot.musicPopupStyle === "minimal") && !ThemeBackend.macosBlur ? 1 : 0)
            border.color: popupRoot.useBrutalShell
                ? ThemeBackend.brutalInk
                : (popupRoot.musicPopupStyle === "glass"
                    ? Qt.alpha(ThemeBackend.text, 0.22)
                    : Qt.alpha(ThemeBackend.surface2, 0.6))
            readonly property Item glassBackdropItem: bgBlur

            WallpaperBlur {
                id: bgBlur
                z: -1
                anchors.fill: parent
                radius: parent.radius
                surfaceEnabled: popupRoot.active && !popupRoot.useBrutalShell && popupRoot.musicPopupStyle !== "solid" && popupRoot.musicPopupStyle !== "minimal"
            }

            Loader {
                id: bgEffectsLoader
                anchors.fill: parent
                active: popupRoot.active && ThemeBackend.elementOpacity >= 0.999
                sourceComponent: Component {
                    Item {
                        anchors.fill: parent

                        Rectangle {
                            id: innerBgMask
                            anchors.fill: parent
                            radius: ThemeBackend.borderRadius
                            visible: false
                            layer.enabled: true
                        }

                        Item {
                            id: bgEffectsLayer
                            anchors.fill: parent

                            layer.enabled: true
                            layer.effect: MultiEffect {
                                maskEnabled: true
                                maskSource: innerBgMask
                            }

                            MusicBlurCrossfader {
                                root: popupRoot
                            }
                        }
                    }
                }
            }

            Loader {
                z: 0
                anchors.fill: parent
                active: Festive.onFor("music")
                sourceComponent: Component {
                    MusicChristmasUnder {
                        root: popupRoot
                    }
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: popupRoot.s(18)
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: popupRoot.s(224)
                    spacing: popupRoot.s(16)

                    MusicCover {
                        root: popupRoot
                    }

                    MusicTrackControls {
                        root: popupRoot
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: popupRoot.s(2)
                    Layout.topMargin: popupRoot.s(16)
                    Layout.bottomMargin: popupRoot.s(16)
                    color: Festive.onFor("music") ? "transparent" : "#1AFFFFFF"
                    radius: popupRoot.s(1)

                    opacity: popupRoot.introSeparator
                    transform: Translate { y: popupRoot.s(12) * (1 - popupRoot.introSeparator) }

                    Loader {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.max(2, popupRoot.s(2.4))
                        active: Festive.onFor("music")
                        sourceComponent: Component {
                            FestiveCandyFrame {
                                enabled: false
                                opacity: 0.55
                                radius: height / 2
                                step: Math.max(6, height * 3.5)
                                stripeColor: Festive.red
                                creamColor: Festive.cream
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: popupRoot.s(12)

                    MusicBottomHeader {
                        id: bottomHeader
                        root: popupRoot
                    }

                    Item {
                        id: bottomViewsContainer
                        Layout.fillWidth: true
                        Layout.preferredHeight: popupRoot.s(235)

                        Item {
                            id: eqViewSlot
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: popupRoot.bottomSectionSwitch.currentIndex === 0 ? 0 : -parent.width - popupRoot.s(24)
                            opacity: popupRoot.bottomSectionSwitch.currentIndex === 0 ? 1.0 : 0.0
                            visible: opacity > 0.0
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                            Loader {
                                id: eqViewLoader
                                anchors.fill: parent
                                active: popupRoot.active && (popupRoot.bottomSectionSwitch.currentIndex === 0 || eqViewSlot.opacity > 0.001)
                                sourceComponent: Component {
                                    MusicEqView {
                                        root: popupRoot
                                    }
                                }
                            }
                        }

                        Item {
                            id: audioViewSlot
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: {
                                if (popupRoot.bottomSectionSwitch.currentIndex === 1) return 0;
                                return popupRoot.bottomSectionSwitch.currentIndex < 1 ? parent.width + popupRoot.s(24) : -parent.width - popupRoot.s(24);
                            }
                            opacity: popupRoot.bottomSectionSwitch.currentIndex === 1 ? 1.0 : 0.0
                            visible: opacity > 0.0
                            clip: true
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                            Loader {
                                id: audioViewLoader
                                anchors.fill: parent
                                active: popupRoot.active && (popupRoot.bottomSectionSwitch.currentIndex === 1 || audioViewSlot.opacity > 0.001)
                                sourceComponent: Component {
                                    MusicAudioView {
                                        root: popupRoot
                                    }
                                }
                            }
                        }

                        Item {
                            id: lyricsViewSlot
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width
                            x: popupRoot.bottomSectionSwitch.currentIndex === 2 ? 0 : parent.width + popupRoot.s(24)
                            opacity: popupRoot.bottomSectionSwitch.currentIndex === 2 ? 1.0 : 0.0
                            visible: opacity > 0.0
                            clip: true
                            onXChanged: if (ThemeBackend.liquidGlass && popupRoot.active) bgBlur.pokeTrack()

                            Behavior on x { NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                            Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                            Loader {
                                id: lyricsViewLoader
                                anchors.fill: parent
                                active: popupRoot.active && (popupRoot.bottomSectionSwitch.currentIndex === 2 || lyricsViewSlot.opacity > 0.001)
                                sourceComponent: Component {
                                    MusicLyricsView {
                                        root: popupRoot
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Loader {
            z: 200
            anchors.fill: parent
            active: Festive.onFor("music")
            sourceComponent: Component {
                MusicChristmasOver {
                    root: popupRoot
                }
            }
        }
    }
}
