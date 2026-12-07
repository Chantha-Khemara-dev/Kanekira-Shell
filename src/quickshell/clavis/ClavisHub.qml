import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import "../"

PanelWindow {
    id: hubWindow

    screen: ClavisHubController.screen

    WlrLayershell.namespace: "clavis-hub"
    WlrLayershell.layer: WlrLayer.Overlay
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    anchors {
        top: true
        bottom: true
        right: true
    }
    implicitWidth: s(396)

    readonly property bool isOpen: ClavisHubController.isVisible
    visible: hubWindow.isOpen || hubCard.opacity > 0.01
    property bool _subscribed: false
    property bool _spectrumSubscribed: false
    property bool nightLightOn: false

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property real volumeVal: (audioSink && audioSink.audio && audioSink.audio.volume !== undefined)
        ? Math.max(0, Math.min(1, audioSink.audio.volume))
        : 0
    readonly property bool isMuted: (audioSink && audioSink.audio) ? (audioSink.audio.muted === true) : false

    readonly property bool hasMedia: MprisController.hasActivePlayer && MprisController.trackTitle !== ""
    readonly property bool isPlaying: MprisController.isPlaying
    readonly property bool spectrumNeeded: isOpen && hasMedia && isPlaying

    PwObjectTracker {
        objects: hubWindow.audioSink ? [hubWindow.audioSink] : []
    }

    mask: Region {
        item: (hubWindow.isOpen || hubCard.opacity > 0.01) ? hubCard : null
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    function syncNightLight() {
        try {
            if (typeof Gamma !== "undefined" && typeof Gamma.isAnyEnabled === "function") {
                nightLightOn = Gamma.isAnyEnabled();
            }
        } catch (e) {}
    }

    function syncSubscription() {
        if (isOpen && !_subscribed) {
            _subscribed = true;
            try { SysData.subscribe(); } catch (e) {}
            syncNightLight();
        } else if (!isOpen && _subscribed) {
            _subscribed = false;
            try { SysData.unsubscribe(); } catch (e) {}
        }
    }

    onSpectrumNeededChanged: {
        if (spectrumNeeded && !_spectrumSubscribed) {
            _spectrumSubscribed = true;
            try { Spectrum.registerConsumer(); } catch (e) {}
        } else if (!spectrumNeeded && _spectrumSubscribed) {
            _spectrumSubscribed = false;
            try { Spectrum.unregisterConsumer(); } catch (e) {}
        }
    }

    onIsOpenChanged: syncSubscription()
    Component.onCompleted: syncNightLight()
    Component.onDestruction: {
        if (_subscribed) {
            _subscribed = false;
            try { SysData.unsubscribe(); } catch (e) {}
        }
        if (_spectrumSubscribed) {
            _spectrumSubscribed = false;
            try { Spectrum.unregisterConsumer(); } catch (e) {}
        }
    }

    Connections {
        target: typeof Gamma !== "undefined" ? Gamma : null
        ignoreUnknownSignals: true
        function onSettingsChanged() { hubWindow.syncNightLight(); }
    }

    IpcHandler {
        target: "clavisHub"
        function toggle(): void { ClavisHubController.toggle(); }
        function open(): void { ClavisHubController.show(); }
        function close(): void { ClavisHubController.hide(); }
    }

    component QuickTile: Rectangle {
        id: tile
        required property string iconText
        required property string labelText
        property bool activeState: false
        property color activeColor: ThemeBackend.mauve
        signal triggered()

        Layout.fillWidth: true
        Layout.preferredHeight: hubWindow.s(44)
        radius: hubWindow.s(15)
        color: activeState
            ? Qt.rgba(activeColor.r, activeColor.g, activeColor.b, 0.25)
            : (tileMouse.containsMouse
                ? Qt.rgba(ThemeBackend.surface1.r, ThemeBackend.surface1.g, ThemeBackend.surface1.b, 0.75)
                : Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55))
        border.width: 1
        border.color: activeState
            ? Qt.rgba(activeColor.r, activeColor.g, activeColor.b, 0.65)
            : Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on border.color { ColorAnimation { duration: 150 } }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: hubWindow.s(12)
            anchors.rightMargin: hubWindow.s(12)
            spacing: hubWindow.s(8)

            Text {
                text: tile.iconText
                color: tile.activeState ? tile.activeColor : ThemeBackend.text
                font.family: ThemeBackend.iconFont
                font.pixelSize: hubWindow.s(16)
            }

            Text {
                text: tile.labelText
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: hubWindow.s(11.5)
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.triggered()
        }
    }

    Rectangle {
        id: hubCard
        anchors.top: parent.top
        anchors.topMargin: hubWindow.s(54)
        anchors.right: parent.right
        anchors.rightMargin: hubWindow.s(12)

        width: hubWindow.s(372)
        height: contentCol.implicitHeight + hubWindow.s(28)
        radius: hubWindow.s(26)
        color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.94)
        border.width: 1
        border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.35)

        opacity: hubWindow.isOpen ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        transform: Translate {
            x: hubWindow.isOpen ? 0 : hubWindow.s(36)
            Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 0.4 } }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.RightButton
            onClicked: ClavisHubController.hide()
        }

        ColumnLayout {
            id: contentCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: hubWindow.s(14)
            spacing: hubWindow.s(11)

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: hubWindow.s(8)

                Text {
                    text: "Clavis Hub"
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: hubWindow.s(15)
                    font.bold: true
                    Layout.fillWidth: true
                }

                Text {
                    text: DateTime.timeStr || Qt.formatTime(new Date(), "HH:mm")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: hubWindow.s(12)
                    font.bold: true
                }

                Rectangle {
                    width: hubWindow.s(26)
                    height: hubWindow.s(26)
                    radius: hubWindow.s(13)
                    color: powerBtnMouse.containsMouse ? Qt.rgba(ThemeBackend.red.r, ThemeBackend.red.g, ThemeBackend.red.b, 0.25) : ThemeBackend.surface0

                    Text {
                        anchors.centerIn: parent
                        text: "󰐥"
                        color: powerBtnMouse.containsMouse ? ThemeBackend.red : ThemeBackend.subtext0
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: hubWindow.s(12)
                    }

                    MouseArea {
                        id: powerBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            ClavisHubController.hide();
                            ClavisPowerController.show(hubWindow.screen);
                        }
                    }
                }

                Rectangle {
                    width: hubWindow.s(26)
                    height: hubWindow.s(26)
                    radius: hubWindow.s(13)
                    color: closeBtnMouse.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: ThemeBackend.subtext0
                        font.pixelSize: hubWindow.s(11)
                    }

                    MouseArea {
                        id: closeBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ClavisHubController.hide()
                    }
                }
            }

            // 1. Animated Weather Card
            AnimatedWeatherCard {
                Layout.fillWidth: true
                Layout.preferredHeight: hubWindow.s(104)
                active: hubWindow.isOpen
            }

            // 2. Compact Media Card (when media is active)
            Rectangle {
                visible: hubWindow.hasMedia
                Layout.fillWidth: true
                Layout.preferredHeight: hubWindow.s(66)
                radius: hubWindow.s(18)
                color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
                border.width: 1
                border.color: Qt.rgba(ThemeBackend.mauve.r, ThemeBackend.mauve.g, ThemeBackend.mauve.b, 0.25)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: hubWindow.s(10)
                    spacing: hubWindow.s(10)

                    Rectangle {
                        width: hubWindow.s(44)
                        height: hubWindow.s(44)
                        radius: hubWindow.s(11)
                        color: ThemeBackend.surface1
                        clip: true

                        Image {
                            anchors.fill: parent
                            source: MprisController.currentArtUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: MprisController.currentArtUrl !== ""
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: MprisController.currentArtUrl === ""
                            text: "♫"
                            color: ThemeBackend.mauve
                            font.pixelSize: hubWindow.s(18)
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: hubWindow.s(1)

                        Text {
                            Layout.fillWidth: true
                            text: MprisController.trackTitle
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: hubWindow.s(12)
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: MprisController.trackArtist || "Unknown Artist"
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: hubWindow.s(10)
                            elide: Text.ElideRight
                        }
                    }

                    Row {
                        spacing: hubWindow.s(2)
                        Layout.alignment: Qt.AlignVCenter
                        Repeater {
                            model: 5
                            Rectangle {
                                required property int index
                                readonly property real level: hubWindow.isPlaying && Spectrum.barLevels.length > index * 6
                                    ? Spectrum.barLevels[index * 6]
                                    : 0.14
                                width: hubWindow.s(2.5)
                                height: Math.max(hubWindow.s(4), Math.min(hubWindow.s(18), hubWindow.s(4) + level * hubWindow.s(16)))
                                radius: hubWindow.s(1.25)
                                anchors.verticalCenter: parent.verticalCenter
                                color: index % 2 === 0 ? ThemeBackend.mauve : ThemeBackend.sapphire
                                Behavior on height { NumberAnimation { duration: 75 } }
                            }
                        }
                    }

                    RowLayout {
                        spacing: hubWindow.s(6)

                        Text {
                            text: "⏮"
                            color: ThemeBackend.subtext0
                            font.pixelSize: hubWindow.s(13)
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -hubWindow.s(4)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { try { if (MprisController.activePlayer) MprisController.activePlayer.previous(); } catch (e) {} }
                            }
                        }

                        Rectangle {
                            width: hubWindow.s(28)
                            height: hubWindow.s(28)
                            radius: hubWindow.s(14)
                            color: ThemeBackend.mauve
                            Text {
                                anchors.centerIn: parent
                                text: hubWindow.isPlaying ? "⏸" : "▶"
                                color: ThemeBackend.crust
                                font.pixelSize: hubWindow.s(11)
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: MprisController.safeTogglePlaying()
                            }
                        }

                        Text {
                            text: "⏭"
                            color: ThemeBackend.subtext0
                            font.pixelSize: hubWindow.s(13)
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -hubWindow.s(4)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { try { if (MprisController.activePlayer) MprisController.activePlayer.next(); } catch (e) {} }
                            }
                        }
                    }
                }
            }

            // 3. Volume Slider Pill
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: hubWindow.s(38)
                radius: hubWindow.s(16)
                color: Qt.rgba(ThemeBackend.surface0.r, ThemeBackend.surface0.g, ThemeBackend.surface0.b, 0.55)
                border.width: 1
                border.color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.08)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: hubWindow.s(12)
                    anchors.rightMargin: hubWindow.s(12)
                    spacing: hubWindow.s(10)

                    Text {
                        text: hubWindow.isMuted ? "󰖁" : (hubWindow.volumeVal > 0.5 ? "󰕾" : "󰖀")
                        color: hubWindow.isMuted ? ThemeBackend.red : ThemeBackend.sapphire
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: hubWindow.s(16)
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -hubWindow.s(4)
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                try {
                                    if (hubWindow.audioSink && hubWindow.audioSink.audio) {
                                        hubWindow.audioSink.audio.muted = !hubWindow.audioSink.audio.muted;
                                    }
                                } catch (e) {}
                            }
                        }
                    }

                    Rectangle {
                        id: volTrack
                        Layout.fillWidth: true
                        height: hubWindow.s(8)
                        radius: hubWindow.s(4)
                        color: ThemeBackend.surface1

                        Rectangle {
                            width: parent.width * (hubWindow.isMuted ? 0 : hubWindow.volumeVal)
                            height: parent.height
                            radius: parent.radius
                            color: ThemeBackend.sapphire
                            Behavior on width { NumberAnimation { duration: 80 } }
                        }

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -hubWindow.s(6)
                            cursorShape: Qt.PointingHandCursor
                            function setVol(mx) {
                                try {
                                    if (hubWindow.audioSink && hubWindow.audioSink.audio) {
                                        let v = Math.max(0, Math.min(1, mx / volTrack.width));
                                        hubWindow.audioSink.audio.muted = false;
                                        hubWindow.audioSink.audio.volume = v;
                                    }
                                } catch (e) {}
                            }
                            onPressed: (mouse) => setVol(mouse.x)
                            onPositionChanged: (mouse) => { if (pressed) setVol(mouse.x); }
                        }
                    }

                    Text {
                        text: hubWindow.isMuted ? "Muted" : (Math.round(hubWindow.volumeVal * 100) + "%")
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: hubWindow.s(11)
                        font.bold: true
                        Layout.minimumWidth: hubWindow.s(34)
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            // 4. Liquid Metric Cards (2x2)
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: hubWindow.s(10)
                rowSpacing: hubWindow.s(10)

                LiquidMetricCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: hubWindow.s(86)
                    active: hubWindow.isOpen
                    iconText: "󰻠"
                    label: "CPU"
                    valueText: SysData.cpu + "%"
                    subText: SysData.temp > 0 ? (SysData.temp + "°C") : "Processor"
                    level: SysData.cpu / 100.0
                    accentColor: ThemeBackend.mauve
                }

                LiquidMetricCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: hubWindow.s(86)
                    active: hubWindow.isOpen
                    iconText: "󰍛"
                    label: "RAM"
                    valueText: SysData.ramPercent + "%"
                    subText: SysData.ramGb.toFixed(1) + " GB"
                    level: SysData.ramPercent / 100.0
                    accentColor: ThemeBackend.sapphire
                }

                LiquidMetricCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: hubWindow.s(86)
                    active: hubWindow.isOpen
                    iconText: "󰋊"
                    label: "Disk"
                    valueText: SysData.diskPercent + "%"
                    subText: SysData.diskGb.toFixed(0) + "/" + SysData.diskTotalGb.toFixed(0) + "G"
                    level: SysData.diskPercent / 100.0
                    accentColor: ThemeBackend.teal
                }

                LiquidMetricCard {
                    Layout.fillWidth: true
                    Layout.preferredHeight: hubWindow.s(86)
                    active: hubWindow.isOpen
                    iconText: "󰁹"
                    label: "Battery"
                    valueText: (UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery)
                        ? (Math.round(UPower.displayDevice.percentage * 100) + "%")
                        : "AC"
                    subText: (UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery)
                        ? (SysData.onBattery ? "Discharging" : "Charging")
                        : "Plugged in"
                    level: (UPower.displayDevice.ready && UPower.displayDevice.isLaptopBattery)
                        ? UPower.displayDevice.percentage
                        : 1.0
                    accentColor: ThemeBackend.green
                }
            }

            // 5. Control Center Quick Toggles
            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: hubWindow.s(10)
                rowSpacing: hubWindow.s(8)

                QuickTile {
                    iconText: "󰌁"
                    labelText: "Night Light"
                    activeState: hubWindow.nightLightOn
                    activeColor: ThemeBackend.peach
                    onTriggered: {
                        try {
                            if (typeof Gamma !== "undefined" && typeof Gamma.setEnabled === "function") {
                                Gamma.setEnabled("", !hubWindow.nightLightOn);
                            }
                        } catch (e) {}
                    }
                }

                QuickTile {
                    iconText: "󰕮"
                    labelText: "Sidebar"
                    activeColor: ThemeBackend.mauve
                    onTriggered: {
                        ClavisHubController.hide();
                        SidebarLeftController.toggle(hubWindow.screen);
                    }
                }

                QuickTile {
                    iconText: "󰃭"
                    labelText: "Dashboard"
                    activeColor: ThemeBackend.sapphire
                    onTriggered: {
                        ClavisHubController.hide();
                        DashboardController.toggle(hubWindow.screen);
                    }
                }

                QuickTile {
                    iconText: "󰀻"
                    labelText: "Launcher"
                    activeColor: ThemeBackend.teal
                    onTriggered: {
                        ClavisHubController.hide();
                        LauncherController.toggle(hubWindow.screen);
                    }
                }

                QuickTile {
                    iconText: "󰐥"
                    labelText: "Power Menu"
                    activeColor: ThemeBackend.red
                    onTriggered: {
                        ClavisHubController.hide();
                        ClavisPowerController.show(hubWindow.screen);
                    }
                }
            }
        }
    }
}
