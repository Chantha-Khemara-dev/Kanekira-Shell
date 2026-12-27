import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../reusables"
import "../"
import "../volume"

PanelWindow {
    id: osdWindow

    screen: OsdController.screen

    WlrLayershell.namespace: "osd"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region {
        item: (osdWindow.isVisible || osdContainer.animProgress > 0.001) ? osdContainer : null
    }

    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !osdWindow.brutalUi && osdContainer.opacity > 0.05 && osdBox.width > 0 && osdBox.height > 0
    property Region nativeBlurRegion: Region {
        item: osdWindow.nativeBlurActive ? osdBox : null
        radius: osdWindow.cornerRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && osdWindow.nativeBlurActive) ? osdWindow.nativeBlurRegion : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    function osdAccent(c, lightFactor) {
        if (!ThemeBackend.isLight) return Qt.lighter(c, lightFactor);
        return ThemeBackend.luma(c) > 0.45 ? Qt.darker(c, 2.2) : c;
    }

    readonly property bool brutalUi: ThemeBackend.brutalUi
    readonly property color briColor: osdAccent(ThemeBackend.mauve, 1.1)
    readonly property color volColor: osdAccent(ThemeBackend.sapphire, 1.5)
    readonly property color micColor: osdAccent(ThemeBackend.mauve, 1.3)
    readonly property color capsColor: osdAccent(ThemeBackend.peach, 1.2)
    readonly property color numColor: osdAccent(ThemeBackend.sapphire, 1.4)
    readonly property color airColor: osdAccent(ThemeBackend.red, 1.2)
    readonly property color kbColor: osdAccent(ThemeBackend.teal, 1.25)

    property string kind: OsdController.kind
    property int briVal: OsdController.briVal
    property string stateVal: OsdController.stateVal

    readonly property bool isToggleKind: kind === "capslock" || kind === "numlock" || kind === "airplane" || kind === "kb"
    readonly property bool isToggleActive: kind === "kb" || stateVal === "on" || stateVal === "true" || stateVal === "1"

    readonly property bool isToggleAllowed: {
        if (!isToggleKind) return true;
        if (isVerticalLayout) return false;
        if (kind === "capslock") return showCapsLock;
        if (kind === "numlock") return showNumLock;
        if (kind === "airplane") return showAirplane;
        return true;
    }

    property bool pillOsdEnabled: true
    FileView {
        id: osdPillConfigFile
        path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/serpantinum/win11-config.json"
        watchChanges: true
        onLoaded: {
            try {
                const d = JSON.parse(osdPillConfigFile.text() || "{}");
                osdWindow.pillOsdEnabled = d?.material?.bar?.pill?.osd !== false;
            } catch (e) {}
        }
        onFileChanged: osdPillConfigFile.reload()
    }

    readonly property bool pillHandlesOsd: typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar && Config.rawSettings.bar.engine === "iris" && Config.rawSettings.bar.enabled !== false && osdWindow.pillOsdEnabled
    property bool isVisible: OsdController.isVisible && isToggleAllowed && !pillHandlesOsd

    readonly property color toggleActiveColor: {
        if (kind === "capslock") return capsColor;
        if (kind === "numlock") return numColor;
        if (kind === "airplane") return airColor;
        if (kind === "kb") return kbColor;
        return ThemeBackend.mauve;
    }

    readonly property string toggleTitle: {
        if (kind === "capslock") return "Caps Lock";
        if (kind === "numlock") return "Num Lock";
        if (kind === "airplane") return "Airplane Mode";
        if (kind === "kb") return "Keyboard Layout";
        return "";
    }

    readonly property string toggleStatus: kind === "kb" ? stateVal : (isToggleActive ? "ON" : "OFF")

    readonly property PwNode activeSink: Audio.defaultSink || (Audio.outputs && Audio.outputs.length > 0 ? Audio.outputs[0] : null)
    readonly property int volVal: activeSink && activeSink.audio ? Math.round(activeSink.audio.volume * 100) : 0
    readonly property bool isMuted: activeSink && activeSink.audio ? activeSink.audio.muted : false

    readonly property PwNode activeSource: Audio.defaultSource || (Audio.inputs && Audio.inputs.length > 0 ? Audio.inputs[0] : null)
    readonly property int micVal: activeSource && activeSource.audio ? Math.round(activeSource.audio.volume * 100) : 0
    readonly property bool isMicMuted: activeSource && activeSource.audio ? activeSource.audio.muted : false

    readonly property bool isMutedState: {
        if (kind === "volume") return isMuted;
        if (kind === "mic") return isMicMuted;
        return false;
    }

    readonly property int currentVal: {
        if (kind === "volume") return volVal;
        if (kind === "mic") return micVal;
        return briVal;
    }

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() {
            OsdController.hide();
            osdWindow.configRevision++;
        }
    }

    property var defaultOsdSettings: ({
        "horizontalPosition": 50,
        "verticalPosition": 90,
        "orientation": "horizontal",
        "style": "compact",
        "showCapsLock": true,
        "showNumLock": true,
        "showAirplane": true,
        "attachToBar": true
    })

    property var osdSettings: {
        let dummy = configRevision;
        let s = (typeof Config !== "undefined" && Config.rawSettings) ? Config.rawSettings["osd"] : undefined;
        if (s !== undefined && s !== null) return s;
        if (typeof Config !== "undefined" && typeof Config.getSetting === "function") {
            return Config.getSetting("osd", defaultOsdSettings);
        }
        return defaultOsdSettings;
    }

    readonly property string orientation: osdSettings.orientation !== undefined ? osdSettings.orientation : "horizontal"
    readonly property string osdStyle: osdSettings.style !== undefined ? osdSettings.style : "compact"
    readonly property bool isCompactStyle: osdStyle === "compact"
    readonly property bool isMinimalStyle: osdStyle === "minimal"
    readonly property bool isSleekStyle: isCompactStyle || isMinimalStyle
    readonly property bool isVertical: orientation === "vertical"
    readonly property bool attachToBar: osdSettings.attachToBar !== undefined ? osdSettings.attachToBar : true
    readonly property real horizontalPosition: osdSettings.horizontalPosition !== undefined ? osdSettings.horizontalPosition : 50
    readonly property real verticalPosition: osdSettings.verticalPosition !== undefined ? osdSettings.verticalPosition : 90
    readonly property bool showCapsLock: osdSettings.showCapsLock !== undefined ? osdSettings.showCapsLock : true
    readonly property bool showNumLock: osdSettings.showNumLock !== undefined ? osdSettings.showNumLock : true
    readonly property bool showAirplane: osdSettings.showAirplane !== undefined ? osdSettings.showAirplane : true

    property bool _initDone: false
    Component.onCompleted: {
        _initDone = true;
        syncBarOverlay(isVisible);
    }
    Component.onDestruction: syncBarOverlay(false)

    function syncBarOverlay(open) {
        if (typeof ShellSurfaces === "undefined") return;
        let screenName = osdWindow.screen ? osdWindow.screen.name : "";
        if (screenName.length > 0) ShellSurfaces.setOverlayOpen("osd", screenName, open);
    }

    onIsVisibleChanged: syncBarOverlay(isVisible)

    onAttachToBarChanged: { if (_initDone) OsdController.hide(); }

    property var barConfig: {
        let dummy = configRevision;
        if (typeof Config !== "undefined") {
            if (Config.rawSettings && Config.rawSettings.bar) return Config.rawSettings.bar;
            if (typeof Config.getSetting === "function") return Config.getSetting("bar", null);
        }
        return null;
    }

    property bool barAutohide: (barConfig && barConfig.autohide !== undefined) ? Boolean(barConfig.autohide) : false

    onBarAutohideChanged: {
        if (_initDone) OsdController.hide();
    }

    property string barStyle: {
        if (!barConfig) return "modular";
        let s = barConfig.style;
        if (typeof s === "string") return s;
        if (s && typeof s === "object") {
            if (s.fill || s.mode === "fill") return "fill";
            if (s.solid || s.mode === "solid") return "solid";
        }
        return "modular";
    }

    onBarStyleChanged: {
        if (_initDone) OsdController.hide();
    }

    property string barPosition: {
        if (!barConfig) return "top";
        return barConfig.position || "top";
    }

    property bool isFullscreen: OsdController.isFullscreen
    readonly property var barWin: (osdWindow.screen && typeof ShellSurfaces !== "undefined" && ShellSurfaces.bars)
        ? (ShellSurfaces.bars[osdWindow.screen.name] ?? null) : null
    readonly property bool isBarEffectivelyHidden: isFullscreen || (barAutohide && !(barWin && barWin.isRevealed))
    property bool isSideBar: barPosition === "left" || barPosition === "right"
    property bool isRightBar: barPosition === "right"
    property bool isBottomBar: barPosition === "bottom"
    property bool isFill: barStyle === "fill"
    property bool isSolid: barStyle === "solid" || barStyle === "fill"
    readonly property bool isAttached: attachToBar && isSolid && !isBarEffectivelyHidden && (!isSideBar || !isToggleKind) && (isSideBar ? isVertical : !isVertical)
    readonly property bool isVerticalLayout: isAttached ? isSideBar : isVertical

    property real barHeight: {
        return (barConfig && barConfig.height) ? s(barConfig.height) : s(40);
    }

    property real cornerRadius: (isSleekStyle && !isAttached) ? (osdThickness / 2) : (ThemeBackend.borderRadius || s(12))
    property real menuMargin: isAttached ? 0 : s(20)

    readonly property real osdThickness: isMinimalStyle ? s(32) : (isCompactStyle ? s(40) : s(58))
    readonly property real osdLength: isMinimalStyle ? s(184) : (isCompactStyle ? s(208) : s(296))
    readonly property real sideSlotWidth: isMinimalStyle ? s(34) : (isCompactStyle ? s(40) : s(58))
    property real osdWidth: isVerticalLayout ? osdThickness : osdLength
    property real osdHeight: isVerticalLayout ? osdLength : osdThickness
    property real collapsedWidth: osdThickness

    visible: isVisible || osdContainer.animProgress > 0.001

    property real clampedX: {
        if (isAttached) {
            if (isSideBar) {
                if (isRightBar) {
                    return osdWindow.width - barHeight - osdWidth;
                } else {
                    return barHeight;
                }
            } else {
                return (osdWindow.width - osdWidth) / 2;
            }
        } else {
            return (osdWindow.width - osdWidth) * (horizontalPosition / 100.0);
        }
    }

    property real clampedY: {
        if (isAttached) {
            if (isSideBar) {
                return (osdWindow.height - osdHeight) / 2;
            } else {
                if (isBottomBar) {
                    return osdWindow.height - barHeight - osdHeight;
                } else {
                    return barHeight;
                }
            }
        } else {
            return (osdWindow.height - osdHeight) * (verticalPosition / 100.0);
        }
    }

    Timer {
        id: cmdThrottle
        interval: 50
        property int targetPct: -1
        onTriggered: {
            if (targetPct >= 0) {
                if (targetPct > 0 && osdWindow.isMuted) {
                    if (osdWindow.activeSink && osdWindow.activeSink.audio && osdWindow.activeSink.audio.muted) {
                        Audio.toggleMute(osdWindow.activeSink);
                    }
                }
                if (osdWindow.activeSink) {
                    Audio.setVolume(osdWindow.activeSink, targetPct);
                }
                targetPct = -1;
            }
        }
    }

    Timer {
        id: micThrottle
        interval: 50
        property int targetPct: -1
        onTriggered: {
            if (targetPct >= 0) {
                if (targetPct > 0 && osdWindow.isMicMuted) {
                    if (osdWindow.activeSource && osdWindow.activeSource.audio && osdWindow.activeSource.audio.muted) {
                        Audio.toggleMute(osdWindow.activeSource);
                    }
                }
                if (osdWindow.activeSource) {
                    Audio.setVolume(osdWindow.activeSource, targetPct);
                }
                targetPct = -1;
            }
        }
    }

    Timer {
        id: briCmdThrottle
        interval: 120
        property int targetPct: -1
        onTriggered: {
            if (targetPct >= 0) {
                Quickshell.execDetached(["serpantinum-core", "brightness", "set", targetPct.toString()]);
                targetPct = -1;
            }
        }
    }

    AttachedSurface {
        kind: "osd"
        visible: osdContainer.opacity > 0.001 && osdContainer.width > 0 && osdContainer.height > 0
        opacity: osdContainer.opacity
        rects: [{ x: osdContainer.x, y: osdContainer.y, w: osdContainer.width, h: osdContainer.height, r: [osdBox.topLeftRadius, osdBox.topRightRadius, osdBox.bottomRightRadius, osdBox.bottomLeftRadius] }]
        filletRadius: (osdWindow.isAttached && osdContainer.dynamicCornerRadius > 0.5) ? osdContainer.dynamicCornerRadius : 0
        attachTo: osdWindow.isAttached ? ["bar"] : []
        publishShape: osdWindow.isAttached
    }

    Item {
        id: osdContainer

        property real animProgress: osdWindow.isVisible ? 1.0 : 0.0
        Behavior on animProgress {
            NumberAnimation {
                duration: osdWindow.isVisible ? 450 : 300
                easing.type: osdWindow.isVisible ? Easing.OutQuint : Easing.InCubic
            }
        }

        property real dynamicCornerRadius: osdWindow.isAttached ? Math.max(0, Math.min(osdWindow.cornerRadius, (osdWindow.isSideBar ? width : height))) : 0

        x: {
            if (osdWindow.isAttached) {
                if (osdWindow.isSideBar && osdWindow.isRightBar) {
                    return (osdWindow.clampedX + osdWindow.osdWidth) - width;
                }
                return osdWindow.clampedX;
            }
            return (osdWindow.width - width) * (osdWindow.horizontalPosition / 100.0);
        }
        y: {
            if (osdWindow.isAttached) {
                if (!osdWindow.isSideBar && osdWindow.isBottomBar) {
                    return (osdWindow.clampedY + osdWindow.osdHeight) - height;
                }
                return osdWindow.clampedY;
            }
            return (osdWindow.height - height) * (osdWindow.verticalPosition / 100.0);
        }
        width: {
            if (osdWindow.isAttached) {
                if (osdWindow.isSideBar) {
                    return osdWindow.osdWidth * animProgress;
                }
                return osdWindow.osdWidth;
            }
            if (osdWindow.isVerticalLayout) {
                return osdWindow.osdWidth;
            }
            return osdWindow.collapsedWidth + (osdWindow.osdWidth - osdWindow.collapsedWidth) * animProgress;
        }
        height: {
            if (osdWindow.isAttached) {
                if (!osdWindow.isSideBar) {
                    return osdWindow.osdHeight * animProgress;
                }
                return osdWindow.osdHeight;
            }
            if (osdWindow.isVerticalLayout) {
                return osdWindow.collapsedWidth + (osdWindow.osdHeight - osdWindow.collapsedWidth) * animProgress;
            }
            return osdWindow.osdHeight;
        }
        opacity: osdWindow.isAttached ? ((osdWindow.isVisible || animProgress > 0.001) ? 1.0 : 0.0) : Math.max(0.0, Math.min(1.0, animProgress * 1.5))

        transformOrigin: {
            if (osdWindow.isAttached) {
                if (osdWindow.isSideBar) {
                    return osdWindow.isRightBar ? Item.Right : Item.Left;
                }
                return osdWindow.isBottomBar ? Item.Bottom : Item.Top;
            }
            return Item.Center;
        }

        Rectangle {
            id: osdBox
            anchors.fill: parent
            color: "transparent"
            radius: osdWindow.cornerRadius
            readonly property bool flatTop: osdWindow.isAttached && !osdWindow.isSideBar && !osdWindow.isBottomBar
            readonly property bool flatBottom: osdWindow.isAttached && !osdWindow.isSideBar && osdWindow.isBottomBar
            readonly property bool flatLeft: osdWindow.isAttached && osdWindow.isSideBar && !osdWindow.isRightBar
            readonly property bool flatRight: osdWindow.isAttached && osdWindow.isSideBar && osdWindow.isRightBar
            topLeftRadius: (flatTop || flatLeft) ? 0 : osdWindow.cornerRadius
            topRightRadius: (flatTop || flatRight) ? 0 : osdWindow.cornerRadius
            bottomLeftRadius: (flatBottom || flatLeft) ? 0 : osdWindow.cornerRadius
            bottomRightRadius: (flatBottom || flatRight) ? 0 : osdWindow.cornerRadius
            clip: true

            Loader {
                id: osdChristmasUnderLoader
                anchors.fill: parent
                z: 0
                active: Festive.onFor("osd")
                sourceComponent: Component {
                    OsdChristmasUnder {
                        host: osdWindow
                        boxRadius: osdBox.radius
                        running: Festive.onFor("osd") && osdWindow.visible
                    }
                }
            }

            HoverHandler {
                id: osdHoverHandler
                onHoveredChanged: {
                    OsdController.isHovered = hovered;
                    if (hovered) {
                        OsdController.cancelHide();
                    } else {
                        OsdController.requestHide();
                    }
                }
            }

            ColumnLayout {
                visible: osdWindow.isVerticalLayout
                anchors.fill: parent
                anchors.topMargin: osdWindow.isSleekStyle ? osdWindow.s(8) : osdWindow.s(14)
                anchors.bottomMargin: osdWindow.isSleekStyle ? osdWindow.s(8) : osdWindow.s(14)
                anchors.leftMargin: osdWindow.isSleekStyle ? osdWindow.s(4) : osdWindow.s(10)
                anchors.rightMargin: osdWindow.isSleekStyle ? osdWindow.s(4) : osdWindow.s(10)
                spacing: osdWindow.isSleekStyle ? osdWindow.s(6) : osdWindow.s(10)

                IconButton {
                    Layout.alignment: Qt.AlignHCenter
                    size: osdWindow.isMinimalStyle ? osdWindow.s(20) : (osdWindow.isCompactStyle ? osdWindow.s(24) : osdWindow.s(26))
                    cornerRadius: osdWindow.isSleekStyle ? size / 2 : osdWindow.s(8)
                    buttonIcon: {
                        if (osdWindow.kind === "volume") {
                            return osdWindow.isMuted || osdWindow.volVal === 0 ? "󰖁" : (osdWindow.volVal > 50 ? "󰕾" : "󰖀");
                        } else if (osdWindow.kind === "mic") {
                            return osdWindow.isMicMuted || osdWindow.micVal === 0 ? "󰍭" : "󰍬";
                        } else if (osdWindow.kind === "capslock") {
                            return "󰬈";
                        } else if (osdWindow.kind === "numlock") {
                            return "󰎠";
                        } else if (osdWindow.kind === "airplane") {
                            return "󰀝";
                        } else if (osdWindow.kind === "kb") {
                            return "󰌌";
                        } else {
                            return osdWindow.briVal > 66 ? "󰃠" : (osdWindow.briVal > 33 ? "󰃟" : "󰃞");
                        }
                    }
                    iconFontSize: osdWindow.isMinimalStyle ? osdWindow.s(13) : (osdWindow.isCompactStyle ? osdWindow.s(14) : osdWindow.s(15))
                    accentColor: osdWindow.isSleekStyle ? "transparent" : ThemeBackend.surface1
                    textColor: {
                        if (isHoveredOrHighlighted) return ThemeBackend.text;
                        if (osdWindow.kind === "volume") {
                            return osdWindow.isMuted ? ThemeBackend.overlay0 : osdWindow.volColor;
                        } else if (osdWindow.kind === "mic") {
                            return osdWindow.isMicMuted ? ThemeBackend.overlay0 : osdWindow.micColor;
                        } else if (osdWindow.isToggleKind) {
                            return osdWindow.isToggleActive ? osdWindow.toggleActiveColor : ThemeBackend.overlay0;
                        } else {
                            return osdWindow.briColor;
                        }
                    }
                    onClicked: {
                        OsdController.restartTimer();
                        if (osdWindow.kind === "volume") {
                            if (osdWindow.activeSink) {
                                Audio.toggleMute(osdWindow.activeSink);
                            }
                        } else if (osdWindow.kind === "mic") {
                            if (osdWindow.activeSource) {
                                Audio.toggleMute(osdWindow.activeSource);
                            }
                        } else if (osdWindow.kind === "airplane") {
                            if (osdWindow.isToggleActive) {
                                Networking.wifiEnabled = true;
                                if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = true;
                            } else {
                                Networking.wifiEnabled = false;
                                if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = false;
                            }
                        } else if (osdWindow.kind === "brightness") {
                            briCmdThrottle.stop();
                            briCmdThrottle.targetPct = -1;
                            let target = osdWindow.briVal > 0 ? 0 : 100;
                            OsdController.briVal = target;
                            Quickshell.execDetached(["serpantinum-core", "brightness", "set", target.toString()]);
                        }
                    }
                }

                Rectangle {
                    visible: osdWindow.isToggleKind
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: osdWindow.s(28)
                    Layout.preferredHeight: osdWindow.s(22)
                    radius: osdWindow.s(6)
                    border.width: osdWindow.brutalUi ? ThemeBackend.brutalBorderWidth : 0
                    border.color: ThemeBackend.brutalInk
                    color: osdWindow.brutalUi ? (osdWindow.isToggleActive ? Qt.rgba(osdWindow.toggleActiveColor.r, osdWindow.toggleActiveColor.g, osdWindow.toggleActiveColor.b, 0.45) : ThemeBackend.brutalCreamAlt) : (osdWindow.isToggleActive ? Qt.rgba(osdWindow.toggleActiveColor.r, osdWindow.toggleActiveColor.g, osdWindow.toggleActiveColor.b, 0.2) : ThemeBackend.surface1)

                    Text {
                        anchors.centerIn: parent
                        text: osdWindow.toggleStatus
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: osdWindow.s(10)
                        font.bold: true
                        color: osdWindow.brutalUi ? ThemeBackend.brutalInk : (osdWindow.isToggleActive ? osdWindow.toggleActiveColor : ThemeBackend.overlay0)
                    }
                }

                Draggable {
                    id: verticalSlider
                    visible: !osdWindow.isToggleKind
                    vertical: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: osdWindow.isMinimalStyle ? osdWindow.s(4) : (osdWindow.isCompactStyle ? osdWindow.s(6) : osdWindow.s(16))
                    Layout.alignment: Qt.AlignHCenter
                    from: 0.0
                    to: 100.0
                    value: osdWindow.currentVal
                    backgroundColor: ThemeBackend.surface1

                    readonly property color activeColor: {
                        if (osdWindow.kind === "volume") {
                            return osdWindow.isMuted ? ThemeBackend.surface2 : osdWindow.volColor;
                        } else if (osdWindow.kind === "mic") {
                            return osdWindow.isMicMuted ? ThemeBackend.surface2 : osdWindow.micColor;
                        } else {
                            return osdWindow.briColor;
                        }
                    }

                    accentColor: activeColor
                    gradColor1: activeColor
                    gradColor2: ThemeBackend.stepSurface(activeColor, 1.05)
                    gradColor3: ThemeBackend.stepSurface(activeColor, 1.10)
                    cornerRadius: osdWindow.isMinimalStyle ? osdWindow.s(2) : (osdWindow.isCompactStyle ? osdWindow.s(3) : osdWindow.s(5))
                    handleSize: osdWindow.isMinimalStyle ? osdWindow.s(10) : (osdWindow.isCompactStyle ? osdWindow.s(12) : osdWindow.s(22))
                    showValueBubble: false

                    handleColor: (osdWindow.isMutedState) ? ThemeBackend.overlay0 : ThemeBackend.stepSurface(activeColor, 1.15)
                    handleHoverColor: (osdWindow.isMutedState) ? ThemeBackend.subtext0 : ThemeBackend.stepSurface(activeColor, 1.5)
                    handleDragColor: (osdWindow.isMutedState) ? ThemeBackend.text : ThemeBackend.stepSurface(activeColor, 1.45)
                    handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                    onDragStarted: OsdController.cancelHide()
                    onDragFinished: {
                        OsdController.restartTimer();
                        if (osdWindow.kind === "brightness" && briCmdThrottle.targetPct >= 0) {
                            briCmdThrottle.stop();
                            Quickshell.execDetached(["serpantinum-core", "brightness", "set", briCmdThrottle.targetPct.toString()]);
                            briCmdThrottle.targetPct = -1;
                        }
                    }
                    onMoved: val => {
                        OsdController.restartTimer();
                        let pct = Math.max(0, Math.min(100, Math.round(val)));
                        if (osdWindow.kind === "brightness") {
                            OsdController.briVal = pct;
                            briCmdThrottle.targetPct = pct;
                            if (!briCmdThrottle.running) briCmdThrottle.start();
                        } else if (osdWindow.kind === "volume") {
                            cmdThrottle.targetPct = pct;
                            if (!cmdThrottle.running) cmdThrottle.start();
                        } else if (osdWindow.kind === "mic") {
                            micThrottle.targetPct = pct;
                            if (!micThrottle.running) micThrottle.start();
                        }
                    }
                }

                Item {
                    id: verticalValueContainer
                    visible: !osdWindow.isToggleKind
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: osdWindow.isSleekStyle ? osdWindow.s(24) : osdWindow.s(26)
                    Layout.preferredHeight: osdWindow.isSleekStyle ? osdWindow.s(20) : osdWindow.s(26)

                    Text {
                        anchors.centerIn: parent
                        text: Math.round(verticalSlider.effectiveValue).toString()
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: osdWindow.isMinimalStyle ? osdWindow.s(10) : (osdWindow.isCompactStyle ? osdWindow.s(11) : osdWindow.s(13))
                        font.bold: true
                        color: osdWindow.brutalUi ? ThemeBackend.brutalInkSub : (osdWindow.isMutedState ? ThemeBackend.overlay0 : ThemeBackend.text)
                    }
                }
            }

            Item {
                visible: !osdWindow.isVerticalLayout
                anchors.fill: parent

                Item {
                    width: osdWindow.sideSlotWidth
                    height: parent.height
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter

                    IconButton {
                        anchors.centerIn: parent
                        size: osdWindow.isMinimalStyle ? osdWindow.s(22) : (osdWindow.isCompactStyle ? osdWindow.s(26) : osdWindow.s(30))
                        cornerRadius: osdWindow.isSleekStyle ? size / 2 : osdWindow.s(8)
                        buttonIcon: {
                            if (osdWindow.kind === "volume") {
                                return osdWindow.isMuted || osdWindow.volVal === 0 ? "󰖁" : (osdWindow.volVal > 50 ? "󰕾" : "󰖀");
                            } else if (osdWindow.kind === "mic") {
                                return osdWindow.isMicMuted || osdWindow.micVal === 0 ? "󰍭" : "󰍬";
                            } else if (osdWindow.kind === "capslock") {
                                return "󰬈";
                            } else if (osdWindow.kind === "numlock") {
                                return "󰎠";
                            } else if (osdWindow.kind === "airplane") {
                                return "󰀝";
                            } else if (osdWindow.kind === "kb") {
                                return "󰌌";
                            } else {
                                return osdWindow.briVal > 66 ? "󰃠" : (osdWindow.briVal > 33 ? "󰃟" : "󰃞");
                            }
                        }
                        iconFontSize: osdWindow.isMinimalStyle ? osdWindow.s(13) : (osdWindow.isCompactStyle ? osdWindow.s(14) : osdWindow.s(15))
                        accentColor: osdWindow.isSleekStyle ? "transparent" : ThemeBackend.surface1
                        textColor: {
                            if (isHoveredOrHighlighted) return ThemeBackend.text;
                            if (osdWindow.kind === "volume") {
                                return osdWindow.isMuted ? ThemeBackend.overlay0 : osdWindow.volColor;
                            } else if (osdWindow.kind === "mic") {
                                return osdWindow.isMicMuted ? ThemeBackend.overlay0 : osdWindow.micColor;
                            } else if (osdWindow.isToggleKind) {
                                return osdWindow.isToggleActive ? osdWindow.toggleActiveColor : ThemeBackend.overlay0;
                            } else {
                                return osdWindow.briColor;
                            }
                        }
                        onClicked: {
                            OsdController.restartTimer();
                            if (osdWindow.kind === "volume") {
                                if (osdWindow.activeSink) {
                                    Audio.toggleMute(osdWindow.activeSink);
                                }
                            } else if (osdWindow.kind === "mic") {
                                if (osdWindow.activeSource) {
                                    Audio.toggleMute(osdWindow.activeSource);
                                }
                            } else if (osdWindow.kind === "airplane") {
                                if (osdWindow.isToggleActive) {
                                    Networking.wifiEnabled = true;
                                    if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = true;
                                } else {
                                    Networking.wifiEnabled = false;
                                    if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = false;
                                }
                            } else if (osdWindow.kind === "brightness") {
                                briCmdThrottle.stop();
                                briCmdThrottle.targetPct = -1;
                                let target = osdWindow.briVal > 0 ? 0 : 100;
                                OsdController.briVal = target;
                                Quickshell.execDetached(["serpantinum-core", "brightness", "set", target.toString()]);
                            }
                        }
                    }
                }

                RowLayout {
                    visible: osdWindow.isToggleKind
                    anchors.left: parent.left
                    anchors.leftMargin: osdWindow.sideSlotWidth
                    anchors.right: parent.right
                    anchors.rightMargin: osdWindow.isSleekStyle ? osdWindow.s(10) : osdWindow.s(16)
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.max(0.0, Math.min(1.0, (osdContainer.animProgress - 0.2) / 0.8))
                    spacing: osdWindow.s(8)

                    Text {
                        Layout.fillWidth: true
                        text: osdWindow.toggleTitle
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: osdWindow.isMinimalStyle ? osdWindow.s(11) : (osdWindow.isCompactStyle ? osdWindow.s(12) : osdWindow.s(14))
                        font.bold: true
                        color: osdWindow.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.text
                        elide: Text.ElideRight
                    }

                    ClickButton {
                        id: toggleBtn
                        Layout.alignment: Qt.AlignVCenter
                        Layout.preferredHeight: osdWindow.s(24)
                        Layout.preferredWidth: implicitWidth
                        height: osdWindow.s(24)
                        cornerRadius: osdWindow.s(6)
                        horizontalPadding: osdWindow.s(10)
                        buttonText: osdWindow.toggleStatus
                        textFontSize: osdWindow.s(11)
                        accentColor: osdWindow.isToggleActive ? osdWindow.toggleActiveColor : ThemeBackend.surface1
                        textColor: osdWindow.isToggleActive ? ThemeBackend.onColor(accentColor) : ThemeBackend.subtext0

                        onClicked: {
                            OsdController.restartTimer();
                            if (osdWindow.kind === "airplane") {
                                if (osdWindow.isToggleActive) {
                                    Networking.wifiEnabled = true;
                                    if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = true;
                                } else {
                                    Networking.wifiEnabled = false;
                                    if (Bluetooth.defaultAdapter) Bluetooth.defaultAdapter.enabled = false;
                                }
                            }
                        }
                    }
                }

                Draggable {
                    id: horizontalSlider
                    width: Math.max(0, osdContainer.width - osdWindow.sideSlotWidth * 2)
                    height: osdWindow.isMinimalStyle ? osdWindow.s(4) : (osdWindow.isCompactStyle ? osdWindow.s(6) : osdWindow.s(18))
                    anchors.left: parent.left
                    anchors.leftMargin: osdWindow.sideSlotWidth
                    anchors.right: parent.right
                    anchors.rightMargin: osdWindow.sideSlotWidth
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.max(0.0, Math.min(1.0, (osdContainer.animProgress - 0.2) / 0.8))
                    visible: !osdWindow.isToggleKind && opacity > 0.01
                    showValueBubble: false

                    from: 0.0
                    to: 100.0
                    value: osdWindow.currentVal
                    backgroundColor: ThemeBackend.surface1

                    readonly property color activeColor: {
                        if (osdWindow.kind === "volume") {
                            return osdWindow.isMuted ? ThemeBackend.surface2 : osdWindow.volColor;
                        } else if (osdWindow.kind === "mic") {
                            return osdWindow.isMicMuted ? ThemeBackend.surface2 : osdWindow.micColor;
                        } else {
                            return osdWindow.briColor;
                        }
                    }

                    accentColor: activeColor
                    gradColor1: activeColor
                    gradColor2: ThemeBackend.stepSurface(activeColor, 1.05)
                    gradColor3: ThemeBackend.stepSurface(activeColor, 1.10)
                    cornerRadius: osdWindow.isMinimalStyle ? osdWindow.s(2) : (osdWindow.isCompactStyle ? osdWindow.s(3) : osdWindow.s(5))
                    handleSize: osdWindow.isMinimalStyle ? osdWindow.s(10) : (osdWindow.isCompactStyle ? osdWindow.s(12) : osdWindow.s(22))

                    handleColor: (osdWindow.isMutedState) ? ThemeBackend.overlay0 : ThemeBackend.stepSurface(activeColor, 1.15)
                    handleHoverColor: (osdWindow.isMutedState) ? ThemeBackend.subtext0 : ThemeBackend.stepSurface(activeColor, 1.5)
                    handleDragColor: (osdWindow.isMutedState) ? ThemeBackend.text : ThemeBackend.stepSurface(activeColor, 1.45)
                    handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                    onDragStarted: OsdController.cancelHide()
                    onDragFinished: {
                        OsdController.restartTimer();
                        if (osdWindow.kind === "brightness" && briCmdThrottle.targetPct >= 0) {
                            briCmdThrottle.stop();
                            Quickshell.execDetached(["serpantinum-core", "brightness", "set", briCmdThrottle.targetPct.toString()]);
                            briCmdThrottle.targetPct = -1;
                        }
                    }
                    onMoved: val => {
                        OsdController.restartTimer();
                        let pct = Math.max(0, Math.min(100, Math.round(val)));
                        if (osdWindow.kind === "brightness") {
                            OsdController.briVal = pct;
                            briCmdThrottle.targetPct = pct;
                            if (!briCmdThrottle.running) briCmdThrottle.start();
                        } else if (osdWindow.kind === "volume") {
                            cmdThrottle.targetPct = pct;
                            if (!cmdThrottle.running) cmdThrottle.start();
                        } else if (osdWindow.kind === "mic") {
                            micThrottle.targetPct = pct;
                            if (!micThrottle.running) micThrottle.start();
                        }
                    }

                    Loader {
                        z: 4
                        anchors.fill: parent
                        active: Festive.onFor("osd")
                        sourceComponent: Component {
                            VolumeSliderChristmasDecor {
                                popup: osdWindow
                                slider: horizontalSlider
                                muted: osdWindow.isMutedState
                                stripeColor: osdWindow.kind === "brightness" ? Festive.gold : Festive.red
                            }
                        }
                    }
                }

                Item {
                    id: horizontalValueContainer
                    width: osdWindow.sideSlotWidth
                    height: parent.height
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.max(0.0, Math.min(1.0, (osdContainer.animProgress - 0.2) / 0.8))
                    visible: !osdWindow.isToggleKind && opacity > 0.01

                    Text {
                        anchors.centerIn: parent
                        text: Math.round(horizontalSlider.effectiveValue).toString()
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: osdWindow.isMinimalStyle ? osdWindow.s(10) : (osdWindow.isCompactStyle ? osdWindow.s(11) : osdWindow.s(13))
                        font.bold: true
                        color: osdWindow.brutalUi ? ThemeBackend.brutalInkSub : (osdWindow.isMutedState ? ThemeBackend.overlay0 : ThemeBackend.text)
                    }
                }
            }
        }

        Loader {
            id: osdChristmasOverLoader
            anchors.fill: parent
            z: 10
            active: Festive.onFor("osd")
            opacity: Math.max(0.0, Math.min(1.0, (osdContainer.animProgress - 0.15) / 0.85))
            visible: opacity > 0.01 && osdContainer.width >= osdWindow.s(50) && osdContainer.height >= osdWindow.s(40)
            sourceComponent: Component {
                OsdChristmasOver {
                    host: osdWindow
                    boxRadius: osdBox.radius
                    running: Festive.onFor("osd") && osdWindow.visible
                }
            }
        }
    }
}
