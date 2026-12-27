import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../reusables"
import "../"

PanelWindow {
    id: airpodsWindow

    screen: AirPodsController.screen || OsdController.screen || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)

    WlrLayershell.namespace: "airpods-popup"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    readonly property bool nativeBlurActive: ThemeBackend.macosBlur && !airpodsWindow.useBrutalShell && airpodsWindow.airpodsPopupStyle !== "solid" && airpodsWindow.airpodsPopupStyle !== "minimal" && cardContainer.opacity > 0.05 && cardContainer.width > 0 && cardContainer.height > 0
    Item {
        id: airpodsBlurTarget
        x: Math.round(cardContainer.x)
        y: Math.round(cardContainer.y + cardSlide.y)
        width: Math.round(cardContainer.width)
        height: Math.round(cardContainer.height)
        enabled: false
    }
    property Region nativeBlurRegion: Region {
        item: airpodsWindow.nativeBlurActive ? airpodsBlurTarget : null
        radius: airpodsWindow.cardRadius
    }
    BackgroundEffect.blurRegion: (ThemeBackend.niriSession && airpodsWindow.nativeBlurActive) ? airpodsWindow.nativeBlurRegion : null

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) {
        return (typeof Scaler !== "undefined") ? Scaler.s(val) : val;
    }

    property int cfgRev: 0
    Connections {
        target: typeof Config !== "undefined" ? Config : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { airpodsWindow.cfgRev++; }
        function onSettingsLoaded() { airpodsWindow.cfgRev++; }
        function onRawSettingsChanged() { airpodsWindow.cfgRev++; }
    }
    readonly property string airpodsPopupStyle: {
        let _ = airpodsWindow.cfgRev;
        if (typeof Config === "undefined" || !Config) return "native";
        let gen = Config.getSetting("general", {}) || {};
        return String(gen.airpodsPopupStyle || "native");
    }
    readonly property bool useBrutalShell: airpodsPopupStyle === "brutal" || (airpodsPopupStyle === "native" && ThemeBackend.brutalUi)

    readonly property bool festive: typeof Festive !== "undefined" && Festive.onFor("airpods")
    readonly property bool brutalUi: ThemeBackend.brutalUi
    readonly property real cardRadius: Math.min(ThemeBackend.borderRadius || s(18), s(22))
    readonly property real cardWidth: s(388)
    readonly property real cardHeight: s(232)
    readonly property bool showPopup: AirPodsController.isVisible
    visible: showPopup || cardContainer.animProgress > 0.005

    mask: Region {
        item: (airpodsWindow.showPopup || cardContainer.animProgress > 0.005) ? cardContainer : null
    }

    readonly property int leftBat: AirPodsController.leftBattery
    readonly property int rightBat: AirPodsController.rightBattery
    readonly property int caseBat: AirPodsController.caseBattery
    readonly property bool splitBuds: leftBat >= 0 && rightBat >= 0 && Math.abs(leftBat - rightBat) > 5
    readonly property int combinedBudBat: {
        if (leftBat >= 0 && rightBat >= 0) return Math.min(leftBat, rightBat);
        if (leftBat >= 0) return leftBat;
        if (rightBat >= 0) return rightBat;
        return -1;
    }
    readonly property bool budsCharging: AirPodsController.leftCharging || AirPodsController.rightCharging
    readonly property string modeSubtitle: {
        let m = AirPodsController.listeningMode;
        if (m === "anc") return "Noise Cancellation";
        if (m === "transparency") return "Transparency";
        if (m === "adaptive") return "Adaptive Audio";
        return "Listening Mode Off";
    }

    function batteryColor(pct, charging) {
        if (charging) return ThemeBackend.green;
        if (pct >= 0 && pct <= 20) return ThemeBackend.red;
        if (pct >= 0 && pct <= 40) return festive ? Festive.gold : ThemeBackend.yellow;
        return festive ? Festive.green : ThemeBackend.text;
    }

    readonly property var modeOptions: {
        let opts = [{ id: "off", label: "Off", icon: "󰟎" }];
        if (AirPodsController.hasAnc) opts.push({ id: "anc", label: "ANC", icon: "󰋋" });
        if (AirPodsController.hasTransparency) opts.push({ id: "transparency", label: "Transp.", icon: "󰕾" });
        if (AirPodsController.hasAdaptive) opts.push({ id: "adaptive", label: "Adaptive", icon: "󰘳" });
        return opts;
    }

    component BatteryRing: Item {
        id: ringItem
        property int pct: 0
        property bool charging: false
        property string prefix: ""
        property color ringCol: airpodsWindow.batteryColor(pct, charging)
        implicitWidth: ringRow.implicitWidth
        implicitHeight: airpodsWindow.s(22)

        RowLayout {
            id: ringRow
            anchors.centerIn: parent
            spacing: airpodsWindow.s(5)

            Canvas {
                id: arcCanvas
                Layout.preferredWidth: airpodsWindow.s(18)
                Layout.preferredHeight: airpodsWindow.s(18)
                property real ratio: ringItem.pct >= 0 ? Math.max(0, Math.min(1, ringItem.pct / 100)) : 0
                property color fg: ringItem.ringCol
                property color bg: Qt.alpha(ThemeBackend.surface2, 0.75)
                onRatioChanged: requestPaint()
                onFgChanged: requestPaint()
                onBgChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    if (width <= 0 || height <= 0) return;
                    let cx = width / 2, cy = height / 2;
                    let lw = Math.max(2, airpodsWindow.s(2.4));
                    let r = Math.min(cx, cy) - lw / 2 - 1;
                    ctx.lineCap = "round";
                    ctx.lineWidth = lw;
                    ctx.beginPath();
                    ctx.arc(cx, cy, r, 0, Math.PI * 2);
                    ctx.strokeStyle = bg;
                    ctx.stroke();
                    if (ratio > 0.005) {
                        ctx.beginPath();
                        ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ratio);
                        ctx.strokeStyle = fg;
                        ctx.stroke();
                    }
                }

                Text {
                    visible: ringItem.charging
                    anchors.centerIn: parent
                    text: "󱐋"
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: airpodsWindow.s(9)
                    color: ThemeBackend.green
                }
            }

            Text {
                text: (ringItem.prefix !== "" ? ringItem.prefix + " " : "") + (ringItem.pct >= 0 ? ringItem.pct + "%" : "—")
                font.family: ThemeBackend.fontFamily
                font.bold: true
                font.pixelSize: airpodsWindow.s(12)
                color: ThemeBackend.text
            }
        }
    }

    AttachedSurface {
        kind: "airpods-popup"
        blur: !airpodsWindow.useBrutalShell && airpodsWindow.airpodsPopupStyle !== "solid" && airpodsWindow.airpodsPopupStyle !== "minimal"
        visible: !airpodsWindow.useBrutalShell && cardContainer.opacity > 0.01 && cardContainer.width > 0 && cardContainer.height > 0
        opacity: cardContainer.opacity
        color: airpodsWindow.airpodsPopupStyle === "glass"
            ? Qt.alpha(ThemeBackend.base, 0.55)
            : (airpodsWindow.airpodsPopupStyle === "solid"
                ? ThemeBackend.base
                : (airpodsWindow.airpodsPopupStyle === "minimal"
                    ? Qt.alpha(ThemeBackend.mantle, 0.94)
                    : ((ThemeBackend.liquidGlass || ThemeBackend.macosBlur) ? "transparent" : Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity))))
        rects: [{
            x: cardContainer.x,
            y: cardContainer.y + cardSlide.y,
            w: cardContainer.width,
            h: cardContainer.height,
            r: [
                airpodsWindow.airpodsPopupStyle === "minimal" ? airpodsWindow.s(8) : airpodsWindow.cardRadius,
                airpodsWindow.airpodsPopupStyle === "minimal" ? airpodsWindow.s(8) : airpodsWindow.cardRadius,
                airpodsWindow.airpodsPopupStyle === "minimal" ? airpodsWindow.s(8) : airpodsWindow.cardRadius,
                airpodsWindow.airpodsPopupStyle === "minimal" ? airpodsWindow.s(8) : airpodsWindow.cardRadius
            ]
        }]
    }

    Item {
        id: cardContainer
        width: airpodsWindow.cardWidth
        height: airpodsWindow.cardHeight
        x: Math.round((airpodsWindow.width - width) / 2)
        y: Math.round(airpodsWindow.height - height - airpodsWindow.s(90))

        property real animProgress: airpodsWindow.showPopup ? 1.0 : 0.0
        Behavior on animProgress {
            NumberAnimation {
                duration: airpodsWindow.showPopup ? 360 : 240
                easing.type: airpodsWindow.showPopup ? Easing.OutBack : Easing.InCubic
                easing.overshoot: 0.9
            }
        }

        opacity: Math.max(0.0, Math.min(1.0, animProgress * 1.4))
        scale: 0.92 + 0.08 * animProgress
        transformOrigin: Item.Bottom
        transform: Translate {
            id: cardSlide
            y: airpodsWindow.s(26) * (1.0 - cardContainer.animProgress)
        }

        Rectangle {
            visible: airpodsWindow.useBrutalShell
            x: airpodsWindow.s(4)
            y: airpodsWindow.s(4)
            width: parent.width - airpodsWindow.s(4)
            height: parent.height - airpodsWindow.s(4)
            radius: airpodsWindow.cardRadius
            color: ThemeBackend.brutalInk
        }

        Rectangle {
            id: cardBox
            anchors.fill: parent
            anchors.rightMargin: airpodsWindow.useBrutalShell ? airpodsWindow.s(4) : 0
            anchors.bottomMargin: airpodsWindow.useBrutalShell ? airpodsWindow.s(4) : 0
            radius: airpodsWindow.airpodsPopupStyle === "minimal" ? airpodsWindow.s(8) : airpodsWindow.cardRadius
            color: airpodsWindow.useBrutalShell
                ? ThemeBackend.brutalCream
                : (airpodsWindow.airpodsPopupStyle === "solid"
                    ? ThemeBackend.base
                    : (airpodsWindow.airpodsPopupStyle === "minimal"
                        ? Qt.alpha(ThemeBackend.mantle, 0.94)
                        : "transparent"))
            border.color: airpodsWindow.useBrutalShell
                ? ThemeBackend.brutalInk
                : (airpodsWindow.airpodsPopupStyle === "glass"
                    ? Qt.alpha(ThemeBackend.text, 0.22)
                    : (airpodsWindow.airpodsPopupStyle === "minimal"
                        ? Qt.alpha(ThemeBackend.surface2, 0.6)
                        : (airpodsWindow.festive ? Qt.alpha(Festive.gold, 0.35) : Qt.alpha(ThemeBackend.text, 0.12))))
            border.width: airpodsWindow.useBrutalShell ? ThemeBackend.brutalBorderWidth : 1
            clip: true

            Loader {
                id: airpodsChristmasUnderLoader
                anchors.fill: parent
                z: 0
                active: Festive.onFor("airpods")
                sourceComponent: Component {
                    AirPodsChristmasUnder {
                        host: airpodsWindow
                        boxRadius: airpodsWindow.cardRadius
                        running: Festive.onFor("airpods") && airpodsWindow.visible
                    }
                }
            }

            HoverHandler {
                onHoveredChanged: {
                    AirPodsController.isHovered = hovered;
                    if (hovered) AirPodsController.cancelHide();
                    else AirPodsController.requestHide();
                }
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: airpodsWindow.s(16)
                anchors.rightMargin: airpodsWindow.s(16)
                anchors.topMargin: airpodsWindow.s(14)
                anchors.bottomMargin: airpodsWindow.s(13)
                spacing: airpodsWindow.s(6)

                // Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: airpodsWindow.s(8)

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: airpodsWindow.s(1)

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: airpodsWindow.s(6)
                            Text {
                                text: AirPodsController.deviceName
                                font.family: ThemeBackend.fontFamily
                                font.bold: true
                                font.pixelSize: airpodsWindow.s(16)
                                color: airpodsWindow.brutalUi ? ThemeBackend.brutalInk : ThemeBackend.text
                                elide: Text.ElideRight
                            }
                            Rectangle {
                                visible: AirPodsController.connected
                                width: airpodsWindow.s(7)
                                height: airpodsWindow.s(7)
                                radius: width / 2
                                color: ThemeBackend.green
                            }
                            Item { Layout.fillWidth: true }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: airpodsWindow.modeSubtitle
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: airpodsWindow.s(12)
                            color: airpodsWindow.brutalUi ? ThemeBackend.brutalInkSub : (airpodsWindow.festive ? Qt.lighter(Festive.gold, 1.15) : ThemeBackend.subtext0)
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        Layout.preferredWidth: airpodsWindow.s(26)
                        Layout.preferredHeight: airpodsWindow.s(26)
                        radius: width / 2
                        color: closeMa.containsMouse ? Qt.alpha(ThemeBackend.surface2, 0.85) : Qt.alpha(ThemeBackend.surface1, 0.65)
                        border.color: Qt.alpha(ThemeBackend.text, 0.14)
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            font.bold: true
                            font.pixelSize: airpodsWindow.s(14)
                            color: airpodsWindow.brutalUi ? ThemeBackend.brutalInkSub : ThemeBackend.subtext0
                        }
                        MouseArea {
                            id: closeMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AirPodsController.hidePopup()
                        }
                    }
                }

                // Device Art + Battery Rings (equal 50/50 split)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: airpodsWindow.s(10)

                    // Left: Earbuds
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: airpodsWindow.s(4)

                            Image {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: airpodsWindow.s(140)
                                Layout.preferredHeight: airpodsWindow.s(94)
                                source: "file://" + Caching.serpantinumDir + "/assets/airpods/pro3_buds.png"
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                asynchronous: true
                            }

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: airpodsWindow.s(10)

                                BatteryRing {
                                    visible: !airpodsWindow.splitBuds
                                    pct: airpodsWindow.combinedBudBat
                                    charging: airpodsWindow.budsCharging
                                }
                                BatteryRing {
                                    visible: airpodsWindow.splitBuds
                                    prefix: "L"
                                    pct: airpodsWindow.leftBat
                                    charging: AirPodsController.leftCharging
                                }
                                BatteryRing {
                                    visible: airpodsWindow.splitBuds
                                    prefix: "R"
                                    pct: airpodsWindow.rightBat
                                    charging: AirPodsController.rightCharging
                                }
                            }
                        }
                    }

                    // Right: Charging Case
                    Item {
                        visible: airpodsWindow.caseBat >= 0
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: airpodsWindow.s(4)

                            Image {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: airpodsWindow.s(134)
                                Layout.preferredHeight: airpodsWindow.s(94)
                                source: "file://" + Caching.serpantinumDir + "/assets/airpods/pro3_case.png"
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                                asynchronous: true
                            }

                            BatteryRing {
                                Layout.alignment: Qt.AlignHCenter
                                pct: airpodsWindow.caseBat
                                charging: AirPodsController.caseCharging
                            }
                        }
                    }
                }

                // Segmented Listening Mode Switcher
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: airpodsWindow.s(30)
                    radius: airpodsWindow.s(10)
                    border.width: airpodsWindow.brutalUi ? ThemeBackend.brutalBorderWidth : 1
                    color: airpodsWindow.brutalUi ? ThemeBackend.brutalCreamAlt : Qt.alpha(ThemeBackend.mantle, 0.62)
                    border.color: airpodsWindow.brutalUi ? ThemeBackend.brutalInk : Qt.alpha(ThemeBackend.surface2, 0.45)
                    border.width: 1

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: airpodsWindow.s(3)
                        spacing: airpodsWindow.s(3)

                        Repeater {
                            model: airpodsWindow.modeOptions
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: AirPodsController.listeningMode === modelData.id
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: airpodsWindow.s(7)
                                color: sel ? Qt.alpha(airpodsWindow.festive ? Festive.red : ThemeBackend.surface2, airpodsWindow.festive ? 0.34 : 0.85)
                                    : (modeMa.containsMouse ? Qt.alpha(ThemeBackend.surface1, 0.7) : "transparent")
                                border.color: sel ? Qt.alpha(airpodsWindow.festive ? Festive.gold : ThemeBackend.text, airpodsWindow.festive ? 0.7 : 0.18) : "transparent"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 140 } }

                                Row {
                                    anchors.centerIn: parent
                                    spacing: airpodsWindow.s(4)
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.icon
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: airpodsWindow.s(11)
                                        color: airpodsWindow.brutalUi ? (sel ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (sel ? ThemeBackend.text : ThemeBackend.subtext0)
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: modelData.label
                                        font.family: ThemeBackend.fontFamily
                                        font.bold: sel
                                        font.pixelSize: airpodsWindow.s(11)
                                        color: airpodsWindow.brutalUi ? (sel ? ThemeBackend.brutalInk : ThemeBackend.brutalInkSub) : (sel ? ThemeBackend.text : ThemeBackend.subtext0)
                                    }
                                }

                                MouseArea {
                                    id: modeMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: AirPodsController.setMode(modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        Loader {
            id: airpodsChristmasOverLoader
            anchors.fill: parent
            z: 10
            active: Festive.onFor("airpods")
            opacity: Math.max(0.0, Math.min(1.0, (cardContainer.animProgress - 0.15) / 0.85))
            visible: opacity > 0.01
            sourceComponent: Component {
                AirPodsChristmasOver {
                    host: airpodsWindow
                    boxRadius: airpodsWindow.cardRadius
                    running: Festive.onFor("airpods") && airpodsWindow.visible
                }
            }
        }
    }
}
