import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import "../"
import "../reusables"
import "../reusables/display"

Item {
    id: root
    visible: false
    focus: true
    enabled: visible

    function s(val) {
        return Scaler.s(val);
    }

    readonly property string barPosition: {
        if (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.position !== undefined) {
            return Config.rawSettings.bar.position;
        }
        return "top";
    }

    // The panel can be dragged to either edge independently of the bar, so
    // use its own position for corner rounding and slide direction.
    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        function onSettingsLoaded() { root.cfgRev++; }
        function onRawSettingsChanged() { root.cfgRev++; }
    }

    readonly property var animCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("sidebar", {}) : {}) || {};
    }
    readonly property string animStyle: {
        let s = animCfg.syspanelAnimStyle;
        if (s && s !== "same") return s;
        return animCfg.animStyle || "slide";
    }
    readonly property int animDuration: {
        let d = Number(animCfg.animDuration);
        if (isNaN(d) || d < 80 || d > 800) d = 240;
        return animStyle === "none" ? 1 : Math.round(d);
    }
    readonly property int effectiveAnimDuration: animStyle === "none" ? 1 : Math.max(320, Math.min(480, animDuration))
    readonly property int closeDuration: animStyle === "none" ? 1 : Math.max(190, Math.round(effectiveAnimDuration * 0.65))
    readonly property bool animStagger: animCfg.animStagger !== false
    readonly property int openEasingType: {
        if (animStyle === "spring") return Easing.OutBack;
        if (animStyle === "elastic") return Easing.OutElastic;
        if (animStyle === "scale" || animStyle === "glide" || animStyle === "slideScale") return Easing.OutQuint;
        return Easing.OutQuint;
    }
    readonly property int closeEasingType: Easing.InOutCubic

    readonly property string panelSide: {
        let rs = (typeof Config !== "undefined" && Config.rawSettings) ? Config.rawSettings : {};
        let sp = rs.syspanel || {};
        if (sp.position === "left" || sp.position === "right") return sp.position;
        return barPosition === "right" ? "left" : "right";
    }
    readonly property bool isLeftAnchored: panelSide === "left"
    readonly property real slideDistance: sidebarPanel.width > 0 ? sidebarPanel.width : root.s(500)
    readonly property real rowSlideDistance: root.animStagger && root.animStyle !== "none" ? root.s(36) : 0
    readonly property real panelDir: root.isLeftAnchored ? -1.0 : 1.0
    readonly property real panelTranslateX: {
        if (ThemeBackend.macosBlur) return 0;
        let inv = 1.0 - root.introContent;
        if (animStyle === "slide" || animStyle === "spring") return panelDir * slideDistance * inv;
        if (animStyle === "elastic") return panelDir * (slideDistance * 0.55) * inv;
        if (animStyle === "slideScale") return panelDir * root.s(56) * inv;
        if (animStyle === "glide") return panelDir * root.s(52) * inv;
        return 0;
    }
    readonly property real panelTranslateY: {
        if (ThemeBackend.macosBlur) return 0;
        let inv = 1.0 - root.introContent;
        if (animStyle === "drop") return -root.s(56) * inv;
        if (animStyle === "rise") return root.s(56) * inv;
        return 0;
    }
    readonly property real panelScale: {
        if (ThemeBackend.macosBlur) return 1.0;
        let p = root.introContent;
        if (animStyle === "scale") return 0.92 + 0.08 * p;
        if (animStyle === "slideScale") return 0.95 + 0.05 * p;
        if (animStyle === "spring") return 0.96 + 0.04 * p;
        if (animStyle === "elastic") return 0.94 + 0.06 * p;
        if (animStyle === "drop" || animStyle === "rise") return 0.97 + 0.03 * p;
        return 1.0;
    }

    readonly property bool isDesktop: UPower.displayDevice.ready ? !UPower.displayDevice.isLaptopBattery : SystemInfo.isDesktop

    readonly property real boxRadius: Math.min(ThemeBackend.borderRadius > 0 ? Math.max(ThemeBackend.borderRadius, root.s(14)) : root.s(14), root.s(20))
    readonly property real cardRadius: Math.min(ThemeBackend.borderRadius > 0 ? Math.max(ThemeBackend.borderRadius, root.s(12)) : root.s(12), root.s(16))
    readonly property bool isBrutal: ThemeBackend.brutalUi

    readonly property color briColor: root.isBrutal ? ThemeBackend.brutalPurple : Qt.lighter(ThemeBackend.mauve, 1.1)
    readonly property color volColor: root.isBrutal ? ThemeBackend.brutalTeal : ThemeBackend.blue
    readonly property color profileColor: Qt.lighter(ThemeBackend.blue, 1.45)

    readonly property int batCapacity: UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) : 0
    readonly property bool isCharging: UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged)

    readonly property string batStatus: {
        if (!UPower.displayDevice.ready) return "Unknown";
        switch (UPower.displayDevice.state) {
            case UPowerDeviceState.FullyCharged: return "Fully Charged";
            case UPowerDeviceState.Charging: return "Charging";
            case UPowerDeviceState.Discharging: return "Discharging";
            case UPowerDeviceState.PendingCharge: return "Plugged in (Hold)";
            case UPowerDeviceState.PendingDischarge: return "Discharging";
            case UPowerDeviceState.Empty: return "Empty";
            default: return UPower.displayDevice.percentage >= 0.99 ? "Fully Charged" : "Plugged in";
        }
    }

    readonly property string powerProfile: {
        switch (PowerProfiles.profile) {
            case PowerProfile.Performance: return "performance";
            case PowerProfile.PowerSaver: return "power-saver";
            default: return "balanced";
        }
    }

    readonly property real sysVolume: Audio.defaultSink && Audio.defaultSink.audio ? Math.round(Audio.defaultSink.audio.volume * 100) : 0
    readonly property bool sysMuted: Audio.defaultSink && Audio.defaultSink.audio ? Audio.defaultSink.audio.muted : false

    readonly property real sysMicVolume: Audio.defaultSource && Audio.defaultSource.audio ? Math.round(Audio.defaultSource.audio.volume * 100) : 0
    readonly property bool sysMicMuted: Audio.defaultSource && Audio.defaultSource.audio ? Audio.defaultSource.audio.muted : false

    property real sysBrightness: 0

    property bool wifiRadioEnabled: Networking.wifiEnabled
    property bool btRadioEnabled: Boolean(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled)

    Connections {
        target: Bluetooth
        ignoreUnknownSignals: true
        function onDefaultAdapterChanged() {
            root.btRadioEnabled = Boolean(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled);
        }
    }

    Connections {
        target: Bluetooth.defaultAdapter || null
        ignoreUnknownSignals: true
        function onEnabledChanged() {
            root.btRadioEnabled = Boolean(Bluetooth.defaultAdapter && Bluetooth.defaultAdapter.enabled);
        }
    }

    property bool isDraggingVol: false
    property bool isDraggingMic: false
    property bool isDraggingBri: false
    readonly property bool usesDdcBrightness: OsdController.brightnessBackend === "ddc"

    property bool btStateBeforeAirplane: false
    property bool wifiStateBeforeAirplane: true

    readonly property var syspanelCfg: {
        let _d = cfgRev;
        return (typeof Config !== "undefined" ? Config.getSetting("syspanel", {}) : {}) || {};
    }
    readonly property string layoutMode: syspanelCfg.layoutMode === "stacked" ? "stacked" : "bento"
    readonly property bool bentoFlipped: Boolean(syspanelCfg.bentoFlipped)
    readonly property bool showSliders: syspanelCfg.showSliders !== false
    readonly property bool showQuickActions: syspanelCfg.showQuickActions !== false
    readonly property bool showMedia: syspanelCfg.showMedia !== false
    readonly property bool showExtraButtons: syspanelCfg.showExtraButtons !== false
    readonly property bool alwaysShowMediaCard: syspanelCfg.alwaysShowMedia !== false
    readonly property bool showNotifs: syspanelCfg.showNotifs !== false
    readonly property bool showBottomWidgets: syspanelCfg.showBottomWidgets !== false
    readonly property int leftButtonCount: Math.max(4, Math.min(16, Number(syspanelCfg.leftButtonCount) || 8))
    readonly property real bannerBaseHeight: {
        let v = Number(syspanelCfg.bannerHeight);
        if (isNaN(v) || v <= 0) return 74;
        return Math.max(56, Math.min(360, v));
    }
    readonly property real bannerBasePan: {
        let v = Number(syspanelCfg.bannerPanY);
        if (isNaN(v)) return 0.5;
        return Math.max(0, Math.min(1, v));
    }
    readonly property real editPopupOffsetY: {
        let v = Number(syspanelCfg.editPopupOffsetY);
        return isNaN(v) ? 0 : v;
    }
    readonly property var backdropBlur: panelBlur

    function updateSyspanelSetting(key, val) {
        if (typeof Config === "undefined") return;
        let sp = Object.assign({}, Config.getSetting("syspanel", {}) || {});
        sp[key] = val;
        Config.setSetting("syspanel", sp);
    }

    function resetSyspanelLayout() {
        if (typeof Config === "undefined") return;
        let sp = Object.assign({}, Config.getSetting("syspanel", {}) || {});
        delete sp.layoutMode;
        delete sp.bentoFlipped;
        delete sp.showSliders;
        delete sp.showQuickActions;
        delete sp.showMedia;
        delete sp.showExtraButtons;
        delete sp.alwaysShowMedia;
        delete sp.showNotifs;
        delete sp.showBottomWidgets;
        delete sp.leftButtonCount;
        delete sp.bannerHeight;
        delete sp.bannerPanY;
        delete sp.editPopupOffsetY;
        Config.setSetting("syspanel", sp);
    }

    property bool canHibernate: false
    property bool showMediaCard: false
    property bool editMode: false

    function openDialog(name) {
        dialogsOverlay.activeDialog = name;
    }

    function openBottomTab(tabIdx) {
        bottomWidgets.activeTab = tabIdx;
        bottomWidgets.expanded = true;
    }

    function switchAppWidget(name, arg) {
        if (typeof masterWindow !== "undefined") {
            if (name === "settings" || name === "guide") {
                if (typeof masterWindow.handleEmbeddedSettings === "function") {
                    masterWindow.handleEmbeddedSettings("open", arg || "");
                    return;
                }
            }
            if (typeof masterWindow.switchWidget === "function") {
                masterWindow.switchWidget(name, arg || "");
                return;
            }
        }
        Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/qs_manager.sh", "toggle", name, arg || ""]);
    }

    readonly property color batColorFlat: {
        if (!UPower.displayDevice.ready) return ThemeBackend.blue;
        if (isCharging) return ThemeBackend.green;
        if (batCapacity <= 20) return ThemeBackend.red;
        return ThemeBackend.blue;
    }

    property real animCapacity: 0
    Behavior on animCapacity {
        enabled: root.visible
        NumberAnimation { duration: 1000; easing.type: Easing.OutQuint }
    }

    onBatCapacityChanged: {
        if (root.visible) animCapacity = batCapacity;
    }

    Connections {
        target: OsdController
        function onSysBrightnessChanged() {
            if (!root.isDraggingBri) root.sysBrightness = OsdController.sysBrightness;
        }
    }

    Process {
        id: hibernateCheck
        running: false
        command: ["serpantinum-core", "system", "can-hibernate"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.canHibernate = (this.text.trim() === "yes");
            }
        }
    }

    property real introContent: 0.0
    property real introTop: 0.0
    property real introSliders: 0.0
    property real introQuickActions: 0.0
    property real introNotifs: 0.0
    property real introActions: 0.0
    property real introCore: 0.0
    property bool _hibernateChecked: false

    // The panel slides via a Translate transform, which does not change the
    // item's x/y/scale, so WallpaperBlur never sees it move and its glass
    // backdrop stays anchored to the old position until the animation ends
    // (visible jerk/snap). Poke geometry tracking on every progress change so
    // the backdrop follows the slide frame by frame. Inner GlassFill cards
    // follow automatically through the backdrop's frameChanged signal.
    onIntroContentChanged: panelBlur.pokeTrack()

    function resetAndPlayIntro() {
        closeSequence.stop();
        exitCallback = null;
        startupSequence.restart();
    }

    Timer {
        id: deferredOpenTimer
        interval: 240
        repeat: false
        onTriggered: {
            if (!root.visible) return;
            SystemInfo.fetch();
            quickActionsBox.refreshAllStates();
            briPollerTimer.interval = 60;
            briPollerTimer.restart();
        }
    }

    onVisibleChanged: {
        NotificationManager.sysPanelOpen = visible;
        if (visible) {
            if (!root._hibernateChecked) { root._hibernateChecked = true; hibernateCheck.running = true; }
            forceActiveFocus();
            resetAndPlayIntro();
            animCapacity = batCapacity;
            bottomWidgets.currentDate = new Date();
            if (!root.isDraggingBri) root.sysBrightness = OsdController.sysBrightness;
            deferredOpenTimer.restart();
        } else {
            deferredOpenTimer.stop();
            root.editMode = false;
            dialogsOverlay.close();
            briPollerTimer.stop();
            briPoller.running = false;
            startupSequence.stop();
            closeSequence.stop();
            introContent = 0.0;
            introTop = 0.0;
            introSliders = 0.0;
            introQuickActions = 0.0;
            introNotifs = 0.0;
            introActions = 0.0;
            introCore = 0.0;
        }
    }

    Component.onCompleted: {
        if (!root._hibernateChecked) { root._hibernateChecked = true; hibernateCheck.running = true; }
        if (visible) {
            NotificationManager.sysPanelOpen = true;
            quickActionsBox.refreshAllStates();
            root.sysBrightness = OsdController.sysBrightness;
            resetAndPlayIntro();
            forceActiveFocus();
            briPollerTimer.interval = 150;
            briPollerTimer.restart();
            animCapacity = batCapacity;
        }
    }

    Component.onDestruction: {
        NotificationManager.sysPanelOpen = false;
        briPollerTimer.stop();
    }

    Timer {
        id: briPollerTimer
        interval: 10000
        repeat: false
        onTriggered: {
            if (root.visible && root.usesDdcBrightness) {
                briPoller.running = true;
                interval = 10000;
            }
        }
    }

    Process {
        id: briPoller
        command: ["serpantinum-core", "brightness", "get"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let val = parseInt(this.text.trim());
                if (!isNaN(val) && val >= 0 && !root.isDraggingBri) {
                    root.sysBrightness = val;
                }
                if (root.visible) briPollerTimer.start();
            }
        }
    }

    ParallelAnimation {
        id: startupSequence
        NumberAnimation {
            target: root; property: "introContent"; to: 1.0
            duration: ThemeBackend.macosBlur ? 150 : (root.animStyle === "elastic" ? Math.round(root.effectiveAnimDuration * 1.4) : root.effectiveAnimDuration)
            easing.type: ThemeBackend.macosBlur ? Easing.OutCubic : root.openEasingType
            easing.overshoot: root.animStyle === "spring" ? 1.15 : 1.3
            easing.amplitude: 0.9
            easing.period: 0.45
        }
        NumberAnimation { target: root; property: "introTop"; to: 1.0; duration: root.effectiveAnimDuration; easing.type: Easing.OutQuint }

        SequentialAnimation {
            PauseAnimation { duration: root.animStagger ? 18 : 0 }
            NumberAnimation { target: root; property: "introSliders"; to: 1.0; duration: root.effectiveAnimDuration; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: root.animStagger ? 36 : 0 }
            NumberAnimation { target: root; property: "introQuickActions"; to: 1.0; duration: root.effectiveAnimDuration; easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: root.animStagger ? 54 : 0 }
            NumberAnimation { target: root; property: "introNotifs"; to: 1.0; duration: root.effectiveAnimDuration + (root.animStagger ? 25 : 0); easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: root.animStagger ? 70 : 0 }
            NumberAnimation { target: root; property: "introActions"; to: 1.0; duration: root.effectiveAnimDuration + (root.animStagger ? 30 : 0); easing.type: Easing.OutQuint }
        }
        SequentialAnimation {
            PauseAnimation { duration: root.animStagger ? 84 : 0 }
            NumberAnimation { target: root; property: "introCore"; to: 1.0; duration: root.effectiveAnimDuration + (root.animStagger ? 35 : 0); easing.type: Easing.OutQuint }
        }
    }

    property alias closeAnim: closeSequence
    property var exitCallback: null

    function startExit(onFinished) {
        startupSequence.stop();
        exitCallback = onFinished;
        closeSequence.restart();
    }

    SequentialAnimation {
        id: closeSequence
        ParallelAnimation {
            NumberAnimation { target: root; property: "introContent"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
            NumberAnimation { target: root; property: "introTop"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
            NumberAnimation { target: root; property: "introSliders"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
            NumberAnimation { target: root; property: "introQuickActions"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
            NumberAnimation { target: root; property: "introNotifs"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
            NumberAnimation { target: root; property: "introActions"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
            NumberAnimation { target: root; property: "introCore"; to: 0.0; duration: root.closeDuration; easing.type: root.closeEasingType }
        }
        ScriptAction {
            script: {
                if (root.exitCallback) {
                    let cb = root.exitCallback;
                    root.exitCallback = null;
                    cb();
                } else {
                    Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/qs_manager.sh", "close"]);
                }
            }
        }
    }

    Keys.onEscapePressed: (event) => {
        if (dialogsOverlay.activeDialog !== "") {
            dialogsOverlay.close();
            event.accepted = true;
            return;
        }
        if (root.editMode) {
            root.editMode = false;
            event.accepted = true;
            return;
        }
        if (typeof masterWindow !== "undefined" && masterWindow.switchWidget) {
            masterWindow.switchWidget("hidden", "");
        } else {
            closeSequence.restart();
        }
        event.accepted = true;
    }

    Rectangle {
        id: sidebarPanel
        anchors.fill: parent
        color: root.isBrutal ? ThemeBackend.brutalCream : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.base, Math.max(0.75, ThemeBackend.elementOpacity)))
        radius: Math.min(ThemeBackend.borderRadius > 0 ? Math.max(ThemeBackend.borderRadius, root.s(18)) : root.s(18), root.s(28))
        // The panel floats with an edge gap, so round every corner.
        topLeftRadius: radius
        bottomLeftRadius: radius
        topRightRadius: radius
        bottomRightRadius: radius
        clip: !root.editMode
        border.width: root.isBrutal ? ThemeBackend.brutalBorderWidth : 0
        border.color: ThemeBackend.brutalInk

        // Neo-brutal hard offset shadow (brutal only)
        layer.enabled: root.isBrutal && (root.visible || root.introContent > 0.001)
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: ThemeBackend.brutalInk
            shadowOpacity: 1.0
            shadowBlur: 0.0
            shadowVerticalOffset: root.s(4)
            shadowHorizontalOffset: root.s(4)
        }

        opacity: Math.max(0.0, Math.min(1.0, root.introContent))
        scale: root.panelScale
        transformOrigin: root.isLeftAnchored ? Item.Left : Item.Right

        WallpaperBlur {
            id: panelBlur
            z: -1
            anchors.fill: parent
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
        }

        Loader {
            z: 0
            anchors.fill: parent
            active: (root.visible || root.introContent > 0.001) && Festive.onFor("syspanel")
            sourceComponent: Component {
                SystemPanelChristmasUnder {
                    panel: root
                    sidebar: sidebarPanel
                }
            }
        }
        transform: Translate {
            x: root.panelTranslateX
            y: root.panelTranslateY
        }

        Item {
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(8)

                // 1. Profile Banner Header (Avatar, Username, Uptime, Edit/Settings/Power/Media)
                SystemPanelProfileHeader {
                    id: profileHeader
                    panel: root
                }

                // 2. Top Controls Grid: 2-Column Bento (Left: Sliders + Buttons, Right: Song + Buttons) or Stacked
                Item {
                    id: topControlsBox
                    Layout.fillWidth: true

                    readonly property bool bento: root.layoutMode === "bento"
                    readonly property real gap: root.s(8)
                    readonly property bool hasLeft: root.showSliders || root.showQuickActions
                    readonly property bool hasRight: mediaBox.cardExpanded || extraButtonsBox.visible
                    readonly property bool bothCols: bento && hasLeft && hasRight
                    readonly property real colW: bothCols ? Math.floor((width - gap) / 2) : width
                    readonly property real leftH: hasLeft ? primaryControlsCol.implicitHeight : 0
                    readonly property real rightH: hasRight ? secondaryControlsCol.implicitHeight : 0
                    readonly property real bentoH: Math.max(leftH, rightH)

                    visible: hasLeft || hasRight
                    implicitHeight: bothCols ? bentoH : ((hasLeft && hasRight) ? (leftH + gap + rightH) : Math.max(leftH, rightH))
                    Layout.preferredHeight: implicitHeight
                    Layout.minimumHeight: implicitHeight
                    Layout.maximumHeight: implicitHeight

                    ColumnLayout {
                        id: primaryControlsCol
                        x: (topControlsBox.bothCols && root.bentoFlipped) ? (topControlsBox.colW + topControlsBox.gap) : 0
                        y: 0
                        width: topControlsBox.colW
                        spacing: root.s(8)
                        visible: root.showSliders || root.showQuickActions

                        SystemPanelSliders {
                            id: slidersBox
                            panel: root
                            visible: root.showSliders
                        }

                        SystemPanelQuickActions {
                            id: quickActionsBox
                            panel: root
                            visible: root.showQuickActions
                        }
                    }

                    ColumnLayout {
                        id: secondaryControlsCol
                        x: (topControlsBox.bothCols && !root.bentoFlipped) ? (topControlsBox.colW + topControlsBox.gap) : 0
                        y: topControlsBox.bothCols ? 0 : (topControlsBox.hasLeft ? (topControlsBox.leftH + topControlsBox.gap) : 0)
                        width: topControlsBox.colW
                        height: topControlsBox.bothCols ? topControlsBox.bentoH : implicitHeight
                        spacing: root.s(8)
                        visible: topControlsBox.hasRight

                        SystemPanelMedia {
                            id: mediaBox
                            panel: root
                        }

                        SystemPanelQuickGridCard {
                            id: extraButtonsBox
                            controller: quickActionsBox
                            panel: root
                            itemsModel: quickActionsBox.secondaryDisplayList
                            gridColumns: 4
                            tileHeight: 34
                            visible: root.layoutMode === "bento" && root.showExtraButtons && quickActionsBox.secondaryDisplayList.length > 0
                        }
                    }
                }

                // 3. Notification Center with bottom footer (Bell, Count, Trash)
                NotificationBox {
                    id: notifsBox
                    visible: root.showNotifs
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.s(100)
                    cornerRadius: root.boxRadius
                    cardRadius: root.cardRadius
                    baseColor: root.isBrutal ? ThemeBackend.brutalCreamAlt : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.06))
                    rootContext: root
                    footerLayout: true
                    contentMargins: root.s(10)
                    opacity: root.introNotifs
                    transform: Translate { x: (root.isLeftAnchored ? -root.rowSlideDistance : root.rowSlideDistance) * (1.0 - root.introNotifs) }
                }

                // 4. Collapsible Bottom Widget Dock (Date • Battery • Tasks / Calendar, To Do, Power, SysMon)
                SystemPanelBottomWidgets {
                    id: bottomWidgets
                    visible: root.showBottomWidgets
                    panel: root
                }
            }

            // Floating Edit Mode Popup pinned to the inner edge (toward screen center)
            SystemPanelEditBar {
                id: editBar
                panel: root
                quickController: quickActionsBox
                z: 90
            }

            // Inline Overlay Dialogs (Wi-Fi, Bluetooth, Audio Mixer, Night Light, Power)
            SystemPanelDialogs {
                id: dialogsOverlay
                panel: root
            }
        }

        Loader {
            z: 200
            anchors.fill: parent
            active: (root.visible || root.introContent > 0.001) && Festive.onFor("syspanel")
            sourceComponent: Component {
                SystemPanelChristmasOver {
                    panel: root
                    sidebar: sidebarPanel
                }
            }
        }
    }
}
